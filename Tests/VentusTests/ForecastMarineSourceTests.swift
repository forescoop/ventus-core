//

import SwiftData
import XCTest
@testable import Ventus

final class ForecastMarineSourceTests: XCTestCase {
    private func makeStore() throws -> ForecastCacheStore {
        let container = try ModelContainer(
            for: ForecastCacheRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        return ForecastCacheStore(container: container)
    }

    private func spot(marineSource: String?) throws -> SpotForecast {
        var info: [String: Any] = ["initstamp": 1_765_180_800, "model_name": "GFS", "WINDSPD": ["0": 5.0], "HTSGW": ["0": 1.2]]
        if let marineSource { info["marine_source"] = marineSource }
        return try XCTUnwrap(SpotForecast(map: [
            "id_spot": "marine-test", "spotname": "Mar del Plata", "country": "", "lat": -38.0, "lon": -57.55, "tz": "UTC",
            "models": [9001], "forecast": ["9001": info],
        ]))
    }

    func testAProviderCanNameTheSourceOfItsWaves() throws {
        let forecast = try XCTUnwrap(spot(marineSource: "Open-Meteo Marine").forecast)
        XCTAssertEqual(forecast.marineSource, "Open-Meteo Marine")
        XCTAssertNil(forecast.weathers?["marine_source"])
        XCTAssertNil(try XCTUnwrap(spot(marineSource: nil).forecast).marineSource)
    }

    func testTheWaveSourceSurvivesTheCache() throws {
        let store = try makeStore()
        store.save(try spot(marineSource: "Open-Meteo Marine"), coordinateLocationName: nil)
        XCTAssertEqual(store.load()?.forecast.forecast?.marineSource, "Open-Meteo Marine")
    }
}
