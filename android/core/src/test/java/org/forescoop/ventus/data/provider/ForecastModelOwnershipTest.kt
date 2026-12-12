package org.forescoop.ventus.data.provider

import org.forescoop.ventus.data.model.SpotForecast
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ForecastModelOwnershipTest {
    private class Provider(
        override val name: String,
        override val models: List<ForecastModelInfo>,
        private val prefix: String? = null,
        private val label: String? = null
    ) : ForecastProvider {
        override val id = name.lowercase()
        override val defaultModelIds = models.take(1).map { it.id }
        override val shortName: String get() = label ?: super.shortName
        override fun recognizes(modelId: String): Boolean =
            prefix?.let { modelId.startsWith(it) && modelId.length > it.length } ?: super.recognizes(modelId)
        override suspend fun forecast(location: ForecastLocation, modelIds: List<String>) = SpotForecast()
        override suspend fun searchPlaces(query: String, languageCode: String) = emptyList<ForecastLocation>()
    }

    private val openMeteo = Provider("Open-Meteo", listOf(ForecastModelInfo("9001", "ICON", "Open-Meteo"), ForecastModelInfo("9002", "GFS", "Open-Meteo")))
    private val windguru = Provider("Windguru", listOf(ForecastModelInfo("WG-3", "GFS 13 km", "Windguru")), prefix = "WG-", label = "WG")
    private val combined = CombinedForecastProvider(listOf(openMeteo, windguru))

    @Test
    fun prefixedModelsBelongToTheirProviderEvenWhenNotListedYet() {
        assertTrue(combined.recognizes("WG-45"))
        assertEquals(windguru, combined.owner("WG-45"))
        assertEquals(openMeteo, combined.owner("9001"))
        assertFalse(combined.recognizes("45"))
    }

    @Test
    fun sourceLabelNamesTheProvidersOfTheChosenModels() {
        assertEquals("OM", openMeteo.shortName)
        assertEquals(listOf("OM"), combined.sourceShortNames(listOf("9001")))
        assertEquals(listOf("WG"), combined.sourceShortNames(listOf("WG-3")))
        assertEquals(listOf("OM", "WG"), combined.sourceShortNames(listOf("WG-3", "9002")))
        assertEquals(listOf("OM"), combined.sourceShortNames(listOf("unknown")))
    }

    @Test
    fun savedSelectionKeepsModelsTheProviderHasNotListedYet() {
        assertEquals(setOf("9001", "WG-45"), ForecastModelSelection.selection("9001,WG-45,45", combined))
        assertEquals("9001,WG-45", ForecastModelSelection.stored(setOf("WG-45", "9001", "45"), combined))
    }

    @Test
    fun choosingKeepsModelsThatAreNotShownRightNow() {
        val previous = setOf("9001", "9002", "WG-3")
        assertEquals(setOf("9001", "WG-3"), ForecastModelSelection.afterChoosing(setOf("9001"), previous, listOf("9001", "9002")))
        assertEquals(setOf("9002"), ForecastModelSelection.afterChoosing(setOf("9002"), previous, listOf("9001", "9002", "WG-3")))
    }
}
