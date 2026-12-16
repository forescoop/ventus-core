package org.forescoop.ventus.data.provider

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.security.KeyStore
import java.util.concurrent.ConcurrentHashMap
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

interface ProviderApiKeyStore {
    fun get(id: String): String?
    fun set(id: String, key: String?)
}

class InMemoryProviderApiKeyStore : ProviderApiKeyStore {
    private val keys = ConcurrentHashMap<String, String>()

    override fun get(id: String): String? = keys[id]

    override fun set(id: String, key: String?) {
        val trimmed = key?.trim()
        if (trimmed.isNullOrEmpty()) keys.remove(id) else keys[id] = trimmed
    }
}

class KeystoreProviderApiKeyStore(context: Context) : ProviderApiKeyStore {
    private val preferences = context.applicationContext.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)

    override fun get(id: String): String? {
        val stored = preferences.getString(id, null) ?: return null
        return runCatching {
            val (iv, cipherText) = stored.split(SEPARATOR, limit = 2).map { Base64.decode(it, Base64.NO_WRAP) }
            val cipher = Cipher.getInstance(TRANSFORMATION)
            cipher.init(Cipher.DECRYPT_MODE, secretKey(), GCMParameterSpec(TAG_BITS, iv))
            String(cipher.doFinal(cipherText), Charsets.UTF_8)
        }.getOrNull()
    }

    override fun set(id: String, key: String?) {
        val trimmed = key?.trim()
        if (trimmed.isNullOrEmpty()) {
            preferences.edit().remove(id).apply()
            return
        }
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.ENCRYPT_MODE, secretKey())
        val cipherText = cipher.doFinal(trimmed.toByteArray(Charsets.UTF_8))
        val value = Base64.encodeToString(cipher.iv, Base64.NO_WRAP) + SEPARATOR + Base64.encodeToString(cipherText, Base64.NO_WRAP)
        preferences.edit().putString(id, value).apply()
    }

    @Synchronized
    private fun secretKey(): SecretKey {
        val keyStore = KeyStore.getInstance(KEYSTORE).apply { load(null) }
        (keyStore.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE)
        generator.init(
            KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build()
        )
        return generator.generateKey()
    }

    companion object {
        const val ALIAS = "ventus-provider-keys"
        const val PREFERENCES = "provider_keys"
        private const val KEYSTORE = "AndroidKeyStore"
        private const val TRANSFORMATION = "AES/GCM/NoPadding"
        private const val TAG_BITS = 128
        private const val SEPARATOR = ":"
    }
}

object ProviderApiKeys {
    @Volatile
    var store: ProviderApiKeyStore = InMemoryProviderApiKeyStore()

    fun apiKey(id: String): String? = store.get(id)?.trim()?.takeIf { it.isNotEmpty() }

    fun hasApiKey(id: String): Boolean = apiKey(id) != null

    fun setApiKey(id: String, key: String?) = store.set(id, key?.trim()?.takeIf { it.isNotEmpty() })
}
