import XCTest
@testable import Ventus

final class WidgetPlaceNameTests: XCTestCase {
    private func snapshot(subtitle: String?) -> SharedForecastSnapshot {
        SharedForecastSnapshot(
            date: Date(timeIntervalSince1970: 1_797_465_600),
            locationName: "San Carlos de Bariloche",
            locationSubtitle: subtitle,
            temperature: "12°", temperatureCelsius: 12,
            rawTemperature: "12°", rawTemperatureCelsius: 12,
            realTemperature: "12°", realTemperatureCelsius: 12,
            wind: "10", gust: "15", windDirection: "W", windDirectionDegrees: 270,
            rain: "0", humidity: "60", cloudCover: "75", pressure: "1012",
            symbolName: "cloud.fill", condition: "Cloudy",
            high: "14°", highCelsius: 14, low: "4°", lowCelsius: 4,
            insight: "", hourly: [], daily: []
        )
    }

    func testTheWidgetGetsTheRegionLine() throws {
        let decoded = try JSONDecoder().decode(SharedForecastSnapshot.self, from: JSONEncoder().encode(snapshot(subtitle: "Río Negro, Argentina")))
        XCTAssertEqual(decoded.locationSubtitle, "Río Negro, Argentina")
        let entry = ForecastWidgetEntryBuilder.entry(from: decoded)
        XCTAssertEqual(entry.locationName, "San Carlos de Bariloche")
        XCTAssertEqual(entry.locationSubtitle, "Río Negro, Argentina")
    }

    func testASavedSnapshotWithoutTheRegionStillLoads() throws {
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(snapshot(subtitle: "x"))) as? [String: Any])
        object["locationSubtitle"] = nil
        let decoded = try JSONDecoder().decode(SharedForecastSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertNil(decoded.locationSubtitle)
        XCTAssertEqual(decoded.locationName, "San Carlos de Bariloche")
        XCTAssertNil(ForecastWidgetEntryBuilder.entry(from: decoded).locationSubtitle)
    }

    func testAnEmptyRegionIsLeftOut() {
        XCTAssertNil(ForecastLocationSubtitle.nonEmpty("  "))
        XCTAssertEqual(ForecastLocationSubtitle.nonEmpty("Río Negro, Argentina"), "Río Negro, Argentina")
    }
}
