import XCTest
@testable import Ventus

final class SharedForecastSnapshotHourTests: XCTestCase {
    func testOldSnapshotKeepsItsLabel() throws {
        let json = #"{"label":"6p","symbolName":"cloud.fill","temperature":"-7°"}"#
        let hour = try JSONDecoder().decode(SharedForecastSnapshot.Hour.self, from: Data(json.utf8))
        XCTAssertEqual(hour.displayLabel, "6p")
    }

    func testDatedHourIsFormattedWhenShown() throws {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let hour = SharedForecastSnapshot.Hour(label: "stale", symbolName: "cloud.fill", temperature: "1°", date: date, timeStyle: .compactHour)
        let decoded = try JSONDecoder().decode(SharedForecastSnapshot.Hour.self, from: JSONEncoder().encode(hour))
        XCTAssertEqual(decoded.displayLabel, date.forecastTime(.compactHour))
        XCTAssertNotEqual(decoded.displayLabel, "stale")
    }

    func testNowKeepsItsLabel() {
        let hour = SharedForecastSnapshot.Hour(label: "now", symbolName: "cloud.fill", temperature: "1°")
        XCTAssertEqual(hour.displayLabel, "now")
    }

    func testDatedHourUsesThePlaceTimeZone() throws {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let ushuaia = try XCTUnwrap(TimeZone(identifier: "America/Argentina/Ushuaia"))
        let tokyo = try XCTUnwrap(TimeZone(identifier: "Asia/Tokyo"))
        let hour = SharedForecastSnapshot.Hour(label: "stale", symbolName: "cloud.fill", temperature: "1°", date: date, timeStyle: .compactHour, timeZone: ushuaia)
        let decoded = try JSONDecoder().decode(SharedForecastSnapshot.Hour.self, from: JSONEncoder().encode(hour))
        XCTAssertEqual(decoded.displayLabel, date.forecastTime(.compactHour, timeZone: ushuaia))
        XCTAssertNotEqual(decoded.displayLabel, date.forecastTime(.compactHour, timeZone: tokyo))
    }
}
