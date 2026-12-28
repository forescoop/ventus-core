package org.forescoop.ventus.ui.common

import java.util.Locale
import org.junit.Assert.assertEquals
import org.junit.Test

class WindDirectionStyleTest {
    @Test
    fun lettersUseTheNearestOfSixteenPoints() {
        listOf(
            0.0 to "N", 11.0 to "N", 12.0 to "NNE", 45.0 to "NE", 90.0 to "E", 180.0 to "S",
            270.0 to "W", 302.0 to "WNW", 304.0 to "NW", 348.0 to "NNW", 349.0 to "N", 360.0 to "N", -90.0 to "W", 450.0 to "E"
        ).forEach { (degrees, letters) -> assertEquals("$degrees", letters, compassLetters(degrees, Locale.US)) }
    }

    @Test
    fun lettersFollowTheLanguage() {
        listOf("es-AR", "fr-FR", "pt-BR").forEach { assertEquals(it, "ONO", compassLetters(292.0, Locale.forLanguageTag(it))) }
        assertEquals("WNW", compassLetters(292.0, Locale.GERMANY))
        assertEquals("O", compassLetters(90.0, Locale.GERMANY))
    }

    @Test
    fun tappingGoesThroughTheFourStyles() {
        val visited = generateSequence(WindDirectionStyle.ARROW) { it.next() }.take(5).toList()
        assertEquals(
            listOf(WindDirectionStyle.ARROW, WindDirectionStyle.STRENGTH, WindDirectionStyle.LETTERS, WindDirectionStyle.DEGREES, WindDirectionStyle.ARROW),
            visited
        )
    }

    @Test
    fun savedStylesAreReadBackAndUnknownOnesBecomeArrows() {
        WindDirectionStyle.entries.forEach { assertEquals(it, WindDirectionStyle.fromPreference(it.key)) }
        assertEquals(WindDirectionStyle.ARROW, WindDirectionStyle.fromPreference(null))
        assertEquals(WindDirectionStyle.ARROW, WindDirectionStyle.fromPreference("other"))
    }

    @Test
    fun arrowsPointWhereTheWindGoesAndLettersSayWhereItComesFrom() {
        assertEquals("↘", formatWindDirection(315.0, WindDirectionStyle.ARROW, Locale.US))
        assertEquals("NW", formatWindDirection(315.0, WindDirectionStyle.LETTERS, Locale.US))
        assertEquals("315°", formatWindDirection(315.0, WindDirectionStyle.DEGREES, Locale.US))
        assertEquals("—", formatWindDirection(null, WindDirectionStyle.LETTERS, Locale.US))
    }

    @Test
    fun strengthGrowsInFourSteps() {
        assertEquals(
            listOf(WindStrength.LIGHT, WindStrength.LIGHT, WindStrength.MODERATE, WindStrength.STRONG, WindStrength.VERY_STRONG),
            listOf(0.0, 8.9, 9.0, 17.0, 25.0).map { WindStrength.of(it) }
        )
    }
}
