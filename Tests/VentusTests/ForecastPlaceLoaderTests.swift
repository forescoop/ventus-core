import XCTest
@testable import Ventus

final class ForecastPlaceLoaderTests: XCTestCase {
    private let provider = CombinedForecastProvider(providers: [
        StubProvider(name: "Open Meteo", ids: ["101", "102"], defaults: ["101"]),
        StubProvider(name: "MET Norway", ids: ["metno"], defaults: ["metno"])
    ])

    func testNoChosenModelsUsesTheDefaults() {
        XCTAssertEqual(ForecastPlaceLoader.requestedModelIDs([], provider: provider), ["101", "metno"])
    }

    func testUnknownModelsUseTheDefaults() {
        XCTAssertEqual(ForecastPlaceLoader.requestedModelIDs(["WG-45"], provider: provider), ["101", "metno"])
    }

    func testChosenModelsAreKept() {
        XCTAssertEqual(ForecastPlaceLoader.requestedModelIDs(["102", "WG-45"], provider: provider), ["102"])
    }
}
