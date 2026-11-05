package com.example.bluetooth_chat_app

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.util.Log
import org.json.JSONObject

/**
 * Foreground service that keeps working while the Flutter app is closed:
 *
 * 1. Listens for Bluetooth adapter state changes and notifies when Bluetooth turns ON.
 *    (Android 8+ does not deliver ACTION_STATE_CHANGED to manifest receivers.)
 * 2. While the app UI is closed and Bluetooth is ON, runs a [BackgroundChatServer]
 *    so peers can still deliver chat messages, which are shown as notifications
 *    and stored for the app to load on next launch.
 */
class BluetoothMonitorService : Service() {

    companion object {
        private const val TAG = "BluetoothMonitor"

        // Shares channels + ids with the Dart NotificationService so behaviour is identical.
        private const val BT_STATUS_CHANNEL_ID = "bluetooth_status_channel"
        private const val BT_STATUS_CHANNEL_NAME = "Bluetooth Status"
        private const val BT_STATUS_CHANNEL_DESC = "Notifications for Bluetooth status changes"
        private const val BT_STATUS_NOTIFICATION_ID = 1001

        private const val MESSAGES_CHANNEL_ID = "chat_messages_channel"
        private const val MESSAGES_CHANNEL_NAME = "Chat Messages"
        private const val MESSAGES_CHANNEL_DESC = "Notifications for incoming Bluetooth chat messages"

        private const val MONITOR_CHANNEL_ID = "bluetooth_monitor_channel"
        private const val MONITOR_CHANNEL_NAME = "Background Bluetooth Monitor"
        private const val MONITOR_CHANNEL_DESC = "Keeps Bluetooth monitoring active while the app is closed"
        private const val MONITOR_NOTIFICATION_ID = 1000

        private const val PREFS_NAME = "bluetooth_monitor_prefs"
        private const val KEY_ENABLED = "monitor_enabled"
        private const val KEY_PASSPHRASE = "chat_passphrase"

        /** Intent extras used to open a specific chat from a notification tap. */
        const val EXTRA_CHAT_ADDRESS = "chat_address"
        const val EXTRA_CHAT_NAME = "chat_name"

        @Volatile
        var isRunning: Boolean = false
            private set

        /** True while the Flutter UI (and its own Bluetooth server) is alive. */
        @Volatile
        private var appUiActive: Boolean = false

        @Volatile
        private var instance: BluetoothMonitorService? = null

        fun start(context: Context) {
            setEnabled(context, true)
            val intent = Intent(context, BluetoothMonitorService::class.java)
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
            } catch (e: Exception) {
                Log.w(TAG, "Unable to start monitor service", e)
            }
        }

        fun stop(context: Context) {
            setEnabled(context, false)
            context.stopService(Intent(context, BluetoothMonitorService::class.java))
        }

        fun isEnabled(context: Context): Boolean =
            prefs(context).getBoolean(KEY_ENABLED, false)

        /**
         * Called from the main thread by [MainActivity]. While the app UI is active the
         * Dart side owns the Bluetooth server, so the background server steps aside.
         */
        fun setAppUiActive(active: Boolean) {
            appUiActive = active
            instance?.updateChatServer()
        }

        fun setPassphrase(context: Context, passphrase: String) {
            prefs(context).edit().putString(KEY_PASSPHRASE, passphrase).apply()
        }

        private fun passphrase(context: Context): String =
            prefs(context).getString(KEY_PASSPHRASE, "") ?: ""

        private fun setEnabled(context: Context, enabled: Boolean) {
            prefs(context).edit().putBoolean(KEY_ENABLED, enabled).apply()
        }

        private fun prefs(context: Context) =
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    }

    private var lastState: Int = BluetoothAdapter.ERROR
    private var chatServer: BackgroundChatServer? = null

    private val adapterStateReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action != BluetoothAdapter.ACTION_STATE_CHANGED) return
            val state = intent.getIntExtra(BluetoothAdapter.EXTRA_STATE, BluetoothAdapter.ERROR)
            if (state == BluetoothAdapter.STATE_ON && lastState != BluetoothAdapter.STATE_ON) {
                showBluetoothEnabledNotification()
            }
            lastState = state
            updateChatServer()
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createChannels()
        if (!startAsForeground()) {
            stopSelf()
            return
        }

        val filter = IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            // System broadcast: must be exported so the OS can deliver it.
            registerReceiver(adapterStateReceiver, filter, Context.RECEIVER_EXPORTED)
        } else {
            registerReceiver(adapterStateReceiver, filter)
        }
        isRunning = true
        instance = this
        updateChatServer()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int = START_STICKY

    override fun onTaskRemoved(rootIntent: Intent?) {
        // App swiped away: the Flutter UI is gone, so take over receiving messages.
        setAppUiActive(false)
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        instance = null
        chatServer?.stop()
        chatServer = null
        if (isRunning) {
            try {
                unregisterReceiver(adapterStateReceiver)
            } catch (_: IllegalArgumentException) {
            }
        }
        isRunning = false
        super.onDestroy()
    }

    // ---------- Background chat server ----------

    /** Runs the background server only when the app UI is closed and Bluetooth is usable. */
    private fun updateChatServer() {
        val adapter = bluetoothAdapter()
        val shouldRun = !appUiActive && adapter != null && isAdapterOn(adapter) && hasConnectPermission()

        if (shouldRun && chatServer?.isRunning != true) {
            chatServer = BackgroundChatServer(adapter!!, ::onBackgroundMessage).also { it.start() }
        } else if (!shouldRun && chatServer != null) {
            chatServer?.stop()
            chatServer = null
        }
    }

    /** Invoked on a socket thread for every line received while the app is closed. */
    private fun onBackgroundMessage(address: String, name: String, rawLine: String) {
        // Encrypted file chunks (see FileChunkCodec on the Dart side). Files can
        // only be received while the app is open, so drop them silently here.
        if (rawLine.startsWith("EFC:")) return
        // Live call audio (see AudioFrameCodec): meaningless without the app open.
        if (rawLine.startsWith("EAC:")) return

        val key = ChatCrypto.deriveKey(passphrase(this))
        val decrypted = ChatCrypto.decrypt(rawLine, key) ?: getString(R.string.bg_message_undecryptable)

        var frameType = "chat"
        var displayText = decrypted
        var senderDisplayName = name

        try {
            val trimmed = decrypted.trim()
            if (trimmed.startsWith("{") && trimmed.endsWith("}")) {
                val json = JSONObject(trimmed)
                frameType = json.optString("type", "chat")
                val senderInJson = json.optString("senderName", "")
                if (senderInJson.isNotBlank()) {
                    senderDisplayName = senderInJson
                }
                val payload = json.optJSONObject("payload")
                if (payload != null) {
                    displayText = if (frameType == "file") {
                        val label = when (payload.optString("kind")) {
                            "image" -> "📷 Photo"
                            "video" -> "🎥 Video"
                            "audio" -> "🎤 Voice message"
                            else -> "📄 " + payload.optString("name", "File")
                        }
                        "$label · open Air Chat to receive"
                    } else {
                        payload.optString("text", decrypted)
                    }
                }
            }
        } catch (_: Exception) {
            // Unencrypted or raw legacy text fallback
        }

        // Only display notification and save if it's an actual chat message
        if (frameType == "chat") {
            BackgroundMessageStore.add(this, address, senderDisplayName, displayText, System.currentTimeMillis())
            showMessageNotification(address, senderDisplayName, displayText)
        } else if (frameType == "file") {
            // Not stored: the bytes can't be received in the background.
            showMessageNotification(address, senderDisplayName, displayText)
        } else if (frameType == "callOffer") {
            // Calls need the app open; let the user know someone tried to call.
            showMessageNotification(address, senderDisplayName, "📞 Missed voice call · open Air Chat to call back")
        }
    }

    private fun bluetoothAdapter(): BluetoothAdapter? =
        (getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager)?.adapter

    private fun isAdapterOn(adapter: BluetoothAdapter): Boolean = try {
        adapter.isEnabled
    } catch (_: SecurityException) {
        false
    }

    private fun hasConnectPermission(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED

    // ---------- Notifications ----------

    private fun startAsForeground(): Boolean {
        val notification = buildNotification(
            channelId = MONITOR_CHANNEL_ID,
            title = getString(R.string.bt_monitor_title),
            body = getString(R.string.bt_monitor_body),
            ongoing = true,
            contentIntent = launchAppIntent(),
        )
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    MONITOR_NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE,
                )
            } else {
                startForeground(MONITOR_NOTIFICATION_ID, notification)
            }
            true
        } catch (e: Exception) {
            Log.w(TAG, "startForeground failed", e)
            false
        }
    }

    private fun showBluetoothEnabledNotification() {
        notify(
            BT_STATUS_NOTIFICATION_ID,
            buildNotification(
                channelId = BT_STATUS_CHANNEL_ID,
                title = getString(R.string.bt_on_title),
                body = getString(R.string.bt_on_body),
                ongoing = false,
                contentIntent = launchAppIntent(),
            ),
        )
    }

    private fun showMessageNotification(address: String, senderName: String, message: String) {
        val notificationId = (System.currentTimeMillis() % 100000).toInt()
        notify(
            notificationId,
            buildNotification(
                channelId = MESSAGES_CHANNEL_ID,
                title = senderName,
                body = message,
                ongoing = false,
                contentIntent = launchAppIntent(address, senderName),
                bigText = true,
            ),
        )
    }

    private fun notify(id: Int, notification: Notification) {
        try {
            notificationManager().notify(id, notification)
        } catch (e: SecurityException) {
            Log.w(TAG, "Notification permission missing", e)
        }
    }

    private fun buildNotification(
        channelId: String,
        title: String,
        body: String,
        ongoing: Boolean,
        contentIntent: PendingIntent?,
        bigText: Boolean = false,
    ): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setContentIntent(contentIntent)
            .setOngoing(ongoing)
            .setAutoCancel(!ongoing)
        if (bigText) {
            builder.setStyle(Notification.BigTextStyle().bigText(body))
        }
        return builder.build()
    }

    /** Opens the app; when [address] is given, the app navigates to that chat. */
    private fun launchAppIntent(address: String? = null, name: String? = null): PendingIntent? {
        val launch = packageManager.getLaunchIntentForPackage(packageName) ?: return null
        launch.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        if (address != null) {
            launch.putExtra(EXTRA_CHAT_ADDRESS, address)
            launch.putExtra(EXTRA_CHAT_NAME, name ?: address)
        }
        return PendingIntent.getActivity(
            this,
            address?.hashCode() ?: 0,
            launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun createChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = notificationManager()

        manager.createNotificationChannel(
            NotificationChannel(
                BT_STATUS_CHANNEL_ID,
                BT_STATUS_CHANNEL_NAME,
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply { description = BT_STATUS_CHANNEL_DESC }
        )

        manager.createNotificationChannel(
            NotificationChannel(
                MESSAGES_CHANNEL_ID,
                MESSAGES_CHANNEL_NAME,
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = MESSAGES_CHANNEL_DESC
                enableVibration(true)
            }
        )

        manager.createNotificationChannel(
            NotificationChannel(
                MONITOR_CHANNEL_ID,
                MONITOR_CHANNEL_NAME,
                NotificationManager.IMPORTANCE_MIN,
            ).apply {
                description = MONITOR_CHANNEL_DESC
                setShowBadge(false)
            }
        )
    }

    private fun notificationManager(): NotificationManager =
        getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
}
