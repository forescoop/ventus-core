//
//  MoonCalculator.kt
//  Ventus
//

package org.forescoop.ventus.data.model

import java.util.Date
import kotlin.math.abs
import kotlin.math.asin
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt

object MoonCalculator {
    enum class Event { RISE, SET }

    enum class Phase {
        NEW_MOON, WAXING_CRESCENT, FIRST_QUARTER, WAXING_GIBBOUS,
        FULL_MOON, WANING_GIBBOUS, THIRD_QUARTER, WANING_CRESCENT
    }

    fun phaseAngle(at: Date): Double {
        val d = daysSinceEpoch(at)
        return normalized(moon(d).longitude - sun(d).longitude)
    }

    fun illumination(phaseAngle: Double): Double = (1 - cos(phaseAngle * RADIANS)) / 2

    fun phase(phaseAngle: Double): Phase {
        val a = normalized(phaseAngle)
        return when {
            a >= 22.5 && a < 67.5 -> Phase.WAXING_CRESCENT
            a >= 67.5 && a < 112.5 -> Phase.FIRST_QUARTER
            a >= 112.5 && a < 157.5 -> Phase.WAXING_GIBBOUS
            a >= 157.5 && a < 202.5 -> Phase.FULL_MOON
            a >= 202.5 && a < 247.5 -> Phase.WANING_GIBBOUS
            a >= 247.5 && a < 292.5 -> Phase.THIRD_QUARTER
            a >= 292.5 && a < 337.5 -> Phase.WANING_CRESCENT
            else -> Phase.NEW_MOON
        }
    }

    fun nextEvent(event: Event, after: Date, latitude: Double, longitude: Double, limitDays: Double = 2.0): Date? {
        val step = 600_000L
        val start = after.time
        val end = start + (limitDays * 86_400_000).toLong()
        var previousTime = start
        var previous = altitudeAboveRiseSetHorizon(previousTime, latitude, longitude)
        while (previousTime < end) {
            val time = min(previousTime + step, end)
            val value = altitudeAboveRiseSetHorizon(time, latitude, longitude)
            val crosses = if (event == Event.RISE) previous < 0 && value >= 0 else previous >= 0 && value < 0
            if (crosses) return Date(refine(event, previousTime, time, latitude, longitude))
            previousTime = time
            previous = value
        }
        return null
    }

    internal fun altitudeAboveRiseSetHorizon(millis: Long, latitude: Double, longitude: Double): Double {
        val d = daysSinceEpoch(millis)
        val position = moon(d)
        val obliquity = (23.4393 - 3.563e-7 * d) * RADIANS
        val lon = position.longitude * RADIANS
        val lat = position.latitude * RADIANS
        val x = cos(lon) * cos(lat)
        val y = sin(lon) * cos(lat) * cos(obliquity) - sin(lat) * sin(obliquity)
        val z = sin(lon) * cos(lat) * sin(obliquity) + sin(lat) * cos(obliquity)
        val rightAscension = atan2(y, x)
        val declination = atan2(z, sqrt(x * x + y * y))
        val siderealTime = normalized(280.46061837 + 360.98564736629 * (julianDay(millis) - 2_451_545) + longitude) * RADIANS
        val hourAngle = siderealTime - rightAscension
        val phi = latitude * RADIANS
        val geocentric = asin(sin(phi) * sin(declination) + cos(phi) * cos(declination) * cos(hourAngle))
        val parallax = asin(1 / position.distance)
        val topocentric = geocentric - parallax * cos(geocentric)
        val semidiameter = asin(0.2725 / position.distance)
        val refraction = 34.0 / 60 * RADIANS
        return (topocentric + semidiameter + refraction) / RADIANS
    }

    private const val RADIANS = Math.PI / 180

    private fun refine(event: Event, start: Long, end: Long, latitude: Double, longitude: Double): Long {
        var low = start.toDouble()
        var high = end.toDouble()
        while (high - low > 1000) {
            val middle = low + (high - low) / 2
            val above = altitudeAboveRiseSetHorizon(middle.toLong(), latitude, longitude) >= 0
            if (above == (event == Event.RISE)) high = middle else low = middle
        }
        return (low + (high - low) / 2).toLong()
    }

    private fun julianDay(millis: Long): Double = millis / 86_400_000.0 + 2_440_587.5

    private fun daysSinceEpoch(date: Date): Double = daysSinceEpoch(date.time)

    private fun daysSinceEpoch(millis: Long): Double = julianDay(millis) - 2_451_543.5

    private fun normalized(degrees: Double): Double {
        val value = degrees % 360
        return if (value < 0) value + 360 else value
    }

    private class SunPosition(val longitude: Double, val meanAnomaly: Double, val meanLongitude: Double)

    private class MoonPosition(val longitude: Double, val latitude: Double, val distance: Double)

    private fun sun(d: Double): SunPosition {
        val w = 282.9404 + 4.70935e-5 * d
        val e = 0.016709 - 1.151e-9 * d
        val m = normalized(356.0470 + 0.9856002585 * d)
        val eccentricAnomaly = m + e / RADIANS * sin(m * RADIANS) * (1 + e * cos(m * RADIANS))
        val xv = cos(eccentricAnomaly * RADIANS) - e
        val yv = sqrt(1 - e * e) * sin(eccentricAnomaly * RADIANS)
        val v = atan2(yv, xv) / RADIANS
        return SunPosition(normalized(v + w), m, normalized(m + w))
    }

    private fun moon(d: Double): MoonPosition {
        val n = normalized(125.1228 - 0.0529538083 * d)
        val i = 5.1454
        val w = normalized(318.0634 + 0.1643573223 * d)
        val a = 60.2666
        val e = 0.054900
        val m = normalized(115.3654 + 13.0649929509 * d)

        var eccentricAnomaly = m + e / RADIANS * sin(m * RADIANS) * (1 + e * cos(m * RADIANS))
        repeat(5) {
            eccentricAnomaly -= (eccentricAnomaly - e / RADIANS * sin(eccentricAnomaly * RADIANS) - m) / (1 - e * cos(eccentricAnomaly * RADIANS))
        }
        val xv = a * (cos(eccentricAnomaly * RADIANS) - e)
        val yv = a * sqrt(1 - e * e) * sin(eccentricAnomaly * RADIANS)
        val v = atan2(yv, xv) / RADIANS
        var r = sqrt(xv * xv + yv * yv)

        val vw = (v + w) * RADIANS
        val xh = r * (cos(n * RADIANS) * cos(vw) - sin(n * RADIANS) * sin(vw) * cos(i * RADIANS))
        val yh = r * (sin(n * RADIANS) * cos(vw) + cos(n * RADIANS) * sin(vw) * cos(i * RADIANS))
        val zh = r * sin(vw) * sin(i * RADIANS)
        var longitude = atan2(yh, xh) / RADIANS
        var latitude = atan2(zh, sqrt(xh * xh + yh * yh)) / RADIANS

        val sun = sun(d)
        val ms = sun.meanAnomaly * RADIANS
        val mm = m * RADIANS
        val lm = normalized(m + w + n)
        val dd = (lm - sun.meanLongitude) * RADIANS
        val f = (lm - n) * RADIANS

        longitude += -1.274 * sin(mm - 2 * dd) +
            0.658 * sin(2 * dd) -
            0.186 * sin(ms) -
            0.059 * sin(2 * mm - 2 * dd) -
            0.057 * sin(mm - 2 * dd + ms) +
            0.053 * sin(mm + 2 * dd) +
            0.046 * sin(2 * dd - ms) +
            0.041 * sin(mm - ms) -
            0.035 * sin(dd) -
            0.031 * sin(mm + ms) -
            0.015 * sin(2 * f - 2 * dd) +
            0.011 * sin(mm - 4 * dd)
        latitude += -0.173 * sin(f - 2 * dd) -
            0.055 * sin(mm - f - 2 * dd) -
            0.046 * sin(mm + f - 2 * dd) +
            0.033 * sin(f + 2 * dd) +
            0.017 * sin(2 * mm + f)
        r += -0.58 * cos(mm - 2 * dd) - 0.46 * cos(2 * dd)

        return MoonPosition(normalized(longitude), latitude, r)
    }

    internal fun angularDifference(a: Double, b: Double): Double {
        val difference = abs(a - b) % 360
        return min(difference, 360 - difference)
    }
}
