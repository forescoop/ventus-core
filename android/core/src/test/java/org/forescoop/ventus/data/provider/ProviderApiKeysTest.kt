package org.forescoop.ventus.data.provider

import org.forescoop.ventus.data.model.Forecast
import org.forescoop.ventus.data.model.ForecastModel
import org.forescoop.ventus.data.model.MIX_MODEL_ID
import org.forescoop.ventus.data.model.SpotForecast
import org.forescoop.ventus.data.model.TimeWeather
import org.forescoop.ventus.data.model.TypeOfWeather
import org.forescoop.ventus.data.model.blendForecasts
import org.forescoop.ventus.data.model.modelShares
import org.forescoop.ventus.data.model.restrictedTo
import org.forescoop.ventus.data.model.withMix
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

class ProviderApiKeysTest {
    private class FakeProvider(
        override val id: String,
        ids: List<String>,
        override val requiresApiKey: Boolean = false,
        override val isMixable: Boolean = true,
        override val logo: ProviderLogo? = null
    ) : ForecastProvider {
        override val name = id
        override val models = ids.map { ForecastModelInfo(it, it, id) }
        override val defaultModelIds = ids
        override suspend fun forecast(location: ForecastLocation, modelIds: List<String>): SpotForecast = throw UnsupportedOperationException()
        override suspend fun searchPlaces(query: String, languageCode: String) = emptyList<ForecastLocation>()
    }

    private val previousStore = ProviderApiKeys.store

    @Before
    fun setUp() {
        ProviderApiKeys.store = InMemoryProviderApiKeyStore()
        ForecastProviderRegistry.register(FakeProvider("open", listOf("3", "117")))
        ForecastProviderRegistry.register(FakeProvider("keyed", listOf("accu"), requiresApiKey = true, isMixable = false, logo = ProviderLogo(1, 2, "https://example.com", "Keyed")))
    }

    @After
    fun tearDown() {
        ProviderApiKeys.store = previousStore
        ForecastProviderRegistry.removeAll()
    }

    @Test
    fun providersNeedNoKeyAndMixByDefault() {
        val provider = FakeProvider("plain", listOf("1"))
        assertFalse(provider.requiresApiKey)
        assertTrue(provider.isMixable)
        assertNull(provider.apiKeyUrl)
        assertNull(provider.logo)
    }

    @Test
    fun keysAreTrimmedAndBlankKeysAreRemoved() {
        ProviderApiKeys.setApiKey("keyed", "  abc \n")
        assertEquals("abc", ProviderApiKeys.apiKey("keyed"))
        assertTrue(ProviderApiKeys.hasApiKey("keyed"))
        ProviderApiKeys.setApiKey("keyed", "  ")
        assertNull(ProviderApiKeys.apiKey("keyed"))
        ProviderApiKeys.setApiKey("keyed", "abc")
        ProviderApiKeys.setApiKey("keyed", null)
        assertNull(ProviderApiKeys.store.get("keyed"))
    }

    @Test
    fun keysAreStoredPerProvider() {
        val store = InMemoryProviderApiKeyStore()
        store.set("a", "one")
        store.set("b", "two")
        assertEquals("one", store.get("a"))
        assertEquals("two", store.get("b"))
    }

    @Test
    fun registryKnowsWhichModelsMix() {
        assertTrue(ForecastProviderRegistry.isMixable("3"))
        assertFalse(ForecastProviderRegistry.isMixable("accu"))
        assertEquals(listOf("keyed"), ForecastProviderRegistry.logoProviders(listOf("3", "accu")).map { it.id })
        assertTrue(ForecastProviderRegistry.logoProviders(listOf("3")).isEmpty())
    }

    @Test
    fun mixLeavesOutNonMixableModels() {
        val mix = blendForecasts(listOf(model("3", 10.0), model("117", 20.0), model("accu", 90.0)))!!
        assertEquals(15.0, mix.windSpeed("0")!!, 0.01)
        assertEquals("Forecast models (2)", mix.modelName)
    }

    @Test
    fun nonMixableModelsStayAsTheirOwnModel() {
        val mixed = spot("3", model("3", 10.0), model("117", 20.0), model("accu", 90.0)).withMix()
        assertEquals(listOf(MIX_MODEL_ID, "3", "117", "accu"), mixed.forecasts.map { it.model })
        assertEquals(15.0, mixed.forecast!!.windSpeed("0")!!, 0.01)
        assertEquals(0.0, mixed.modelShares()["accu"]!!, 0.0)
        assertEquals(0.5, mixed.modelShares()["3"]!!, 0.0001)
    }

    @Test
    fun oneMixableModelIsShownWithoutAMix() {
        val spot = spot("3", model("3", 10.0), model("accu", 90.0))
        val mixed = spot.withMix()
        assertEquals(listOf("3", "accu"), mixed.forecasts.map { it.model })
        assertEquals("3", mixed.currentModel)
    }

    @Test
    fun onlyNonMixableModelsAreShownWithoutAMix() {
        val spot = spot("accu", model("accu", 90.0), model("other", 10.0))
        assertEquals(listOf("accu", "other"), spot.withMix { false }.forecasts.map { it.model })
        assertNull(blendForecasts(spot.forecasts) { false })
    }

    @Test
    fun restrictingToANonMixablePairShowsAModel() {
        val mixed = spot("3", model("3", 10.0), model("117", 20.0), model("accu", 90.0)).withMix()
        val restricted = mixed.restrictedTo(setOf("117", "accu"))
        assertEquals(listOf("117", "accu"), restricted.forecasts.map { it.model })
        assertEquals("117", restricted.currentModel)
        assertEquals(20.0, restricted.forecast!!.windSpeed("0")!!, 0.0)
    }

    private fun spot(current: String, vararg models: ForecastModel) =
        SpotForecast(idSpot = "1", currentModel = current, forecasts = models.toList())

    private fun model(id: String, wind: Double) =
        ForecastModel(id, Forecast(initStamp = 1_700_000_000, modelName = id, weathers = mapOf(TypeOfWeather.WINDSPD.name to TimeWeather(mapOf("0" to wind)))))
}
