//

import XCTest
@testable import Ventus

final class ForecastSunTimesTests: XCTestCase {
    private let midnight = 1_781_913_600

    private func forecast(sunrise: String?, sunset: String?, initdate: String? = nil) throws -> SpotForecast {
        var model: [String: Any] = ["initstamp": midnight, "model_name": "Test", "TMP": ["0": 10.0], "WINDSPD": ["0": 5.0]]
        if let initdate { model["initdate"] = initdate }
        var map: [String: Any] = [
            "id_spot": "sun", "spotname": "Sun spot", "country": "Testland",
            "lat": 64.1, "lon": -21.9, "tz": "UTC", "models": ["3"], "forecast": ["3": model]
        ]
        if let sunrise { map["sunrise"] = sunrise }
        if let sunset { map["sunset"] = sunset }
        return try XCTUnwrap(SpotForecast(map: map))
    }

    private func date(hour: Double) -> Date {
        Date(timeIntervalSince1970: TimeInterval(midnight) + hour * 3_600)
    }

    func testSunsetAfterMidnightKeepsTheDayLit() throws {
        let reykjavik = try forecast(sunrise: "02:55", sunset: "00:03")
        XCTAssertTrue(reykjavik.isDaylight(at: date(hour: 12)))
        XCTAssertTrue(reykjavik.isDaylight(at: date(hour: 23)))
        XCTAssertTrue(reykjavik.isDaylight(at: date(hour: 0)))
        XCTAssertFalse(reykjavik.isDaylight(at: date(hour: 1)))
        XCTAssertEqual(reykjavik.daylightPhase(at: date(hour: 12)), .daylight)
    }

    func testPolarNightIsAlwaysDarkWithoutSunTimes() throws {
        let tromso = try forecast(sunrise: "00:00", sunset: "00:00")
        XCTAssertFalse(tromso.isDaylight(at: date(hour: 0)))
        XCTAssertFalse(tromso.isDaylight(at: date(hour: 12)))
        XCTAssertNil(tromso.sunriseDate(on: date(hour: 0)))
        XCTAssertNil(tromso.sunsetText(on: date(hour: 0)))
        XCTAssertNil(tromso.daylightTransition(from: date(hour: 0), until: date(hour: 1)))
    }

    func testMissingSunTimesMeanDaylight() throws {
        XCTAssertTrue(try forecast(sunrise: nil, sunset: nil).isDaylight(at: date(hour: 0)))
        let blank = try forecast(sunrise: "", sunset: "")
        XCTAssertTrue(blank.isDaylight(at: date(hour: 0)))
        XCTAssertNil(blank.sunriseText(on: date(hour: 0)))
    }

    func testOrdinaryDaysAreUnchanged() throws {
        let bariloche = try forecast(sunrise: "06:09", sunset: "21:16")
        XCTAssertFalse(bariloche.isDaylight(at: date(hour: 5)))
        XCTAssertTrue(bariloche.isDaylight(at: date(hour: 12)))
        XCTAssertFalse(bariloche.isDaylight(at: date(hour: 22)))
        XCTAssertNotNil(bariloche.sunriseText(on: date(hour: 12)))
    }

    func testRunDateNeedsARealModelRun() throws {
        XCTAssertNil(try XCTUnwrap(forecast(sunrise: nil, sunset: nil).forecast).runDate)
        XCTAssertNil(try XCTUnwrap(forecast(sunrise: nil, sunset: nil, initdate: "").forecast).runDate)
        XCTAssertEqual(try forecast(sunrise: nil, sunset: nil, initdate: "2026-06-20 00:00:00").forecast?.runDate, date(hour: 0))
    }
}
