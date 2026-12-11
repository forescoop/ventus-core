import CoreLocation
import XCTest
@testable import Ventus

final class ForecastLocationSubtitleTests: XCTestCase {
    private let point = CLLocationCoordinate2D(latitude: -41.12812, longitude: -71.34801)

    private func subtitle(spotID: String?, saved: [SavedMapLocation] = [], country: String? = nil, isCoordinate: Bool) -> String {
        ForecastLocationSubtitle.text(spotID: spotID, savedLocations: saved, countryName: country, coordinate: point, isCoordinateForecast: isCoordinate)
    }

    func testBuiltInCityShowsItsRegionEvenWhenSavedOnTheMap() {
        XCTAssertEqual(subtitle(spotID: "bariloche", isCoordinate: true), VentusCities.city(spotID: "bariloche")?.localizedRegion)
        XCTAssertEqual(subtitle(spotID: "tokyo", isCoordinate: false), VentusCities.city(spotID: "tokyo")?.localizedRegion)
    }

    func testEveryCityHasACountryNameNotAContinent() {
        for city in VentusCities.all {
            XCTAssertEqual(city.countryCode.count, 2, city.spotID)
            XCTAssertNotNil(Locale(identifier: "en").localizedString(forRegionCode: city.countryCode), city.spotID)
            XCTAssertFalse(["Asia", "Africa", "Oceania", "Europe"].contains(city.region), city.spotID)
        }
        XCTAssertEqual(Locale(identifier: "es").localizedString(forRegionCode: "JP"), "Japón")
    }

    func testSavedPlaceShowsItsDescription() {
        let saved = SavedMapLocation(name: "Playa Bonita", coordinate: point, spotID: "-41.1,-71.4", placeDescription: "Río Negro, Argentina")
        XCTAssertEqual(subtitle(spotID: "-41.1,-71.4", saved: [saved], isCoordinate: true), "Río Negro, Argentina")
    }

    func testSavedDescriptionWinsOverTheCityRegion() {
        let saved = SavedMapLocation(name: "Bariloche", coordinate: point, spotID: "bariloche", placeDescription: "Patagonia")
        XCTAssertEqual(subtitle(spotID: "bariloche", saved: [saved], isCoordinate: true), "Patagonia")
    }

    func testMapPointWithoutNameShowsCoordinates() {
        let text = subtitle(spotID: nil, isCoordinate: true)
        XCTAssertTrue(text.contains("41") && text.contains("71"), text)
        XCTAssertNotEqual(text, "")
    }

    func testCountryIsUsedWhenThereIsNoPlace() {
        XCTAssertEqual(subtitle(spotID: "unknown", country: "Chile", isCoordinate: false), "Chile")
    }

    func testNamedSpotWithoutAnyPlaceInfoHasNoSubtitle() {
        XCTAssertEqual(subtitle(spotID: "unknown", isCoordinate: false), "")
    }
}
