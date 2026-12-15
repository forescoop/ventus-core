import XCTest
import VentusGraph

final class ForecastTimeFormatTests: XCTestCase {
    private let utc = TimeZone(identifier: "UTC")!
    private let afternoon = Date(timeIntervalSince1970: 1_782_914_700)
    private let morning = Date(timeIntervalSince1970: 1_782_896_400)
    private let twentyFourHourLocales = ["de_DE", "en_GB", "es", "fr", "pt_BR"]

    private func text(_ date: Date, _ style: ForecastTimeFormat.Style, _ identifier: String, hourCycle: Locale.HourCycle? = nil, timeZone: TimeZone? = nil) -> String {
        ForecastTimeFormat.string(from: date, style: style, timeZone: timeZone ?? utc, locale: Locale(identifier: identifier), hourCycle: hourCycle)
            .replacingOccurrences(of: "\u{202F}", with: " ")
            .replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    func testTwelveHourLocaleUsesDayPeriods() {
        XCTAssertFalse(ForecastTimeFormat.uses24HourClock(locale: Locale(identifier: "en_US")))
        XCTAssertEqual(text(afternoon, .time, "en_US"), "2:05 PM")
        XCTAssertEqual(text(afternoon, .compactTime, "en_US"), "2:05p")
        XCTAssertEqual(text(afternoon, .compactHour, "en_US"), "2p")
        XCTAssertEqual(text(morning, .compactHour, "en_US"), "9a")
        XCTAssertEqual(text(afternoon, .dayMonthTime, "en_US"), "07/01, 2:05 PM")
    }

    func testTwentyFourHourLocalesNeverShowDayPeriods() {
        for identifier in twentyFourHourLocales {
            XCTAssertTrue(ForecastTimeFormat.uses24HourClock(locale: Locale(identifier: identifier)), identifier)
            XCTAssertEqual(text(afternoon, .time, identifier), "14:05", identifier)
            XCTAssertEqual(text(afternoon, .compactTime, identifier), "14:05", identifier)
            XCTAssertEqual(text(afternoon, .compactHour, identifier), "14h", identifier)
            XCTAssertEqual(text(morning, .compactHour, identifier), "9h", identifier)
            XCTAssertTrue(text(afternoon, .dayMonthTime, identifier).hasSuffix("14:05"), identifier)
        }
    }

    func testDeviceHourCycleOverridesLanguageDefault() {
        XCTAssertEqual(text(afternoon, .time, "en_US", hourCycle: .zeroToTwentyThree), "14:05")
        XCTAssertEqual(text(afternoon, .compactHour, "en_US", hourCycle: .zeroToTwentyThree), "14h")
        for identifier in twentyFourHourLocales {
            XCTAssertTrue(text(afternoon, .time, identifier, hourCycle: .oneToTwelve).hasPrefix("2:05"), identifier)
            XCTAssertFalse(text(afternoon, .compactHour, identifier, hourCycle: .oneToTwelve).contains("14"), identifier)
        }
        XCTAssertEqual(text(afternoon, .time, "de_DE", hourCycle: .oneToTwelve), "2:05 PM")
        XCTAssertEqual(text(afternoon, .compactHour, "de_DE", hourCycle: .oneToTwelve), "2PM")
    }

    func testLanguageOnlyLocaleTakesTheDeviceHourCycle() {
        XCTAssertTrue(ForecastTimeFormat.uses24HourClock(locale: ForecastTimeFormat.locale(Locale(identifier: "en"), hourCycle: .zeroToTwentyThree)))
        XCTAssertFalse(ForecastTimeFormat.uses24HourClock(locale: ForecastTimeFormat.locale(Locale(identifier: "es"), hourCycle: .oneToTwelve)))
    }

    func testKeepsTheForecastTimeZone() {
        let buenosAires = TimeZone(identifier: "America/Argentina/Buenos_Aires")!
        XCTAssertEqual(text(afternoon, .time, "es", timeZone: buenosAires), "11:05")
        XCTAssertEqual(text(afternoon, .time, "en_US", timeZone: buenosAires), "11:05 AM")
        XCTAssertEqual(text(afternoon, .compactHour, "de_DE", timeZone: buenosAires), "11h")
    }

    func testZoneLabelIsAShortGMTOffset() throws {
        XCTAssertEqual(ForecastTimeFormat.zoneLabel(utc, at: afternoon), "GMT")
        XCTAssertEqual(ForecastTimeFormat.zoneLabel(try XCTUnwrap(TimeZone(identifier: "America/Argentina/Ushuaia")), at: afternoon), "GMT-3")
        XCTAssertEqual(ForecastTimeFormat.zoneLabel(try XCTUnwrap(TimeZone(identifier: "Asia/Kolkata")), at: afternoon), "GMT+5:30")
        XCTAssertEqual(ForecastTimeFormat.zoneLabel(try XCTUnwrap(TimeZone(identifier: "Europe/Madrid")), at: afternoon), "GMT+2")
    }
}
