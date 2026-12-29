package org.forescoop.ventus.ui.common

import android.app.LocaleManager
import android.content.Context
import android.content.res.Resources
import android.icu.util.LocaleData
import android.icu.util.ULocale
import android.os.Build
import androidx.core.text.util.LocalePreferences
import java.util.Locale

data class ForecastUnitDefaults(
    val temperature: TemperatureUnit,
    val wind: WindSpeedUnit,
    val waveHeight: WaveHeightUnit,
    val pressure: PressureUnit,
    val precipitation: PrecipitationUnit,
    val freezingLevel: FreezingLevelUnit
) {
    companion object {
        val METRIC = of(usesImperial = false, usesFahrenheit = false)

        fun of(usesImperial: Boolean, usesFahrenheit: Boolean) = ForecastUnitDefaults(
            temperature = if (usesFahrenheit) TemperatureUnit.FAHRENHEIT else TemperatureUnit.CELSIUS,
            wind = WindSpeedUnit.KNOTS,
            waveHeight = if (usesImperial) WaveHeightUnit.FEET else WaveHeightUnit.METERS,
            pressure = if (usesImperial) PressureUnit.INCHES_OF_MERCURY else PressureUnit.HECTOPASCALS,
            precipitation = if (usesImperial) PrecipitationUnit.INCHES else PrecipitationUnit.MILLIMETERS,
            freezingLevel = if (usesImperial) FreezingLevelUnit.FEET else FreezingLevelUnit.METERS
        )

        fun system(context: Context): ForecastUnitDefaults {
            val locale = systemLocale(context)
            return of(
                usesImperial = usesImperial(locale),
                usesFahrenheit = LocalePreferences.getTemperatureUnit(locale) == LocalePreferences.TemperatureUnit.FAHRENHEIT
            )
        }

        private fun usesImperial(locale: Locale): Boolean =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                LocaleData.getMeasurementSystem(ULocale.forLocale(locale)) == LocaleData.MeasurementSystem.US
            } else {
                locale.country in setOf("US", "LR", "MM")
            }

        private fun systemLocale(context: Context): Locale {
            val locales = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                context.getSystemService(LocaleManager::class.java)?.systemLocales
            } else {
                null
            } ?: Resources.getSystem().configuration.locales
            return if (locales.isEmpty) Locale.getDefault() else locales[0]
        }
    }
}
