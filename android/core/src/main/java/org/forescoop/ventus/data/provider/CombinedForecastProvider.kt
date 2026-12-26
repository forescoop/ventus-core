package org.forescoop.ventus.data.provider

import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import org.forescoop.ventus.data.model.MIX_MODEL_ID
import org.forescoop.ventus.data.model.SpotForecast

class CombinedForecastProvider(val providers: List<ForecastProvider>) : ForecastProvider {
    override val id: String get() = providers.joinToString("+") { it.id }
    override val name: String get() = providers.joinToString(" + ") { it.name }

    override val models: List<ForecastModelInfo>
        get() {
            val seen = mutableSetOf<String>()
            return providers.flatMap { it.models }.filter { seen.add(it.id) }
        }

    override val defaultModelIds: List<String>
        get() {
            val available = models.map { it.id }.toSet()
            return providers.flatMap { it.defaultModelIds }.filter { it in available }.distinct()
        }

    fun owner(modelId: String): ForecastProvider? =
        providers.firstOrNull { it.model(modelId) != null } ?: providers.firstOrNull { it.recognizes(modelId) }

    override fun recognizes(modelId: String): Boolean = owner(modelId) != null

    override fun sourceShortNames(modelIds: Collection<String>): List<String> {
        val owners = modelIds.ifEmpty { defaultModelIds }.mapNotNull(::owner).toSet()
        return providers.filter { it in owners }.map { it.shortName }.ifEmpty { providers.take(1).map { it.shortName } }
    }

    override suspend fun forecast(location: ForecastLocation, modelIds: List<String>): SpotForecast {
        val requests = modelIds.distinct().groupBy { owner(it) }.filterKeys { it != null }
        val results = coroutineScope {
            providers.filter { it in requests }.map { provider ->
                async {
                    runCatching { provider.forecast(location, requests.getValue(provider)) }.also { result ->
                        val error = result.exceptionOrNull()
                        if (error !is kotlinx.coroutines.CancellationException) {
                            ForecastProviderRegistry.recordProblem(provider.id, error?.let { ForecastProviderProblemException.of(provider, it) })
                        }
                    }
                }
            }.awaitAll()
        }
        val forecasts = results.mapNotNull { it.getOrNull() }
        if (forecasts.isEmpty()) {
            throw results.firstNotNullOfOrNull { it.exceptionOrNull() }
                ?: ForecastUnavailableException("No provider offers the requested models")
        }
        return merged(forecasts, modelIds).also { forecast ->
            forecast.providerLimits = results.mapNotNull { it.exceptionOrNull() as? ForecastProviderLimitException }
        }
    }

    override suspend fun searchPlaces(query: String, languageCode: String): List<ForecastLocation> {
        var lastError: Throwable? = null
        for (provider in providers) {
            try {
                return provider.searchPlaces(query, languageCode)
            } catch (error: Exception) {
                lastError = error
            }
        }
        lastError?.let { throw it }
        return emptyList()
    }

    companion object {
        fun merged(forecasts: List<SpotForecast>, modelIds: List<String>): SpotForecast {
            val base = forecasts.first()
            if (forecasts.size == 1) return base
            val order = modelIds.withIndex().associate { (index, id) -> id to index }
            val seen = mutableSetOf<String?>()
            val models = forecasts.flatMap { it.forecasts }
                .filter { it.model != MIX_MODEL_ID && seen.add(it.model) }
                .withIndex()
                .sortedWith(compareBy({ order[it.value.model] ?: Int.MAX_VALUE }, { it.index }))
                .map { it.value }
            return SpotForecast(
                idSpot = base.idSpot, spotName = base.spotName, country = base.country, nickname = base.nickname,
                idCountry = base.idCountry, latitude = base.latitude, longitude = base.longitude, altitude = base.altitude,
                gmtHourOffset = base.gmtHourOffset, sunrise = base.sunrise, sunset = base.sunset, models = base.models,
                tides = base.tides, tz = base.tz, currentModel = models.firstOrNull()?.model, forecasts = models
            )
        }
    }
}
