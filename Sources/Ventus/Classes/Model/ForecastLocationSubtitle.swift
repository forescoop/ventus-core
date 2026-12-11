import CoreLocation
import Foundation

public enum ForecastLocationSubtitle {
    public static func text(
        spotID: String?,
        savedLocations: [SavedMapLocation],
        countryName: String?,
        coordinate: CLLocationCoordinate2D?,
        isCoordinateForecast: Bool
    ) -> String {
        if let spotID {
            let saved = savedLocations.first { $0.spotID == spotID }
                ?? (spotID == SavedMapLocationStore.primarySpotID ? SavedMapLocationStore.primaryLocation : nil)
            if let description = nonEmpty(saved?.placeDescription) { return description }
            if let city = VentusCities.city(spotID: spotID) { return city.localizedRegion }
        }
        if let country = nonEmpty(countryName) { return country }
        guard isCoordinateForecast, let coordinate else { return "" }
        return "\(coordinate.latitude.formatted(.number.precision(.fractionLength(4)))), \(coordinate.longitude.formatted(.number.precision(.fractionLength(4))))"
    }

    private static func nonEmpty(_ text: String?) -> String? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }
}
