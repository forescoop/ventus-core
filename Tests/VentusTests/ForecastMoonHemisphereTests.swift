//

import XCTest
@testable import Ventus

final class ForecastMoonHemisphereTests: XCTestCase {
    private func forecast(latitude: Double) throws -> SpotForecast {
        try XCTUnwrap(SpotForecast(map: [
            "id_spot": "moon-\(latitude)",
            "spotname": "Moon spot",
            "country": "Testland",
            "lat": latitude,
            "lon": -71.3,
            "tz": "UTC",
            "models": ["3"],
            "forecast": ["3": ["initstamp": 1_797_000_000, "model_name": "Test", "TMP": ["0": 10.0]]]
        ]))
    }

    func testTheMoonIsMirroredSouthOfTheEquator() throws {
        let date = Date(timeIntervalSince1970: 1_797_000_000)
        let south = try XCTUnwrap(ForecastMoonCalendar.info(for: forecast(latitude: -41.1), on: date))
        let north = try XCTUnwrap(ForecastMoonCalendar.info(for: forecast(latitude: 41.1), on: date))
        XCTAssertTrue(south.isSouthernHemisphere)
        XCTAssertFalse(north.isSouthernHemisphere)
        XCTAssertEqual(south.symbolName, north.symbolName)
    }
}
