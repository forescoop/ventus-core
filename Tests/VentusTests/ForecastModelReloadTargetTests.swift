import XCTest
@testable import Ventus

final class ForecastModelReloadTargetTests: XCTestCase {
    private let norway = SelectedForecastCoordinate(latitude: 61.458, longitude: 8.9714, locationName: "2683 Tessand")

    func testACoordinateForecastReloadsTheCoordinateNotTheLastSpot() {
        let target = ForecastModelReloadTarget.target(displayedSpotID: nil, selectedSpotID: "bariloche", selectedCoordinate: norway)
        XCTAssertEqual(target, .coordinate(norway))
    }

    func testASpotForecastReloadsTheDisplayedSpot() {
        let target = ForecastModelReloadTarget.target(displayedSpotID: "oslo", selectedSpotID: "bariloche", selectedCoordinate: nil)
        XCTAssertEqual(target, .spot("oslo"))
    }

    func testTheDisplayedSpotWinsOverAStaleCoordinate() {
        let target = ForecastModelReloadTarget.target(displayedSpotID: "oslo", selectedSpotID: "oslo", selectedCoordinate: norway)
        XCTAssertEqual(target, .spot("oslo"))
    }

    func testWithNothingLoadedItFallsBackToTheSelectedSpot() {
        let target = ForecastModelReloadTarget.target(displayedSpotID: nil, selectedSpotID: "bariloche", selectedCoordinate: nil)
        XCTAssertEqual(target, .spot("bariloche"))
    }
}
