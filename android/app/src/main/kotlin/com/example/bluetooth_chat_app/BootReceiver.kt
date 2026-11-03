package com.example.bluetooth_chat_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Restarts [BluetoothMonitorService] after a device reboot or app update,
 * but only if the user/app had it enabled before.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED -> {
                if (BluetoothMonitorService.isEnabled(context)) {
                    BluetoothMonitorService.start(context)
                }
            }
        }
    }
}
