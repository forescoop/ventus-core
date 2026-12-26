package org.forescoop.ventus.data.provider

import androidx.annotation.DrawableRes
import org.forescoop.ventus.data.location.ForecastLocations
import org.forescoop.ventus.data.model.SpotForecast
import java.io.IOException

data class ForecastLocation(
    val latitude: Double,
    val longitude: Double,
    val name: String? = null,
    val region: String? = null,
    val country: String? = null,
    val timeZone: String? = null,
    val spotId: String? = null
) {
    val id: String get() = ForecastLocations.coordinateId(latitude, longitude)

    val subtitle: String get() = listOfNotNull(region, country).filter { it.isNotBlank() }.joinToString(", ")
}

data class ForecastModelInfo(val id: String, val name: String, val provider: String, val summary: String? = null)

data class RemoteProviderLogo(val lightUrl: String, val darkUrl: String? = null, val link: String? = null) {
    fun imageUrl(dark: Boolean): String = if (dark) darkUrl ?: lightUrl else lightUrl
}

data class ProviderLogo(
    @DrawableRes val light: Int,
    @DrawableRes val dark: Int,
    val link: String,
    val contentDescription: String,
    val remote: (suspend () -> RemoteProviderLogo?)? = null,
    val title: String? = null
) {
    constructor(link: String, contentDescription: String, remote: suspend () -> RemoteProviderLogo?) :
        this(0, 0, link, contentDescription, remote)

    val isRemote: Boolean get() = remote != null

    suspend fun loadRemote(): RemoteProviderLogo? = remote?.invoke()

    fun destination(remoteLogo: RemoteProviderLogo?): String = remoteLogo?.link ?: link
}

class ForecastUnavailableException(message: String) : IOException(message)

class ForecastProviderLimitException(
    val providerId: String,
    val providerName: String,
    val dailyLimit: Int,
    val resetsAtMillis: Long
) : IOException("$providerName has no calls left today") {
    companion object {
        fun nextUtcMidnight(nowMillis: Long = System.currentTimeMillis()): Long =
            java.time.Instant.ofEpochMilli(nowMillis).atZone(java.time.ZoneOffset.UTC).toLocalDate().plusDays(1)
                .atStartOfDay(java.time.ZoneOffset.UTC).toInstant().toEpochMilli()
    }
}

enum class ForecastProviderProblem { APP_NOT_VERIFIED, NO_CONNECTION }

class ForecastProviderProblemException(
    val providerId: String,
    val providerName: String,
    val problem: ForecastProviderProblem,
    cause: Throwable? = null
) : IOException("$providerName: $problem", cause) {
    companion object {
        fun of(provider: ForecastProvider, error: Throwable): ForecastProviderProblemException? {
            generateSequence(error) { it.cause }.take(10).forEach { e ->
                when (e) {
                    is ForecastProviderProblemException -> return e
                    is java.net.UnknownHostException, is java.net.ConnectException,
                    is java.net.SocketTimeoutException, is java.net.NoRouteToHostException ->
                        return ForecastProviderProblemException(provider.id, provider.name, ForecastProviderProblem.NO_CONNECTION, error)
                }
            }
            return null
        }
    }
}

data class ForecastProviderUsage(val calls: Int, val limit: Int)

interface ForecastProvider {
    val id: String
    val name: String
    val models: List<ForecastModelInfo>
    val defaultModelIds: List<String>

    suspend fun forecast(location: ForecastLocation, modelIds: List<String> = models.map { it.id }): SpotForecast

    suspend fun searchPlaces(query: String, languageCode: String): List<ForecastLocation>

    val requiresApiKey: Boolean get() = false

    val acceptsApiKey: Boolean get() = false

    val isMixable: Boolean get() = true

    val apiKeyUrl: String? get() = null

    val logo: ProviderLogo? get() = null

    val usage: ForecastProviderUsage? get() = null

    val shortName: String get() = name.split(Regex("[^\\p{L}]+")).filter { it.isNotEmpty() }.joinToString("") { it.first().uppercase() }

    fun model(id: String): ForecastModelInfo? = models.firstOrNull { it.id == id }

    fun recognizes(modelId: String): Boolean = model(modelId) != null

    fun sourceShortNames(modelIds: Collection<String>): List<String> = listOf(shortName)
}
