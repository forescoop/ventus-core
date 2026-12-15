//
//  PlaceRegionResolver.swift
//  Ventus
//

import CoreLocation
#if !os(watchOS)
@preconcurrency import MapKit
#endif

enum PlaceRegionResolver {
    static func region(for coordinate: CLLocationCoordinate2D) async -> String? {
#if os(watchOS)
        return nil
#else
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        guard let item = try? await reverseGeocodedItem(for: location) else { return nil }
        return placeRegion(of: item)
#endif
    }

    @MainActor
    static func refreshSavedRegions(in store: SavedMapLocationStoring) async -> Bool {
        let locations = store.load()
        var updated = locations
        var changed = false
        for (index, location) in locations.enumerated() where ForecastLocationSubtitle.needsRegion(location) {
            guard let region = await region(for: location.coordinate) else { continue }
            updated[index] = ForecastLocationSubtitle.withRegion(region, for: location)
            changed = true
        }
        guard changed else { return false }
        let latest = store.load().map { current in
            updated.first { $0.id == current.id && ForecastLocationSubtitle.needsRegion(current) } ?? current
        }
        store.save(latest)
        return true
    }
}
