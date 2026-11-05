package com.example.bluetooth_chat_app

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    companion object {
        private const val MONITOR_CHANNEL = "bluetooth_chat_app/bluetooth_monitor"
    }

    private var monitorChannel: MethodChannel? = null
    private var callAudio: CallAudioEngine? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Voice calls: real-time audio capture / playback for the call screen.
        callAudio = CallAudioEngine(applicationContext, flutterEngine.dartExecutor.binaryMessenger)

        // Flutter UI is alive: its own Bluetooth server takes over from the background one.
        BluetoothMonitorService.setAppUiActive(true)

        monitorChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MONITOR_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        BluetoothMonitorService.start(applicationContext)
                        result.success(true)
                    }
                    "stop" -> {
                        BluetoothMonitorService.stop(applicationContext)
                        result.success(true)
                    }
                    "isRunning" -> result.success(BluetoothMonitorService.isRunning)
                    "setPassphrase" -> {
                        BluetoothMonitorService.setPassphrase(
                            applicationContext,
                            call.argument<String>("passphrase") ?: "",
                        )
                        result.success(true)
                    }
                    "consumeBackgroundMessages" ->
                        result.success(BackgroundMessageStore.consumeAll(applicationContext))
                    "consumeLaunchChat" -> result.success(consumeChatExtras(intent))
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        monitorChannel?.setMethodCallHandler(null)
        monitorChannel = null
        callAudio?.dispose()
        callAudio = null
        // Flutter UI is gone: let the background service receive messages again.
        BluetoothMonitorService.setAppUiActive(false)
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onStop() {
        super.onStop()
        if (isFinishing) {
            BluetoothMonitorService.setAppUiActive(false)
        }
    }

    override fun onDestroy() {
        BluetoothMonitorService.setAppUiActive(false)
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        // Notification tapped while the app is already running.
        consumeChatExtras(intent)?.let { monitorChannel?.invokeMethod("openChat", it) }
    }

    /** Reads (and clears) the chat to open from a background-message notification tap. */
    private fun consumeChatExtras(intent: Intent?): Map<String, String>? {
        val address = intent?.getStringExtra(BluetoothMonitorService.EXTRA_CHAT_ADDRESS) ?: return null
        val name = intent.getStringExtra(BluetoothMonitorService.EXTRA_CHAT_NAME) ?: address
        intent.removeExtra(BluetoothMonitorService.EXTRA_CHAT_ADDRESS)
        intent.removeExtra(BluetoothMonitorService.EXTRA_CHAT_NAME)
        return mapOf("address" to address, "name" to name)
    }
}
