import CoreLocation
import Foundation

public enum ForecastLocationSubtitle {
    public static func text(
        spotID: String?,
        savedLocations: [SavedMapLocation],
        countryName: String?,
        coordinate: CLLocationCoordinate2D?,
        isCoordinateForecast: Bool,
        locationName: String? = nil,
        resolvedRegion: String? = nil
    ) -> String {
        if let spotID {
            let saved = savedLocations.first { $0.spotID == spotID }
                ?? (spotID == SavedMapLocationStore.primarySpotID ? SavedMapLocationStore.primaryLocation : nil)
            if let description = nonEmpty(saved?.placeDescription) { return description }
            if let city = VentusCities.city(spotID: spotID) { return city.localizedRegion }
        }
        if let description = nonEmpty(savedPlace(named: locationName, near: coordinate, in: savedLocations)?.placeDescription) {
            return description
        }
        if let country = nonEmpty(countryName) { return country }
        if let region = nonEmpty(resolvedRegion) { return region }
        guard isCoordinateForecast, let coordinate else { return "" }
        return "\(coordinate.latitude.formatted(.number.precision(.fractionLength(4)))), \(coordinate.longitude.formatted(.number.precision(.fractionLength(4))))"
    }

    public static func region(cityWithContext: String?, countryName: String?) -> String? {
        let parts = (cityWithContext ?? "")
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        if parts.count > 1 { return parts.dropFirst().joined(separator: ", ") }
        return nonEmpty(countryName)
    }

    private static func savedPlace(named name: String?, near coordinate: CLLocationCoordinate2D?, in savedLocations: [SavedMapLocation]) -> SavedMapLocation? {
        guard let name = nonEmpty(name), let coordinate else { return nil }
        return savedLocations.first {
            $0.name == name
                && abs($0.latitude - coordinate.latitude) < 0.1
                && abs($0.longitude - coordinate.longitude) < 0.1
        }
    }

    public static func needsRegion(_ location: SavedMapLocation) -> Bool {
        guard location.spotID == nil else { return false }
        guard let description = nonEmpty(location.placeDescription) else { return true }
        return description.contains(where: \.isNumber)
    }

    public static func withRegion(_ region: String, for location: SavedMapLocation) -> SavedMapLocation {
        SavedMapLocation(
            id: location.id,
            name: location.name,
            coordinate: location.coordinate,
            spotID: location.spotID,
            placeDescription: region
        )
    }

    private static func nonEmpty(_ text: String?) -> String? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }
}
