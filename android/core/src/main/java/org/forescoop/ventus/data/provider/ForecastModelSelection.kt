package org.forescoop.ventus.data.provider

object ForecastModelSelection {
    fun selection(raw: String?, provider: ForecastProvider = ForecastProviderRegistry.current): Set<String> =
        raw.orEmpty().split(",").map { it.trim() }.filter { it.isNotEmpty() && provider.recognizes(it) }.toSet()
            .ifEmpty { provider.defaultModelIds.toSet() }

    fun defaults(available: Collection<String>, provider: ForecastProvider = ForecastProviderRegistry.current): Set<String> =
        provider.defaultModelIds.toSet().intersect(available.toSet()).ifEmpty { available.toSet() }

    fun afterChoosing(chosen: Set<String>, previous: Set<String>, shown: Collection<String>): Set<String> =
        chosen + (previous - shown.toSet())

    fun stored(ids: Set<String>, provider: ForecastProvider = ForecastProviderRegistry.current): String {
        val known = ids.filter { provider.recognizes(it) }.toSet()
        return if (known.isEmpty() || known == provider.defaultModelIds.toSet()) "" else known.sorted().joinToString(",")
    }
}
