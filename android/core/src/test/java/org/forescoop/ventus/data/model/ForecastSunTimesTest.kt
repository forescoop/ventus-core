//

package org.forescoop.ventus.data.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.Date

class ForecastSunTimesTest {
    private val midnight = 1_781_913_600L

    private fun forecast(sunrise: String?, sunset: String?) = SpotForecast(sunrise = sunrise, sunset = sunset, tz = "UTC")

    private fun date(hour: Int) = Date((midnight + hour * 3_600) * 1_000)

    @Test
    fun sunsetAfterMidnightKeepsTheDayLit() {
        val reykjavik = forecast("02:55", "00:03")
        assertTrue(reykjavik.isDaylight(date(12)))
        assertTrue(reykjavik.isDaylight(date(23)))
        assertTrue(reykjavik.isDaylight(date(0)))
        assertFalse(reykjavik.isDaylight(date(1)))
    }

    @Test
    fun polarNightIsAlwaysDarkWithoutSunTimes() {
        val tromso = forecast("00:00", "00:00")
        assertFalse(tromso.isDaylight(date(0)))
        assertFalse(tromso.isDaylight(date(12)))
        assertNull(tromso.sunriseDate(date(0)))
        assertNull(tromso.sunsetDate(date(0)))
    }

    @Test
    fun missingSunTimesMeanDaylight() {
        assertTrue(forecast(null, null).isDaylight(date(0)))
    }

    @Test
    fun ordinaryDaysAreUnchanged() {
        val bariloche = forecast("06:09", "21:16")
        assertFalse(bariloche.isDaylight(date(5)))
        assertTrue(bariloche.isDaylight(date(12)))
        assertFalse(bariloche.isDaylight(date(22)))
        assertNotNull(bariloche.sunriseDate(date(12)))
    }

    @Test
    fun runStampNeedsARealModelRun() {
        assertNull(Forecast(initStamp = midnight).runStamp)
        assertNull(Forecast(initStamp = midnight, initDate = "").runStamp)
        assertEquals(midnight, Forecast(initStamp = midnight, initDate = "2026-06-20 00:00:00").runStamp)
    }
}
