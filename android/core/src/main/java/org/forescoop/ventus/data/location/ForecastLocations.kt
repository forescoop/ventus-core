package org.forescoop.ventus.data.location

data class VentusCity(
    val spotId: String,
    val name: String,
    val region: String,
    val latitude: Double,
    val longitude: Double,
    val countryCode: String
) {
    val localizedRegion: String
        get() = java.util.Locale("", countryCode).getDisplayCountry(java.util.Locale.getDefault()).ifBlank { region }
}

object ForecastLocations {
    val cities = listOf(
        VentusCity("bariloche", "Bariloche", "Argentina", -41.1281, -71.3480, "AR"),
        VentusCity("buenos-aires", "Buenos Aires", "Argentina", -34.6132, -58.3772, "AR"),
        VentusCity("new-york", "New York", "United States", 40.7128, -74.0060, "US"),
        VentusCity("san-francisco", "San Francisco", "United States", 37.7749, -122.4194, "US"),
        VentusCity("miami-beach", "Miami Beach", "United States", 25.7907, -80.1301, "US"),
        VentusCity("berlin", "Berlin", "Germany", 52.5244, 13.4105, "DE"),
        VentusCity("hamburg", "Hamburg", "Germany", 53.5507, 9.9930, "DE"),
        VentusCity("madrid", "Madrid", "Spain", 40.4168, -3.7038, "ES"),
        VentusCity("barcelona", "Barcelona", "Spain", 41.3888, 2.1590, "ES"),
        VentusCity("tarifa", "Tarifa", "Spain", 36.0139, -5.6070, "ES"),
        VentusCity("rio-de-janeiro", "Rio de Janeiro", "Brazil", -22.9064, -43.1822, "BR"),
        VentusCity("sao-paulo", "São Paulo", "Brazil", -23.5505, -46.6333, "BR"),
        VentusCity("paris", "Paris", "France", 48.8566, 2.3522, "FR"),
        VentusCity("marseille", "Marseille", "France", 43.2970, 5.3811, "FR"),
        VentusCity("lisbon", "Lisbon", "Portugal", 38.7223, -9.1393, "PT"),
        VentusCity("porto", "Porto", "Portugal", 41.1579, -8.6291, "PT"),
        VentusCity("tokyo", "Tokyo", "Japan", 35.6895, 139.6917, "JP"),
        VentusCity("hong-kong", "Hong Kong", "Hong Kong", 22.2783, 114.1747, "HK"),
        VentusCity("singapore", "Singapore", "Singapore", 1.2897, 103.8501, "SG"),
        VentusCity("cape-town", "Cape Town", "South Africa", -33.9258, 18.4232, "ZA"),
        VentusCity("hurghada", "Hurghada", "Egypt", 27.2574, 33.8129, "EG"),
        VentusCity("sydney", "Sydney", "Australia", -33.8679, 151.2073, "AU"),
        VentusCity("auckland", "Auckland", "New Zealand", -36.8485, 174.7635, "NZ"),
    )

    fun city(spotId: String): VentusCity? = cities.firstOrNull { it.spotId == spotId }

    fun coordinateId(latitude: Double, longitude: Double): String =
        String.format(java.util.Locale.US, "%.4f, %.4f", latitude, longitude)

    fun isMapPoint(identifier: String?): Boolean =
        identifier.isNullOrBlank() || identifier == "0" || coordinate(identifier) != null

    fun coordinate(identifier: String): Pair<Double, Double>? {
        val parts = identifier.split(",").map { it.trim().toDoubleOrNull() }
        if (parts.size != 2) return null
        val latitude = parts[0] ?: return null
        val longitude = parts[1] ?: return null
        if (latitude !in -90.0..90.0 || longitude !in -180.0..180.0) return null
        return latitude to longitude
    }
}
