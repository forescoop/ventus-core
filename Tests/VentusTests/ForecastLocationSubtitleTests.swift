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

    func testSavedSearchPlaceShowsItsRegionOnACoordinateForecast() {
        let saved = SavedMapLocation(name: "Tarifa", coordinate: point, placeDescription: "Cádiz, Spain")
        let near = CLLocationCoordinate2D(latitude: point.latitude + 0.02, longitude: point.longitude - 0.02)
        let text = ForecastLocationSubtitle.text(spotID: nil, savedLocations: [saved], countryName: nil, coordinate: near, isCoordinateForecast: true, locationName: "Tarifa")
        XCTAssertEqual(text, "Cádiz, Spain")
    }

    func testOtherSavedPlaceIsNotUsedForACoordinateForecast() {
        let saved = SavedMapLocation(name: "Tarifa", coordinate: point, placeDescription: "Cádiz, Spain")
        let text = ForecastLocationSubtitle.text(spotID: nil, savedLocations: [saved], countryName: nil, coordinate: point, isCoordinateForecast: true, locationName: "Chamonix")
        XCTAssertNotEqual(text, "Cádiz, Spain")
    }

    func testRegionDropsTheCityFromTheMapKitContext() {
        XCTAssertEqual(ForecastLocationSubtitle.region(cityWithContext: "Tarifa, Cádiz, Spain", countryName: "Spain"), "Cádiz, Spain")
        XCTAssertEqual(ForecastLocationSubtitle.region(cityWithContext: "Hood River, OR, United States", countryName: "United States"), "OR, United States")
    }

    func testRegionFallsBackToTheCountry() {
        XCTAssertEqual(ForecastLocationSubtitle.region(cityWithContext: "", countryName: "France"), "France")
        XCTAssertEqual(ForecastLocationSubtitle.region(cityWithContext: nil, countryName: "Italy"), "Italy")
        XCTAssertNil(ForecastLocationSubtitle.region(cityWithContext: nil, countryName: " "))
    }

    func testPlacesSavedWithCoordinatesOrAnAddressNeedARegion() {
        XCTAssertTrue(ForecastLocationSubtitle.needsRegion(SavedMapLocation(name: "Tarifa", coordinate: point)))
        XCTAssertTrue(ForecastLocationSubtitle.needsRegion(SavedMapLocation(name: "Tarifa", coordinate: point, placeDescription: "36.0143, -5.6045")))
        XCTAssertTrue(ForecastLocationSubtitle.needsRegion(SavedMapLocation(name: "Tarifa", coordinate: point, placeDescription: "Calle Batalla del Salado 2, 11380 Tarifa")))
        XCTAssertFalse(ForecastLocationSubtitle.needsRegion(SavedMapLocation(name: "Tarifa", coordinate: point, placeDescription: "Cádiz, Spain")))
        XCTAssertFalse(ForecastLocationSubtitle.needsRegion(SavedMapLocation(name: "Spot", coordinate: point, spotID: "42")))
    }

    func testRegionKeepsTheSavedPlace() {
        let saved = SavedMapLocation(name: "Tarifa", coordinate: point, placeDescription: "36.0143, -5.6045")
        let updated = ForecastLocationSubtitle.withRegion("Cádiz, Spain", for: saved)
        XCTAssertEqual(updated.id, saved.id)
        XCTAssertEqual(updated.name, "Tarifa")
        XCTAssertEqual(updated.placeDescription, "Cádiz, Spain")
    }

    func testResolvedRegionReplacesCoordinates() {
        let text = ForecastLocationSubtitle.text(spotID: nil, savedLocations: [], countryName: nil, coordinate: point, isCoordinateForecast: true, locationName: "Tarifa", resolvedRegion: "Cádiz, Spain")
        XCTAssertEqual(text, "Cádiz, Spain")
    }
}
