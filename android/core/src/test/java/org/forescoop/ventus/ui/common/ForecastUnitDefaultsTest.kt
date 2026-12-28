package org.forescoop.ventus.ui.common

import org.forescoop.ventus.data.local.PreferenceStore
import org.junit.Assert.assertEquals
import org.junit.Test

class ForecastUnitDefaultsTest {
    @Test
    fun windAlwaysStartsInKnots() {
        for (imperial in listOf(true, false)) {
            assertEquals(WindSpeedUnit.KNOTS, ForecastUnitDefaults.of(imperial, imperial).wind)
        }
    }

    @Test
    fun imperialRegionStartsInImperialUnits() {
        assertEquals(
            ForecastUnitDefaults(
                TemperatureUnit.FAHRENHEIT, WindSpeedUnit.KNOTS, WaveHeightUnit.FEET,
                PressureUnit.INCHES_OF_MERCURY, PrecipitationUnit.INCHES, FreezingLevelUnit.FEET
            ),
            ForecastUnitDefaults.of(usesImperial = true, usesFahrenheit = true)
        )
    }

    @Test
    fun temperatureIsIndependentFromTheRegion() {
        val units = ForecastUnitDefaults.of(usesImperial = false, usesFahrenheit = true)
        assertEquals(TemperatureUnit.FAHRENHEIT, units.temperature)
        assertEquals(PrecipitationUnit.MILLIMETERS, units.precipitation)
    }

    @Test
    fun storedValuesWinOverDefaults() {
        assertEquals(WaveHeightUnit.METERS, WaveHeightUnit.fromPreference("m", WaveHeightUnit.FEET))
        assertEquals(FreezingLevelUnit.METERS, FreezingLevelUnit.fromPreference("m", FreezingLevelUnit.FEET))
        assertEquals(PrecipitationUnit.MILLIMETERS, PrecipitationUnit.fromPreference("mm", PrecipitationUnit.INCHES))
        assertEquals(PressureUnit.HECTOPASCALS, PressureUnit.fromPreference("hPa", PressureUnit.INCHES_OF_MERCURY))
        assertEquals(PressureUnit.INCHES_OF_MERCURY, PressureUnit.fromPreference(null, PressureUnit.INCHES_OF_MERCURY))
    }

    @Test
    fun existingInstallsKeepTheMetricUnitsTheyShowed() {
        val saved = PreferenceStore.PREVIOUS_UNITS
        val imperial = ForecastUnitDefaults.of(usesImperial = true, usesFahrenheit = true)
        val kept = ForecastUnitDefaults(
            requireNotNull(TemperatureUnit.fromWindguruPreference(saved[PreferenceStore.KEY_TEMP_UNIT])),
            requireNotNull(WindSpeedUnit.fromWindguruPreference(saved[PreferenceStore.KEY_WIND_UNIT])),
            WaveHeightUnit.fromPreference(saved[PreferenceStore.KEY_WAVE_HEIGHT_UNIT], imperial.waveHeight),
            PressureUnit.fromPreference(saved[PreferenceStore.KEY_PRESSURE_UNIT], imperial.pressure),
            PrecipitationUnit.fromPreference(saved[PreferenceStore.KEY_PRECIP_UNIT], imperial.precipitation),
            FreezingLevelUnit.fromPreference(saved[PreferenceStore.KEY_FREEZING_LEVEL_UNIT], imperial.freezingLevel)
        )
        assertEquals(ForecastUnitDefaults.METRIC, kept)
    }
}
