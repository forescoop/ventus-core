//
//  VentusCityTest.kt
//  Ventus
//

package org.forescoop.ventus.data.location

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test
import java.util.Locale

class VentusCityTest {
    @Test
    fun everyCityNamesACountryNotAContinent() {
        for (city in ForecastLocations.cities) {
            assertEquals(city.spotId, 2, city.countryCode.length)
            assertFalse(city.spotId, city.region in listOf("Asia", "Africa", "Oceania", "Europe"))
            assertFalse(city.spotId, Locale("", city.countryCode).getDisplayCountry(Locale.ENGLISH).isBlank())
        }
    }

    @Test
    fun regionIsShownInTheAppLanguage() {
        val previous = Locale.getDefault()
        try {
            Locale.setDefault(Locale("es"))
            assertEquals("Japón", ForecastLocations.city("tokyo")!!.localizedRegion)
            Locale.setDefault(Locale.ENGLISH)
            assertEquals("Argentina", ForecastLocations.city("bariloche")!!.localizedRegion)
        } finally {
            Locale.setDefault(previous)
        }
    }
}
