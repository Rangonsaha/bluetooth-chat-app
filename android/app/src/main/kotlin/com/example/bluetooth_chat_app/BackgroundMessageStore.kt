package com.example.bluetooth_chat_app

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/**
 * Persists chat messages received by [BackgroundChatServer] while the Flutter
 * app is closed, so the app can merge them into chat history on next launch.
 */
object BackgroundMessageStore {
    private const val PREFS_NAME = "background_chat_store"
    private const val KEY_MESSAGES = "pending_messages"
    private const val MAX_MESSAGES = 500

    @Synchronized
    fun add(context: Context, address: String, name: String, text: String, timestampMillis: Long) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val list = JSONArray(prefs.getString(KEY_MESSAGES, "[]"))
        list.put(
            JSONObject()
                .put("address", address)
                .put("name", name)
                .put("text", text)
                .put("timestamp", timestampMillis)
        )
        val trimmed = if (list.length() > MAX_MESSAGES) {
            JSONArray().also { out ->
                for (i in list.length() - MAX_MESSAGES until list.length()) out.put(list.get(i))
            }
        } else {
            list
        }
        prefs.edit().putString(KEY_MESSAGES, trimmed.toString()).apply()
    }

    /** Returns all stored messages and clears the store. */
    @Synchronized
    fun consumeAll(context: Context): List<Map<String, Any>> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val list = JSONArray(prefs.getString(KEY_MESSAGES, "[]"))
        prefs.edit().remove(KEY_MESSAGES).apply()

        return (0 until list.length()).map { i ->
            val item = list.getJSONObject(i)
            mapOf(
                "address" to item.getString("address"),
                "name" to item.getString("name"),
                "text" to item.getString("text"),
                "timestamp" to item.getLong("timestamp"),
            )
        }
    }
}
