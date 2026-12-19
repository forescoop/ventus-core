package org.forescoop.ventus.data.provider

import org.forescoop.ventus.data.model.SpotForecast

object ForecastProviderRegistry {
    private val registered = mutableListOf<ForecastProvider>()

    val providers: List<ForecastProvider>
        get() = synchronized(registered) { registered.toList() }

    fun register(provider: ForecastProvider) {
        synchronized(registered) {
            registered.removeAll { it.id == provider.id }
            registered.add(provider)
        }
    }

    fun removeAll() {
        synchronized(registered) { registered.clear() }
    }

    fun isMixable(modelId: String): Boolean =
        providers.filter { !it.isMixable }.none { it.recognizes(modelId) }

    fun reachedLimit(modelId: String, nowMillis: Long = System.currentTimeMillis()): ForecastProviderLimitException? =
        providers.firstNotNullOfOrNull { provider ->
            provider.usage?.takeIf { it.limit > 0 && it.calls >= it.limit && provider.recognizes(modelId) }?.let {
                ForecastProviderLimitException(provider.id, provider.name, it.limit, ForecastProviderLimitException.nextUtcMidnight(nowMillis))
            }
        }

    fun logoProviders(modelIds: Collection<String>): List<ForecastProvider> =
        providers.filter { provider -> provider.logo != null && modelIds.any { provider.recognizes(it) } }

    val current: ForecastProvider
        get() = providers.let {
            when (it.size) {
                0 -> UnavailableForecastProvider
                1 -> it.first()
                else -> CombinedForecastProvider(it)
            }
        }
}

object UnavailableForecastProvider : ForecastProvider {
    override val id = "unavailable"
    override val name = "No provider"
    override val models = emptyList<ForecastModelInfo>()
    override val defaultModelIds = emptyList<String>()

    override suspend fun forecast(location: ForecastLocation, modelIds: List<String>): SpotForecast =
        throw ForecastUnavailableException("No forecast provider is registered")

    override suspend fun searchPlaces(query: String, languageCode: String): List<ForecastLocation> =
        throw ForecastUnavailableException("No forecast provider is registered")
}
