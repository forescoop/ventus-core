//

import XCTest
@testable import Ventus

final class SwellForecastTests: XCTestCase {
    private func model(_ id: String, _ weathers: [String: [String: Double]]) throws -> SpotForecast {
        var forecast: [String: Any] = ["initstamp": 1_796_018_400, "model_name": "Model \(id)", "WINDSPD": ["0": 5.0]]
        for (key, values) in weathers { forecast[key] = values }
        return try XCTUnwrap(SpotForecast(map: [
            "id_spot": "swell-spot", "spotname": "Swell spot", "country": "Testland",
            "models": [id], "forecast": [id: forecast]
        ]))
    }

    func testSwellAndWaterTemperatureAreRead() throws {
        let forecast = try XCTUnwrap(model("3", [
            "SWELLHGT": ["0": 1.4], "SWELLPER": ["0": 11.0], "SWELLDIR": ["0": 225.0], "WTMP": ["0": 13.5]
        ]).forecast)
        XCTAssertEqual(forecast.swellHeight(hh: "0"), 1.4)
        XCTAssertEqual(forecast.swellPeriod(hh: "0"), 11)
        XCTAssertEqual(forecast.swellDirection(hh: "0"), 225)
        XCTAssertEqual(forecast.waterTemperature(hh: "0"), 13.5)
        XCTAssertNil(forecast.waveHeight(hh: "0"))
    }

    func testTheMixAveragesSwellDirectionOnACircle() throws {
        let mix = try XCTUnwrap(SpotForecast.blended(
            [model("3", ["SWELLDIR": ["0": 350.0]]), model("45", ["SWELLDIR": ["0": 10.0]])],
            isMixable: { _ in true }
        )?.forecast)
        let direction = try XCTUnwrap(mix.swellDirection(hh: "0"))
        XCTAssertTrue(direction < 1 || direction > 359, "\(direction)")
    }
}
