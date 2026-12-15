import Foundation

/// The place a change of forecast models reloads.
///
/// A coordinate forecast (a map pick, a saved coordinate or the current location) has no
/// displayed spot, so the reload must use the coordinate. Falling back to the last selected
/// spot loaded that spot instead, which is Bariloche on a fresh install.
enum ForecastModelReloadTarget: Equatable {
    case spot(String)
    case coordinate(SelectedForecastCoordinate)

    static func target(
        displayedSpotID: String?,
        selectedSpotID: String,
        selectedCoordinate: SelectedForecastCoordinate?
    ) -> ForecastModelReloadTarget {
        if let displayedSpotID { return .spot(displayedSpotID) }
        if let selectedCoordinate { return .coordinate(selectedCoordinate) }
        return .spot(selectedSpotID)
    }

    var coordinate: SelectedForecastCoordinate? {
        if case .coordinate(let coordinate) = self { return coordinate }
        return nil
    }
}
