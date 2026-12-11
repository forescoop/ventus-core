//
//  ForecastMoonCalendar.kt
//  Ventus
//

package org.forescoop.ventus.data.model

import org.forescoop.ventus.core.R
import java.util.*
import java.util.concurrent.ConcurrentHashMap

object ForecastMoonCalendar {
    private val cache = ConcurrentHashMap<String, ForecastMoonInfo>()

    @Volatile
    var isEnabled: Boolean = true

    fun info(forecast: SpotForecast, onDate: Date): ForecastMoonInfo? {
        if (!isEnabled) return null
        if (forecast.latitude == 0.0 && forecast.longitude == 0.0) return null
        if (forecast.latitude !in -90.0..90.0 || forecast.longitude !in -180.0..180.0) return null

        val tz = if (forecast.tz != null) TimeZone.getTimeZone(forecast.tz) else TimeZone.getDefault()
        val calendar = Calendar.getInstance(tz).apply { 
            time = onDate
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val day = calendar.time
        
        val key = String.format(Locale.US, "%.3f,%.3f,%d", forecast.latitude, forecast.longitude, day.time)
        cache[key]?.let { return it }

        val phaseAngle = MoonCalculator.phaseAngle(day)
        val info = ForecastMoonInfo(
            day = day,
            phaseNameResId = getPhaseResId(phaseAngle),
            illumination = MoonCalculator.illumination(phaseAngle),
            symbolName = getPhaseSymbol(phaseAngle),
            moonrise = MoonCalculator.nextEvent(MoonCalculator.Event.RISE, day, forecast.latitude, forecast.longitude, limitDays = 1.0),
            moonset = MoonCalculator.nextEvent(MoonCalculator.Event.SET, day, forecast.latitude, forecast.longitude, limitDays = 1.0)
        )
        cache[key] = info
        return info
    }

    private fun getPhaseResId(angle: Double): Int = when (MoonCalculator.phase(angle)) {
        MoonCalculator.Phase.NEW_MOON -> R.string.moon_new
        MoonCalculator.Phase.WAXING_CRESCENT -> R.string.moon_waxing_crescent
        MoonCalculator.Phase.FIRST_QUARTER -> R.string.moon_first_quarter
        MoonCalculator.Phase.WAXING_GIBBOUS -> R.string.moon_waxing_gibbous
        MoonCalculator.Phase.FULL_MOON -> R.string.moon_full
        MoonCalculator.Phase.WANING_GIBBOUS -> R.string.moon_waning_gibbous
        MoonCalculator.Phase.THIRD_QUARTER -> R.string.moon_last_quarter
        MoonCalculator.Phase.WANING_CRESCENT -> R.string.moon_waning_crescent
    }

    private fun getPhaseSymbol(angle: Double): String {
        val normalized = (angle % 360 + 360) % 360
        return when (normalized) {
            in 0.0..22.5, in 337.5..360.0 -> "moonphase.new.moon"
            in 22.5..67.5 -> "moonphase.waxing.crescent"
            in 67.5..112.5 -> "moonphase.first.quarter"
            in 112.5..157.5 -> "moonphase.waxing.gibbous"
            in 157.5..202.5 -> "moonphase.full.moon"
            in 202.5..247.5 -> "moonphase.waning.gibbous"
            in 247.5..292.5 -> "moonphase.last.quarter"
            else -> "moonphase.waning.crescent"
        }
    }

    fun events(forecast: SpotForecast, start: Date, end: Date): List<Pair<Date, String>> {
        if (!isEnabled || start >= end) return emptyList()
        val tz = if (forecast.tz != null) TimeZone.getTimeZone(forecast.tz) else TimeZone.getDefault()
        val calendar = Calendar.getInstance(tz).apply { time = start }
        val events = mutableListOf<Pair<Date, String>>()
        
        var current = calendar.time
        while (current < end) {
            info(forecast, current)?.let { info ->
                info.moonrise?.let { if (it >= start && it < end) events.add(it to "moonrise") }
                info.moonset?.let { if (it >= start && it < end) events.add(it to "moonset") }
            }
            calendar.add(Calendar.DAY_OF_YEAR, 1)
            calendar.set(Calendar.HOUR_OF_DAY, 0)
            current = calendar.time
        }
        return events.sortedBy { it.first }
    }
}
