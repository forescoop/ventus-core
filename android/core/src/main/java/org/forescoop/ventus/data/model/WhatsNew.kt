package org.forescoop.ventus.data.model

import android.content.Context
import com.google.gson.Gson
import java.util.Locale

data class WhatsNew(
    val version: String = "",
    val next: String = "",
    val new: List<Map<String, String>> = emptyList(),
    val soon: List<Map<String, String>> = emptyList(),
) {
    fun newItems(language: String = currentLanguage()): List<String> = texts(new, language)

    fun soonItems(language: String = currentLanguage()): List<String> = texts(soon, language)

    companion object {
        const val FILE_NAME = "whats-new.json"

        fun parse(json: String): WhatsNew? = runCatching { Gson().fromJson(json, WhatsNew::class.java) }.getOrNull()

        fun load(context: Context): WhatsNew? = runCatching {
            context.assets.open(FILE_NAME).bufferedReader().use { parse(it.readText()) }
        }.getOrNull()

        fun currentLanguage(): String = Locale.getDefault().language.take(2)

        internal fun texts(items: List<Map<String, String>>, language: String): List<String> =
            items.mapNotNull { it[language] ?: it["en"] }
    }
}
