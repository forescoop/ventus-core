package org.forescoop.ventus.data.provider

import org.forescoop.ventus.data.model.SpotForecast
import org.forescoop.ventus.data.remote.RemoteSettings

object ForecastProviderRegistry {
    private val registered = mutableListOf<ForecastProvider>()
    private val problems = java.util.concurrent.ConcurrentHashMap<String, ForecastProviderProblemException>()

    val allProviders: List<ForecastProvider>
        get() = synchronized(registered) { registered.toList() }

    val providers: List<ForecastProvider>
        get() {
            val disabled = RemoteSettings.live.value.disabledProviderIds
            return allProviders.filter { it.id !in disabled }
        }

    fun register(provider: ForecastProvider) {
        synchronized(registered) {
            registered.removeAll { it.id == provider.id }
            registered.add(provider)
        }
    }

    fun removeAll() {
        synchronized(registered) { registered.clear() }
        problems.clear()
    }

    fun isMixable(modelId: String): Boolean =
        allProviders.filter { !it.isMixable }.none { it.recognizes(modelId) }

    fun reachedLimit(modelId: String, nowMillis: Long = System.currentTimeMillis()): ForecastProviderLimitException? =
        allProviders.firstNotNullOfOrNull { provider ->
            provider.usage?.takeIf { it.limit > 0 && it.calls >= it.limit && provider.recognizes(modelId) }?.let {
                ForecastProviderLimitException(provider.id, provider.name, it.limit, ForecastProviderLimitException.nextUtcMidnight(nowMillis))
            }
        }

    fun recordProblem(providerId: String, problem: ForecastProviderProblemException?) {
        if (problem == null) problems.remove(providerId) else problems[providerId] = problem
    }

    fun problem(modelId: String): ForecastProviderProblemException? =
        allProviders.firstNotNullOfOrNull { provider -> problems[provider.id]?.takeIf { provider.recognizes(modelId) } }

    fun logoProviders(modelIds: Collection<String>): List<ForecastProvider> =
        allProviders.filter { provider -> provider.logo != null && modelIds.any { provider.recognizes(it) } }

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
