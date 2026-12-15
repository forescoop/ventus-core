package org.forescoop.ventus.ui.common

import org.junit.Assert.assertEquals
import org.junit.Test
import java.util.Locale

class WeatherUnitsFormatTest {

    private val locale = Locale.US

    @Test
    fun windSpeedConvertsFromKnots() {
        assertEquals("13 knots", formatWindSpeed(13.0, WindSpeedUnit.KNOTS, locale))
        assertEquals("24 km/h", formatWindSpeed(13.0, WindSpeedUnit.KILOMETERS_PER_HOUR, locale))
        assertEquals("7 m/s", formatWindSpeed(13.0, WindSpeedUnit.METERS_PER_SECOND, locale))
        assertEquals("4 Bft", formatWindSpeed(13.0, WindSpeedUnit.BEAUFORT, locale))
    }

    @Test
    fun knotsLabelFollowsLanguage() {
        assertEquals("13 Knoten", formatWindSpeed(13.0, WindSpeedUnit.KNOTS, Locale.GERMANY))
        assertEquals("13 nudos", formatWindSpeed(13.0, WindSpeedUnit.KNOTS, Locale.forLanguageTag("es-419")))
        assertEquals("13 nœuds", formatWindSpeed(13.0, WindSpeedUnit.KNOTS, Locale.FRANCE))
        assertEquals("13 nós", formatWindSpeed(13.0, WindSpeedUnit.KNOTS, Locale.forLanguageTag("pt-BR")))
        assertEquals("km/h", WindSpeedUnit.KILOMETERS_PER_HOUR.label(Locale.GERMANY))
    }

    @Test
    fun pressureConvertsFromHectopascals() {
        assertEquals("1012 hPa", formatPressure(1012.0, PressureUnit.HECTOPASCALS, locale))
        assertEquals("29.88 inHg", formatPressure(1012.0, PressureUnit.INCHES_OF_MERCURY, locale))
        assertEquals("759 mmHg", formatPressure(1012.0, PressureUnit.MILLIMETERS_OF_MERCURY, locale))
    }

    @Test
    fun precipitationAndWaveConvert() {
        assertEquals("2.5 mm", formatPrecipitation(2.5, PrecipitationUnit.MILLIMETERS, locale))
        assertEquals("0.10 in", formatPrecipitation(2.54, PrecipitationUnit.INCHES, locale))
        assertEquals("1.5 m", formatWaveHeight(1.5, WaveHeightUnit.METERS, locale))
        assertEquals("4.9 ft", formatWaveHeight(1.5, WaveHeightUnit.FEET, locale))
    }

    @Test
    fun preferencesParseStoredValues() {
        assertEquals(PressureUnit.INCHES_OF_MERCURY, PressureUnit.fromPreference("inHg"))
        assertEquals(PressureUnit.HECTOPASCALS, PressureUnit.fromPreference(null))
        assertEquals(PrecipitationUnit.INCHES, PrecipitationUnit.fromPreference("in"))
        assertEquals(WaveHeightUnit.FEET, WaveHeightUnit.fromPreference("ft"))
        assertEquals(FreezingLevelUnit.METERS, FreezingLevelUnit.fromPreference("m"))
    }
}
