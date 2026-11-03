package com.example.bluetooth_chat_app

import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothServerSocket
import android.bluetooth.BluetoothSocket
import android.util.Log
import java.io.BufferedReader
import java.io.IOException
import java.io.InputStreamReader
import java.util.UUID
import java.util.concurrent.CopyOnWriteArrayList

/**
 * Minimal RFCOMM chat server used while the Flutter app is closed.
 *
 * Speaks the same protocol as the Dart side (`BluetoothDataSource`):
 * SPP UUID, UTF-8 text lines terminated by "\r\n".
 */
class BackgroundChatServer(
    private val adapter: BluetoothAdapter,
    private val onMessage: (address: String, name: String, rawLine: String) -> Unit,
) {
    companion object {
        private const val TAG = "BackgroundChatServer"
        private const val SERVICE_NAME = "BluetoothChatApp"
        private val SPP_UUID: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
        private const val RETRY_DELAY_MS = 3000L
        private const val MAX_OPEN_ATTEMPTS = 10
    }

    @Volatile
    var isRunning: Boolean = false
        private set

    @Volatile
    private var serverSocket: BluetoothServerSocket? = null
    private var acceptThread: Thread? = null
    private val clients = CopyOnWriteArrayList<BluetoothSocket>()

    fun start() {
        if (isRunning) return
        isRunning = true
        acceptThread = Thread(::acceptLoop, "BgChatAccept").apply {
            isDaemon = true
            start()
        }
    }

    fun stop() {
        if (!isRunning) return
        isRunning = false
        closeServerSocket()
        clients.forEach { closeQuietly(it) }
        clients.clear()
        acceptThread?.interrupt()
        acceptThread = null
    }

    private fun acceptLoop() {
        var failedOpens = 0
        while (isRunning) {
            val server = serverSocket ?: openServerSocket()?.also { serverSocket = it }
            if (server == null) {
                // The app's own (Dart) server may still be releasing the channel.
                if (++failedOpens >= MAX_OPEN_ATTEMPTS || !sleepForRetry()) break
                continue
            }
            failedOpens = 0
            try {
                handleClient(server.accept())
            } catch (e: IOException) {
                closeServerSocket()
                if (!isRunning || !sleepForRetry()) break
            }
        }
        isRunning = false
    }

    @SuppressLint("MissingPermission")
    private fun openServerSocket(): BluetoothServerSocket? = try {
        adapter.listenUsingRfcommWithServiceRecord(SERVICE_NAME, SPP_UUID)
    } catch (_: Exception) {
        try {
            adapter.listenUsingInsecureRfcommWithServiceRecord(SERVICE_NAME, SPP_UUID)
        } catch (e: Exception) {
            Log.w(TAG, "Unable to open server socket", e)
            null
        }
    }

    @SuppressLint("MissingPermission")
    private fun handleClient(socket: BluetoothSocket) {
        clients.add(socket)
        val address = socket.remoteDevice.address
        val name = socket.remoteDevice.name?.takeIf { it.isNotBlank() } ?: address

        Thread({
            try {
                BufferedReader(InputStreamReader(socket.inputStream, Charsets.UTF_8)).use { reader ->
                    while (isRunning) {
                        val line = reader.readLine() ?: break // readLine strips "\n" / "\r\n"
                        if (line.isNotEmpty()) onMessage(address, name, line)
                    }
                }
            } catch (_: IOException) {
                // Peer disconnected or server stopped.
            } finally {
                clients.remove(socket)
                closeQuietly(socket)
            }
        }, "BgChatClient").apply {
            isDaemon = true
            start()
        }
    }

    private fun sleepForRetry(): Boolean = try {
        Thread.sleep(RETRY_DELAY_MS)
        isRunning
    } catch (_: InterruptedException) {
        false
    }

    private fun closeServerSocket() {
        try {
            serverSocket?.close()
        } catch (_: IOException) {
        }
        serverSocket = null
    }

    private fun closeQuietly(socket: BluetoothSocket) {
        try {
            socket.close()
        } catch (_: IOException) {
        }
    }
}
