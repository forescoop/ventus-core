package org.forescoop.ventus.data.provider

import org.forescoop.ventus.data.remote.RemoteSettings

object ForecastModelSelection {
    fun startingModelIds(provider: ForecastProvider): List<String> =
        RemoteSettings.current.mixModelIds.filter { provider.model(it) != null }.ifEmpty { provider.defaultModelIds }

    fun selection(raw: String?, provider: ForecastProvider = ForecastProviderRegistry.current): Set<String> =
        raw.orEmpty().split(",").map { it.trim() }.filter { it.isNotEmpty() && provider.recognizes(it) }.toSet()
            .ifEmpty { startingModelIds(provider).toSet() }

    fun defaults(available: Collection<String>, provider: ForecastProvider = ForecastProviderRegistry.current): Set<String> =
        startingModelIds(provider).toSet().intersect(available.toSet()).ifEmpty { available.toSet() }

    fun afterChoosing(chosen: Set<String>, previous: Set<String>, shown: Collection<String>): Set<String> =
        chosen + (previous - shown.toSet())

    fun stored(ids: Set<String>, provider: ForecastProvider = ForecastProviderRegistry.current): String {
        val known = ids.filter { provider.recognizes(it) }.toSet()
        return if (known.isEmpty() || known == startingModelIds(provider).toSet()) "" else known.sorted().joinToString(",")
    }
}
