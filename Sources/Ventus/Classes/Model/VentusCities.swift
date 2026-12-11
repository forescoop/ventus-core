import Foundation

public struct VentusCity: Sendable, Equatable {
    public let spotID: String
    public let name: String
    public let region: String
    public let latitude: Double
    public let longitude: Double
    public let countryCode: String

    public var localizedRegion: String {
        AppLanguageStore.currentLocale.localizedString(forRegionCode: countryCode) ?? region
    }
}

public enum VentusCities {
    public static let all: [VentusCity] = [
        VentusCity(spotID: "bariloche", name: "Bariloche", region: "Argentina", latitude: -41.1281, longitude: -71.3480, countryCode: "AR"),
        VentusCity(spotID: "buenos-aires", name: "Buenos Aires", region: "Argentina", latitude: -34.6132, longitude: -58.3772, countryCode: "AR"),
        VentusCity(spotID: "new-york", name: "New York", region: "United States", latitude: 40.7128, longitude: -74.0060, countryCode: "US"),
        VentusCity(spotID: "san-francisco", name: "San Francisco", region: "United States", latitude: 37.7749, longitude: -122.4194, countryCode: "US"),
        VentusCity(spotID: "miami-beach", name: "Miami Beach", region: "United States", latitude: 25.7907, longitude: -80.1301, countryCode: "US"),
        VentusCity(spotID: "berlin", name: "Berlin", region: "Germany", latitude: 52.5244, longitude: 13.4105, countryCode: "DE"),
        VentusCity(spotID: "hamburg", name: "Hamburg", region: "Germany", latitude: 53.5507, longitude: 9.9930, countryCode: "DE"),
        VentusCity(spotID: "madrid", name: "Madrid", region: "Spain", latitude: 40.4168, longitude: -3.7038, countryCode: "ES"),
        VentusCity(spotID: "barcelona", name: "Barcelona", region: "Spain", latitude: 41.3888, longitude: 2.1590, countryCode: "ES"),
        VentusCity(spotID: "tarifa", name: "Tarifa", region: "Spain", latitude: 36.0139, longitude: -5.6070, countryCode: "ES"),
        VentusCity(spotID: "rio-de-janeiro", name: "Rio de Janeiro", region: "Brazil", latitude: -22.9064, longitude: -43.1822, countryCode: "BR"),
        VentusCity(spotID: "sao-paulo", name: "São Paulo", region: "Brazil", latitude: -23.5505, longitude: -46.6333, countryCode: "BR"),
        VentusCity(spotID: "paris", name: "Paris", region: "France", latitude: 48.8566, longitude: 2.3522, countryCode: "FR"),
        VentusCity(spotID: "marseille", name: "Marseille", region: "France", latitude: 43.2970, longitude: 5.3811, countryCode: "FR"),
        VentusCity(spotID: "lisbon", name: "Lisbon", region: "Portugal", latitude: 38.7223, longitude: -9.1393, countryCode: "PT"),
        VentusCity(spotID: "porto", name: "Porto", region: "Portugal", latitude: 41.1579, longitude: -8.6291, countryCode: "PT"),
        VentusCity(spotID: "tokyo", name: "Tokyo", region: "Japan", latitude: 35.6895, longitude: 139.6917, countryCode: "JP"),
        VentusCity(spotID: "hong-kong", name: "Hong Kong", region: "Hong Kong", latitude: 22.2783, longitude: 114.1747, countryCode: "HK"),
        VentusCity(spotID: "singapore", name: "Singapore", region: "Singapore", latitude: 1.2897, longitude: 103.8501, countryCode: "SG"),
        VentusCity(spotID: "cape-town", name: "Cape Town", region: "South Africa", latitude: -33.9258, longitude: 18.4232, countryCode: "ZA"),
        VentusCity(spotID: "hurghada", name: "Hurghada", region: "Egypt", latitude: 27.2574, longitude: 33.8129, countryCode: "EG"),
        VentusCity(spotID: "sydney", name: "Sydney", region: "Australia", latitude: -33.8679, longitude: 151.2073, countryCode: "AU"),
        VentusCity(spotID: "auckland", name: "Auckland", region: "New Zealand", latitude: -36.8485, longitude: 174.7635, countryCode: "NZ"),
    ]

    public static func city(spotID: String) -> VentusCity? {
        all.first { $0.spotID == spotID }
    }
}
