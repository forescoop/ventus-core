package org.forescoop.ventus.data.provider

import kotlinx.coroutines.runBlocking
import org.forescoop.ventus.data.model.ForecastModel
import org.forescoop.ventus.data.model.MIX_MODEL_ID
import org.forescoop.ventus.data.model.SpotForecast
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.io.IOException

class CombinedForecastProviderTest {
    private class FakeProvider(
        override val id: String,
        override val defaultModelIds: List<String>,
        private val failure: Exception? = null,
        vararg ids: String
    ) : ForecastProvider {
        override val name = id.uppercase()
        override val models = ids.map { ForecastModelInfo(it, it, id) }
        val requests = mutableListOf<List<String>>()
        override suspend fun forecast(location: ForecastLocation, modelIds: List<String>): SpotForecast {
            requests += modelIds
            failure?.let { throw it }
            return SpotForecast(spotName = id, forecasts = listOf(ForecastModel(MIX_MODEL_ID)) + modelIds.map { ForecastModel(it) })
        }
        override suspend fun searchPlaces(query: String, languageCode: String): List<ForecastLocation> {
            failure?.let { throw it }
            return listOf(ForecastLocation(0.0, 0.0, "$id:$query"))
        }
    }

    private val place = ForecastLocation(-41.1, -71.3, "Bariloche")

    @Test
    fun reportsAProviderOutOfCalls() = runBlocking {
        val limit = ForecastProviderLimitException("sg", "Stormglass", 10, 1_765_238_400_000)
        val forecast = CombinedForecastProvider(listOf(
            FakeProvider("om", listOf("a"), null, "a"),
            FakeProvider("sg", listOf("s"), limit, "s")
        )).forecast(place, listOf("a", "s"))
        assertEquals(listOf("a"), forecast.forecasts.map { it.model }.filter { it != MIX_MODEL_ID })
        assertEquals(listOf(limit), forecast.providerLimits)
        val other = CombinedForecastProvider(listOf(
            FakeProvider("om", listOf("a"), null, "a"),
            FakeProvider("sg", listOf("s"), IOException("down"), "s")
        )).forecast(place, listOf("a", "s"))
        assertEquals(emptyList<ForecastProviderLimitException>(), other.providerLimits)
    }

    @Test
    fun callsResetAtTheNextUtcMidnight() {
        assertEquals(1_765_238_400_000, ForecastProviderLimitException.nextUtcMidnight(1_765_238_399_000))
        assertEquals(1_765_324_800_000, ForecastProviderLimitException.nextUtcMidnight(1_765_238_400_000))
    }

    @Test
    fun offersEveryProvidersModelsOnceAndTheirDefaults() {
        val combined = CombinedForecastProvider(listOf(
            FakeProvider("om", listOf("a", "z"), null, "a", "b"),
            FakeProvider("wg", listOf("3"), null, "3", "a")
        ))
        assertEquals(listOf("a", "b", "3"), combined.models.map { it.id })
        assertEquals("om", combined.models.first().provider)
        assertEquals(listOf("a", "3"), combined.defaultModelIds)
        assertEquals("om+wg", combined.id)
        assertEquals("OM + WG", combined.name)
    }

    @Test
    fun asksEachProviderOnlyForItsModelsAndMergesInRequestedOrder() = runBlocking {
        val om = FakeProvider("om", listOf("a"), null, "a", "b")
        val wg = FakeProvider("wg", listOf("3"), null, "3")
        val forecast = CombinedForecastProvider(listOf(om, wg)).forecast(place, listOf("3", "b", "x", "a"))
        assertEquals(listOf(listOf("b", "a")), om.requests)
        assertEquals(listOf(listOf("3")), wg.requests)
        assertEquals(listOf("3", "b", "a"), forecast.forecasts.map { it.model })
        assertEquals("3", forecast.currentModel)
        assertEquals("om", forecast.spotName)
    }

    @Test
    fun aFailingProviderIsSkippedWhenAnotherAnswers() = runBlocking {
        val combined = CombinedForecastProvider(listOf(
            FakeProvider("om", listOf("a"), IOException("down"), "a"),
            FakeProvider("wg", listOf("3"), null, "3")
        ))
        assertEquals("wg", combined.forecast(place, listOf("a", "3")).spotName)
    }

    @Test(expected = IOException::class)
    fun failsWhenEveryProviderFails() {
        runBlocking {
            CombinedForecastProvider(listOf(
                FakeProvider("om", listOf("a"), IOException("down"), "a"),
                FakeProvider("wg", listOf("3"), IOException("down"), "3")
            )).forecast(place, listOf("a", "3"))
        }
    }

    @Test(expected = ForecastUnavailableException::class)
    fun failsWhenNoProviderOffersTheModels() {
        runBlocking {
            CombinedForecastProvider(listOf(FakeProvider("om", listOf("a"), null, "a"))).forecast(place, listOf("x"))
        }
    }

    @Test
    fun searchFallsBackToTheNextProvider() = runBlocking {
        val combined = CombinedForecastProvider(listOf(
            FakeProvider("om", listOf("a"), IOException("down"), "a"),
            FakeProvider("wg", listOf("3"), null, "3")
        ))
        assertEquals("wg:Bari", combined.searchPlaces("Bari", "en").single().name)
    }

    @Test
    fun singleForecastIsReturnedAsIs() {
        val only = SpotForecast(spotName = "one", forecasts = listOf(ForecastModel("a")))
        assertEquals(only, CombinedForecastProvider.merged(listOf(only), listOf("a")))
        assertNull(CombinedForecastProvider.merged(listOf(SpotForecast(), SpotForecast()), emptyList()).currentModel)
    }
}
