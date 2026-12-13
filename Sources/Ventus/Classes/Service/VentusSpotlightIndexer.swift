#if canImport(CoreSpotlight) && !os(tvOS) && !os(watchOS)
import CoreSpotlight

public enum VentusSpotlightIndexer {
    private static let domain = "org.forescoop.forecast"

    public static func index(
        forecast: SpotForecast,
        savedLocations: [SavedMapLocation],
        temperatureUnit: TemperatureUnit = .celsius,
        windSpeedUnit: WindSpeedUnit = .knots
    ) {
        var items = [forecastItem(forecast, temperatureUnit: temperatureUnit, windSpeedUnit: windSpeedUnit)]
        items.append(contentsOf: savedLocations.map(locationItem))

        CSSearchableIndex.default().indexSearchableItems(items) { _ in
        }
    }

    private static func forecastItem(_ forecast: SpotForecast, temperatureUnit: TemperatureUnit, windSpeedUnit: WindSpeedUnit) -> CSSearchableItem {
        let hour = forecast.currentForecastHour
        let weather = forecast.forecast
        let temperature = weather?.temperatureReal(hh: hour) ?? weather?.temperature(hh: hour)
        let wind = weather?.windSpeed(hh: hour)
        let attributes = CSSearchableItemAttributeSet(itemContentType: "public.text")
        let location = forecast.locationDisplayName()
        attributes.title = "Forecast · \(location)"
        attributes.contentDescription = [
            temperature.map { "\(Int(Temperature(celsius: $0).value(in: temperatureUnit).rounded()))\(temperatureUnit.label)" },
            wind.map { "\((Knots($0).value(in: windSpeedUnit) ?? $0).formatted(.number.precision(.fractionLength(0)))) \(windSpeedUnit.label) wind" }
        ]
        .compactMap { $0 }
        .joined(separator: " · ")
        attributes.keywords = ["forecast", "weather", "wind", location]
        attributes.contentCreationDate = .now
        return CSSearchableItem(
            uniqueIdentifier: "\(domain).current.\(forecast.identifier ?? "default")",
            domainIdentifier: domain,
            attributeSet: attributes
        )
    }

    private static func locationItem(_ location: SavedMapLocation) -> CSSearchableItem {
        let attributes = CSSearchableItemAttributeSet(itemContentType: "public.place")
        attributes.title = "Forecast · \(location.displayName)"
        attributes.contentDescription = location.detailText
        attributes.keywords = ["forecast", "weather", "wind", location.name, location.displayName]
        attributes.latitude = location.latitude as NSNumber
        attributes.longitude = location.longitude as NSNumber
        return CSSearchableItem(
            uniqueIdentifier: "\(domain).location.\(location.id.uuidString)",
            domainIdentifier: domain,
            attributeSet: attributes
        )
    }
}
#else
public enum VentusSpotlightIndexer {
    public static func index(
        forecast: SpotForecast,
        savedLocations: [SavedMapLocation],
        temperatureUnit: TemperatureUnit = .celsius,
        windSpeedUnit: WindSpeedUnit = .knots
    ) {}
}
#endif
