import XCTest
@testable import Ventus

private struct PrefixedProvider: ForecastProviding {
    let providerName = "Prefixed"
    let providerShortName = "WG"
    let availableModels = [ForecastModelInfo(id: "WG-3", name: "GFS", provider: "Prefixed")]
    let defaultModelIDs = ["WG-3"]

    func recognizes(modelID: String) -> Bool { modelID.hasPrefix("WG-") }
    func forecast(at location: ForecastLocation, modelIDs: [String]) async throws -> SpotForecast? { nil }
    func modelForecasts(at location: ForecastLocation, modelIDs: [String]) async throws -> [SpotForecast] { [] }
    func searchPlaces(_ query: String) async throws -> [ForecastLocation] { [] }
}

final class ForecastModelSelectionTests: XCTestCase {
    private func combined() -> CombinedForecastProvider {
        CombinedForecastProvider(providers: [StubProvider(name: "Open Meteo", ids: ["101", "102"], defaults: ["101"]), PrefixedProvider()])
    }

    func testPrefixedModelsBelongToTheirProviderEvenWhenNotListedYet() {
        let provider = combined()
        XCTAssertTrue(provider.recognizes(modelID: "WG-45"))
        XCTAssertEqual(provider.owner(of: "WG-45"), 1)
        XCTAssertEqual(provider.owner(of: "101"), 0)
        XCTAssertFalse(provider.recognizes(modelID: "unknown"))
    }

    func testSourceLabelNamesTheProvidersOfTheChosenModels() {
        let provider = combined()
        XCTAssertEqual(provider.sourceShortNames(for: ["101"]), ["OM"])
        XCTAssertEqual(provider.sourceShortNames(for: ["WG-3"]), ["WG"])
        XCTAssertEqual(provider.sourceShortNames(for: ["WG-3", "102"]), ["OM", "WG"])
    }

    @MainActor
    func testChosenModelsStaySelectedWhenAProviderReturnsNothing() async {
        let viewModel = ForecastDashboardViewModel(forecastProvider: combined(), environment: .preview)
        let loaded = await viewModel.loadForecast(
            spotID: SavedMapLocationStore.primarySpotID,
            modelIDs: ["101", "WG-3", "WG-45"],
            isChangingSpot: false,
            persistSelection: true,
            forceRefresh: true
        )
        XCTAssertTrue(loaded)
        XCTAssertEqual(viewModel.displayedModelForecasts.compactMap(\.model), ["101"])
        XCTAssertEqual(viewModel.selectedModelIDs, ["101", "WG-3", "WG-45"])
        XCTAssertEqual(viewModel.selectedModelIDsBySpot[SavedMapLocationStore.primarySpotID], ["101", "WG-3", "WG-45"])
        XCTAssertTrue(Set(viewModel.usableModelIDs).isSuperset(of: ["101", "102", "WG-3", "WG-45"]))
    }

    @MainActor
    func testAFailedProviderIsAskedAgainOnTheNextLoad() async {
        let failing = StubProvider(name: "MET Norway", ids: ["9101"], defaults: ["9101"], fails: true)
        let provider = CombinedForecastProvider(providers: [StubProvider(name: "Open Meteo", ids: ["101"], defaults: ["101"]), failing])
        let viewModel = ForecastDashboardViewModel(forecastProvider: provider, environment: .preview)
        let spotID = SavedMapLocationStore.primarySpotID
        let loaded = await viewModel.loadForecast(spotID: spotID, modelIDs: [], isChangingSpot: false, persistSelection: true, forceRefresh: true)
        XCTAssertTrue(loaded)
        XCTAssertEqual(viewModel.displayedModelForecasts.compactMap(\.model), ["101"])
        XCTAssertEqual(viewModel.selectedModelIDs, ["101", "9101"])

        _ = await viewModel.loadForecast(spotID: spotID, modelIDs: [], isChangingSpot: false, persistSelection: true)
        let requests = await failing.requests
        XCTAssertEqual(requests.count, 2)
    }

    func testAForecastMissingAModelIsStale() {
        let now = Date()
        XCTAssertEqual(ForecastDashboardViewModel.recentFetchDate(failedModelIDs: [], now: now), now)
        let missing = ForecastDashboardViewModel.recentFetchDate(failedModelIDs: ["9101"], now: now)
        XCTAssertGreaterThanOrEqual(now.timeIntervalSince(missing), ForecastFreshness.maxAge)
    }

    func testRegisteringAgainKeepsTheProviderOrder() {
        ForecastProviderRegistry.resetForTesting()
        defer { ForecastProviderRegistry.resetForTesting() }
        ForecastProviderRegistry.register(.init(id: "second", name: "Second") { PrefixedProvider() })
        ForecastProviderRegistry.register(.init(id: "primary", name: "Primary") { StubProvider(name: "Primary", ids: ["101"]) })
        XCTAssertEqual(ForecastProviderRegistry.options.map(\.id), ["primary", "second"])
        XCTAssertEqual(ForecastProviderRegistry.current.sourceShortNames(for: ["WG-3", "101"]), ["P", "WG"])
    }
}
