package org.forescoop.ventus.data.remote

import android.content.Context
import android.content.pm.ApplicationInfo
import androidx.core.content.edit
import com.google.firebase.FirebaseApp
import com.google.firebase.remoteconfig.FirebaseRemoteConfig
import com.google.firebase.remoteconfig.FirebaseRemoteConfigSettings
import com.google.gson.Gson
import com.google.gson.reflect.TypeToken
import java.io.File

object RemoteConfigSync {
    private const val PREFS = "remote_settings"
    private const val KEY_VALUES = "values"
    private const val FETCH_INTERVAL_SECONDS = 3_600L

    fun start(context: Context) {
        val appContext = context.applicationContext
        File(appContext.filesDir, "WindguruFineTuneRemote.json").delete()
        val cached = RemoteSettings.parse(storedValues(appContext))
        RemoteSettings.current = cached
        RemoteSettings.publish(cached)
        refresh(appContext)
    }

    fun refresh(context: Context) {
        val appContext = context.applicationContext
        val app = runCatching {
            FirebaseApp.getApps(appContext).firstOrNull() ?: FirebaseApp.initializeApp(appContext)
        }.getOrNull() ?: return
        val config = runCatching { FirebaseRemoteConfig.getInstance(app) }.getOrNull() ?: return
        config.setConfigSettingsAsync(
            FirebaseRemoteConfigSettings.Builder().setMinimumFetchIntervalInSeconds(fetchIntervalSeconds(appContext)).build()
        )
        config.fetchAndActivate().addOnCompleteListener {
            val values = RemoteSettings.KEYS.associateWith { config.getString(it) }.filterValues { it.isNotBlank() }
            store(appContext, values)
            RemoteSettings.publish(RemoteSettings.current.withImmediateValues(RemoteSettings.parse(values)))
        }
    }

    private fun fetchIntervalSeconds(context: Context): Long =
        if (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0) 0L else FETCH_INTERVAL_SECONDS

    private fun storedValues(context: Context): Map<String, String> {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY_VALUES, null) ?: return emptyMap()
        return runCatching {
            Gson().fromJson<Map<String, String>>(raw, object : TypeToken<Map<String, String>>() {}.type)
        }.getOrNull().orEmpty()
    }

    private fun store(context: Context, values: Map<String, String>) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit { putString(KEY_VALUES, Gson().toJson(values)) }
    }
}
