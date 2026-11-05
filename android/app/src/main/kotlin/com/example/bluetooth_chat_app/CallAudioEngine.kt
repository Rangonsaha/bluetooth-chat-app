package com.example.bluetooth_chat_app

import android.annotation.SuppressLint
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.AudioTrack
import android.media.MediaRecorder
import android.media.Ringtone
import android.media.RingtoneManager
import android.media.ToneGenerator
import android.media.audiofx.AcousticEchoCanceler
import android.media.audiofx.AutomaticGainControl
import android.media.audiofx.NoiseSuppressor
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.LinkedBlockingDeque
import java.util.concurrent.TimeUnit

/**
 * Real-time audio for voice calls over the Bluetooth chat link.
 *
 * - Captures 16 kHz mono PCM with the voice-communication source (platform
 *   echo cancellation / noise suppression), encodes it as G.711 μ-law and
 *   streams 40 ms frames to Dart over an EventChannel.
 * - Plays μ-law frames received from the peer through a small jitter buffer.
 * - Handles call audio routing (earpiece / speaker), mute, ringtone and ringback.
 *
 * Dart side: `lib/core/call/call_audio_engine.dart`.
 */
class CallAudioEngine(private val context: Context, messenger: BinaryMessenger) {

    companion object {
        private const val TAG = "CallAudioEngine"
        private const val METHOD_CHANNEL = "bluetooth_chat_app/call_audio"
        private const val EVENT_CHANNEL = "bluetooth_chat_app/call_audio_frames"

        const val SAMPLE_RATE = 16000
        private const val FRAME_MS = 40
        const val FRAME_SAMPLES = SAMPLE_RATE * FRAME_MS / 1000 // 640

        /** Playback queue cap; older frames are dropped to keep latency low. */
        private const val MAX_QUEUED_FRAMES = 8 // 320 ms
        /** Frames buffered before (re)starting playback after an underrun. */
        private const val PREBUFFER_FRAMES = 2
    }

    private val methodChannel = MethodChannel(messenger, METHOD_CHANNEL)
    private val eventChannel = EventChannel(messenger, EVENT_CHANNEL)
    private val mainHandler = Handler(Looper.getMainLooper())
    private val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager

    @Volatile private var eventSink: EventChannel.EventSink? = null
    @Volatile private var running = false
    @Volatile private var muted = false

    private var recorder: AudioRecord? = null
    private var track: AudioTrack? = null
    private var captureThread: Thread? = null
    private var playbackThread: Thread? = null
    private val playQueue = LinkedBlockingDeque<ByteArray>()
    private val effects = mutableListOf<android.media.audiofx.AudioEffect>()

    private var focusRequest: AudioFocusRequest? = null
    private var previousMode = AudioManager.MODE_NORMAL
    private var proximityLock: PowerManager.WakeLock? = null

    private var ringtone: Ringtone? = null
    private var toneGenerator: ToneGenerator? = null

    init {
        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> result.success(start())
                "stop" -> {
                    stop()
                    result.success(true)
                }
                "play" -> {
                    call.arguments<ByteArray>()?.let { enqueue(it) }
                    result.success(null)
                }
                "setMuted" -> {
                    muted = call.arguments<Boolean>() ?: false
                    result.success(true)
                }
                "setSpeaker" -> {
                    setSpeaker(call.arguments<Boolean>() ?: false)
                    result.success(true)
                }
                "startRingtone" -> {
                    startRingtone()
                    result.success(true)
                }
                "startRingback" -> {
                    startRingback()
                    result.success(true)
                }
                "stopTones" -> {
                    stopTones()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        eventChannel.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                eventSink = events
            }

            override fun onCancel(arguments: Any?) {
                eventSink = null
            }
        })
    }

    fun dispose() {
        stop()
        stopTones()
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        eventSink = null
    }

    // ---------------------------------------------------------------------
    // Call audio
    // ---------------------------------------------------------------------

    /** Starts capture + playback. Returns false if the microphone can't be opened. */
    @SuppressLint("MissingPermission")
    private fun start(): Boolean {
        if (running) return true
        stopTones()

        val minRec = AudioRecord.getMinBufferSize(
            SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT,
        )
        val minPlay = AudioTrack.getMinBufferSize(
            SAMPLE_RATE, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_16BIT,
        )
        if (minRec <= 0 || minPlay <= 0) return false

        val rec = try {
            AudioRecord(
                MediaRecorder.AudioSource.VOICE_COMMUNICATION,
                SAMPLE_RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                maxOf(minRec, FRAME_SAMPLES * 2 * 4),
            )
        } catch (e: Exception) {
            Log.w(TAG, "AudioRecord init failed", e)
            null
        }
        if (rec == null || rec.state != AudioRecord.STATE_INITIALIZED) {
            Log.w(TAG, "AudioRecord not initialized")
            rec?.release()
            return false
        }

        val trk = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_VOICE_COMMUNICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build(),
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setSampleRate(SAMPLE_RATE)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .build(),
            )
            .setTransferMode(AudioTrack.MODE_STREAM)
            .setBufferSizeInBytes(maxOf(minPlay, FRAME_SAMPLES * 2 * 2))
            .build()

        attachEffects(rec.audioSessionId)
        enterCallAudioMode()

        recorder = rec
        track = trk
        muted = false
        playQueue.clear()
        running = true
        acquireProximityLock() // starts on the earpiece

        rec.startRecording()
        trk.play()

        captureThread = Thread(::captureLoop, "CallCapture").apply {
            priority = Thread.MAX_PRIORITY
            start()
        }
        Log.i(TAG, "call audio started (sampleRate=$SAMPLE_RATE, rec=$minRec, play=$minPlay)")
        playbackThread = Thread(::playbackLoop, "CallPlayback").apply {
            priority = Thread.MAX_PRIORITY
            start()
        }
        return true
    }

    private fun stop() {
        if (!running) return
        running = false
        captureThread?.interrupt()
        playbackThread?.interrupt()
        try { captureThread?.join(300) } catch (_: InterruptedException) {}
        try { playbackThread?.join(300) } catch (_: InterruptedException) {}
        captureThread = null
        playbackThread = null

        try { recorder?.stop() } catch (_: Exception) {}
        recorder?.release()
        recorder = null
        try { track?.stop() } catch (_: Exception) {}
        track?.release()
        track = null

        effects.forEach { try { it.release() } catch (_: Exception) {} }
        effects.clear()
        playQueue.clear()
        exitCallAudioMode()
    }

    private fun captureLoop() {
        val rec = recorder ?: return
        val pcm = ShortArray(FRAME_SAMPLES)
        while (running) {
            var read = 0
            while (running && read < FRAME_SAMPLES) {
                val n = rec.read(pcm, read, FRAME_SAMPLES - read)
                if (n <= 0) break
                read += n
            }
            if (!running || read < FRAME_SAMPLES) {
                if (!running) break
                continue
            }
            if (muted) continue
            val frame = MuLaw.encode(pcm)
            mainHandler.post { eventSink?.success(frame) }
        }
    }

    private fun enqueue(frame: ByteArray) {
        if (!running) return
        playQueue.offerLast(frame)
        while (playQueue.size > MAX_QUEUED_FRAMES) playQueue.pollFirst()
    }

    private fun playbackLoop() {
        val trk = track ?: return
        var buffering = true
        while (running) {
            if (buffering) {
                if (playQueue.size < PREBUFFER_FRAMES) {
                    try { Thread.sleep(10) } catch (_: InterruptedException) { break }
                    continue
                }
                buffering = false
            }
            val frame = try {
                playQueue.pollFirst(200, TimeUnit.MILLISECONDS)
            } catch (_: InterruptedException) {
                break
            }
            if (frame == null) {
                buffering = true
                continue
            }
            val pcm = MuLaw.decode(frame)
            trk.write(pcm, 0, pcm.size)
        }
    }

    private fun attachEffects(sessionId: Int) {
        try {
            if (AcousticEchoCanceler.isAvailable()) {
                AcousticEchoCanceler.create(sessionId)?.also { it.enabled = true; effects.add(it) }
            }
            if (NoiseSuppressor.isAvailable()) {
                NoiseSuppressor.create(sessionId)?.also { it.enabled = true; effects.add(it) }
            }
            if (AutomaticGainControl.isAvailable()) {
                AutomaticGainControl.create(sessionId)?.also { it.enabled = true; effects.add(it) }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Audio effects unavailable", e)
        }
    }

    // ---------------------------------------------------------------------
    // Routing / focus
    // ---------------------------------------------------------------------

    private fun enterCallAudioMode() {
        previousMode = audioManager.mode
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_VOICE_COMMUNICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build(),
                )
                .build()
            focusRequest = request
            audioManager.requestAudioFocus(request)
        } else {
            @Suppress("DEPRECATION")
            audioManager.requestAudioFocus(null, AudioManager.STREAM_VOICE_CALL, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        }
        audioManager.mode = AudioManager.MODE_IN_COMMUNICATION
        setSpeaker(false)
    }

    private fun exitCallAudioMode() {
        setSpeaker(false, updateProximity = false)
        releaseProximityLock()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            audioManager.clearCommunicationDevice()
        }
        audioManager.mode = previousMode
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focusRequest?.let { audioManager.abandonAudioFocusRequest(it) }
            focusRequest = null
        } else {
            @Suppress("DEPRECATION")
            audioManager.abandonAudioFocus(null)
        }
    }

    private fun setSpeaker(on: Boolean, updateProximity: Boolean = true) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val wanted = if (on) AudioDeviceInfo.TYPE_BUILTIN_SPEAKER else AudioDeviceInfo.TYPE_BUILTIN_EARPIECE
            val device = audioManager.availableCommunicationDevices.firstOrNull { it.type == wanted }
            if (device != null) {
                audioManager.setCommunicationDevice(device)
            } else if (!on) {
                audioManager.clearCommunicationDevice()
            }
        } else {
            @Suppress("DEPRECATION")
            audioManager.isSpeakerphoneOn = on
        }
        if (updateProximity && running) {
            // Earpiece: turn the screen off when held to the ear.
            if (on) releaseProximityLock() else acquireProximityLock()
        }
    }

    @SuppressLint("WakelockTimeout")
    private fun acquireProximityLock() {
        if (proximityLock?.isHeld == true) return
        val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        if (!pm.isWakeLockLevelSupported(PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK)) return
        proximityLock = pm.newWakeLock(PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK, "AirChat:call").also {
            it.setReferenceCounted(false)
            it.acquire()
        }
    }

    private fun releaseProximityLock() {
        try {
            proximityLock?.takeIf { it.isHeld }?.release()
        } catch (_: Exception) {
        }
        proximityLock = null
    }

    // ---------------------------------------------------------------------
    // Tones
    // ---------------------------------------------------------------------

    private fun startRingtone() {
        stopTones()
        try {
            val uri = RingtoneManager.getActualDefaultRingtoneUri(context, RingtoneManager.TYPE_RINGTONE)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
            ringtone = RingtoneManager.getRingtone(context, uri)?.also {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) it.isLooping = true
                it.play()
            }
        } catch (e: Exception) {
            Log.w(TAG, "Ringtone failed", e)
        }
        vibrator()?.let { v ->
            val pattern = longArrayOf(0, 800, 1200)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                v.vibrate(VibrationEffect.createWaveform(pattern, 0))
            } else {
                @Suppress("DEPRECATION")
                v.vibrate(pattern, 0)
            }
        }
    }

    private fun startRingback() {
        stopTones()
        try {
            toneGenerator = ToneGenerator(AudioManager.STREAM_VOICE_CALL, 70).also {
                it.startTone(ToneGenerator.TONE_SUP_RINGTONE)
            }
        } catch (e: Exception) {
            Log.w(TAG, "Ringback failed", e)
        }
    }

    private fun stopTones() {
        try { ringtone?.stop() } catch (_: Exception) {}
        ringtone = null
        try {
            toneGenerator?.stopTone()
            toneGenerator?.release()
        } catch (_: Exception) {
        }
        toneGenerator = null
        vibrator()?.cancel()
    }

    private fun vibrator(): Vibrator? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
}

/** G.711 μ-law: 16-bit linear PCM <-> 8-bit samples (halves the bytes on the wire). */
object MuLaw {
    private const val BIAS = 0x84
    private const val CLIP = 32635

    private val decodeTable = ShortArray(256) { i -> decodeSample(i).toShort() }

    fun encode(pcm: ShortArray): ByteArray = ByteArray(pcm.size) { encodeSample(pcm[it].toInt()) }

    fun decode(data: ByteArray): ShortArray = ShortArray(data.size) { decodeTable[data[it].toInt() and 0xFF] }

    private fun encodeSample(input: Int): Byte {
        var sample = input
        val sign = if (sample < 0) 0x80 else 0
        if (sign != 0) sample = -sample
        if (sample > CLIP) sample = CLIP
        sample += BIAS
        var exponent = 7
        var mask = 0x4000
        while (exponent > 0 && (sample and mask) == 0) {
            exponent--
            mask = mask shr 1
        }
        val mantissa = (sample shr (exponent + 3)) and 0x0F
        return (sign or (exponent shl 4) or mantissa).inv().toByte()
    }

    private fun decodeSample(value: Int): Int {
        val u = value.inv() and 0xFF
        val sign = u and 0x80
        val exponent = (u shr 4) and 0x07
        val mantissa = u and 0x0F
        val sample = (((mantissa shl 3) + BIAS) shl exponent) - BIAS
        return if (sign != 0) -sample else sample
    }
}
