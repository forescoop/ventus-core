package org.forescoop.ventus.ui.common

import java.util.Locale
import kotlin.math.roundToInt

enum class WindDirectionStyle(val key: String, val indicator: String) {
    ARROW("arrow", "→"),
    STRENGTH("strength", "➔"),
    LETTERS("letters", "N"),
    DEGREES("degrees", "°");

    fun next(): WindDirectionStyle = entries[(ordinal + 1) % entries.size]

    companion object {
        fun fromPreference(value: String?): WindDirectionStyle = entries.firstOrNull { it.key == value } ?: ARROW
    }
}

enum class WindStrength {
    LIGHT,
    MODERATE,
    STRONG,
    VERY_STRONG;

    companion object {
        fun of(knots: Double): WindStrength = when {
            knots >= 25 -> VERY_STRONG
            knots >= 17 -> STRONG
            knots >= 9 -> MODERATE
            else -> LIGHT
        }
    }
}

private val compassPoints = listOf("N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW")

fun compassLetters(degrees: Double, locale: Locale = Locale.getDefault()): String {
    if (!degrees.isFinite()) return "—"
    val normalized = (degrees % 360.0 + 360.0) % 360.0
    val point = compassPoints[(normalized / 22.5).roundToInt() % compassPoints.size]
    return when (locale.language) {
        "es", "fr", "pt" -> point.replace("W", "O")
        "de" -> point.replace("E", "O")
        else -> point
    }
}

fun formatWindDirection(degrees: Double?, style: WindDirectionStyle, locale: Locale = Locale.getDefault()): String =
    if (style == WindDirectionStyle.LETTERS && degrees != null) compassLetters(degrees, locale)
    else formatWindDirection(degrees, showDegrees = style == WindDirectionStyle.DEGREES)
