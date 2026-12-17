import XCTest
@testable import Ventus

final class ForecastRetrievedAtTests: XCTestCase {
    private func spot(retrievedAt: Int?) throws -> SpotForecast {
        var info: [String: Any] = ["initstamp": 1_765_180_800, "model_name": "Stormglass", "WINDSPD": ["0": 5.0]]
        if let retrievedAt { info["retrieved_at"] = retrievedAt }
        let map: [String: Any] = [
            "id_spot": "0", "spotname": "Mar del Plata", "country": "", "lat": -38.0, "lon": -57.55, "tz": "UTC",
            "models": [9101], "forecast": ["9101": info],
        ]
        return try XCTUnwrap(SpotForecast(map: map))
    }

    func testAProviderCanSayWhenItsDataWasFetched() throws {
        let forecast = try spot(retrievedAt: 1_765_177_200).forecast
        XCTAssertEqual(forecast?.retrievedAt, Date(timeIntervalSince1970: 1_765_177_200))
        XCTAssertNil(forecast?.weathers?["retrieved_at"])
        XCTAssertNil(try spot(retrievedAt: nil).forecast?.retrievedAt)
    }
}
