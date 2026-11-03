package com.example.bluetooth_chat_app

import android.util.Base64
import org.json.JSONObject
import java.security.MessageDigest
import javax.crypto.Cipher
import javax.crypto.Mac
import javax.crypto.spec.IvParameterSpec
import javax.crypto.spec.SecretKeySpec

/**
 * Native mirror of Dart `EncryptionService` (AES-256-CBC + HMAC-SHA256),
 * used to decrypt messages received while the Flutter app is closed.
 *
 * Wire format: "E2EE:" + base64(json{iv, ct, mac}).
 */
object ChatCrypto {
    private const val PREFIX = "E2EE:"
    private const val SALT = "SALT_BLUETOOTH_CHAT_E2EE_SECURE_KEY_"

    fun deriveKey(passphrase: String): ByteArray =
        MessageDigest.getInstance("SHA-256")
            .digest((SALT + passphrase).toByteArray(Charsets.UTF_8))

    /** Returns plain text, or null if the payload can't be verified/decrypted. */
    fun decrypt(rawMessage: String, key: ByteArray): String? {
        if (!rawMessage.startsWith(PREFIX)) return rawMessage // legacy / unencrypted

        return try {
            val json = JSONObject(
                String(Base64.decode(rawMessage.substring(PREFIX.length), Base64.DEFAULT), Charsets.UTF_8)
            )
            val iv = Base64.decode(json.getString("iv"), Base64.DEFAULT)
            val cipherText = Base64.decode(json.getString("ct"), Base64.DEFAULT)
            val mac = Base64.decode(json.getString("mac"), Base64.DEFAULT)

            val hmac = Mac.getInstance("HmacSHA256").apply {
                init(SecretKeySpec(key, "HmacSHA256"))
                update(iv)
            }
            if (!MessageDigest.isEqual(mac, hmac.doFinal(cipherText))) return null

            val cipher = Cipher.getInstance("AES/CBC/PKCS5Padding").apply {
                init(Cipher.DECRYPT_MODE, SecretKeySpec(key, "AES"), IvParameterSpec(iv))
            }
            String(cipher.doFinal(cipherText), Charsets.UTF_8)
        } catch (_: Exception) {
            null
        }
    }
}
