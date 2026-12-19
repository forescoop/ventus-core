import XCTest
@testable import Ventus

extension ForecastProviderRegistry {
    static func resetForTesting() {
        removeAllProviders()
        register(.init(id: "primary", name: "Primary") { StubProvider(name: "Primary", ids: ["101", "102"], defaults: ["101"]) })
    }
}

final class ForecastProviderRegistryTests: XCTestCase {
    override func setUp() {
        super.setUp()
        ForecastProviderRegistry.resetForTesting()
    }

    override func tearDown() {
        ForecastProviderRegistry.resetForTesting()
        super.tearDown()
    }

    func testAUsedUpProviderExplainsItsLimit() {
        func register(calls: Int) {
            ForecastProviderRegistry.register(.init(id: "limited", name: "Limited", usage: { ForecastProviderUsage(calls: calls, limit: 10) }) {
                StubProvider(name: "Limited", ids: ["201"], defaults: ["201"])
            })
        }
        let now = Date(timeIntervalSince1970: 1_797_672_600)
        register(calls: 9)
        XCTAssertNil(ForecastProviderRegistry.reachedLimit(forModelID: "201", now: now))
        register(calls: 13)
        XCTAssertEqual(
            ForecastProviderRegistry.reachedLimit(forModelID: "201", now: now),
            ForecastProviderLimitError(providerID: "limited", providerName: "Limited", dailyLimit: 10, resetsAt: ForecastProviderLimitError.nextUTCMidnight(after: now))
        )
        XCTAssertNil(ForecastProviderRegistry.reachedLimit(forModelID: "101", now: now))
    }

    func testAnAppThatRegisteredNothingGetsNoModels() async {
        ForecastProviderRegistry.removeAllProviders()
        XCTAssertTrue(ForecastProviderRegistry.current is UnavailableForecastProvider)
        XCTAssertTrue(ForecastProviderRegistry.current.availableModels.isEmpty)
        do {
            _ = try await ForecastProviderRegistry.current.modelForecasts(at: ForecastLocation(latitude: 0, longitude: 0, name: "Zero"), modelIDs: [])
            XCTFail("expected noProviderRegistered")
        } catch {
            XCTAssertEqual(error as? ForecastProviderError, .noProviderRegistered)
        }
    }

    func testOneProviderIsUsedDirectly() {
        XCTAssertEqual(ForecastProviderRegistry.options.map(\.id), ["primary"])
        XCTAssertTrue(ForecastProviderRegistry.current is StubProvider)
        XCTAssertEqual(ForecastProviderRegistry.current.modelGroups.map(\.name), ["Primary"])
    }

    func testDevelopmentProviderJoinsTheRegularOnes() {
        ForecastProviderRegistry.registerDevelopmentProvider(.init(id: "sample", name: "Sample") { StubProvider(name: "Sample", ids: ["1", "2"], defaults: ["1"]) })
        let current = ForecastProviderRegistry.current
        XCTAssertTrue(current is CombinedForecastProvider)
        XCTAssertEqual(current.modelGroups.map(\.name), ["Primary", "Sample"])
        XCTAssertEqual(current.defaultModelIDs, ["101", "1"])
        XCTAssertEqual(current.model(id: "2")?.name, "Sample 2")
    }

    func testCombinedProviderAsksEachProviderOnlyForItsModels() async throws {
        let first = StubProvider(name: "A", ids: ["1", "2"])
        let second = StubProvider(name: "B", ids: ["3"])
        let combined = CombinedForecastProvider(providers: [first, second])
        let location = ForecastLocation(latitude: -41.13, longitude: -71.31, name: "Bariloche")
        let forecasts = try await combined.modelForecasts(at: location, modelIDs: ["3", "1", "unknown"])
        XCTAssertEqual(forecasts.compactMap(\.model), ["3", "1"])
        let firstRequests = await first.requests
        let secondRequests = await second.requests
        XCTAssertEqual(firstRequests, [["1"]])
        XCTAssertEqual(secondRequests, [["3"]])
    }

    func testCombinedProviderKeepsOtherModelsWhenOneProviderFails() async throws {
        let combined = CombinedForecastProvider(providers: [StubProvider(name: "A", ids: ["1"], fails: true), StubProvider(name: "B", ids: ["3"])])
        let location = ForecastLocation(latitude: 0, longitude: 0, name: "Zero")
        let forecasts = try await combined.modelForecasts(at: location, modelIDs: ["1", "3"])
        XCTAssertEqual(forecasts.compactMap(\.model), ["3"])
        do {
            _ = try await combined.modelForecasts(at: location, modelIDs: ["1"])
            XCTFail("expected the only provider's error")
        } catch {}
    }

    func testCombinedProviderReportsTheModelsWhoseProviderFailed() async throws {
        let combined = CombinedForecastProvider(providers: [StubProvider(name: "A", ids: ["1", "2"], fails: true), StubProvider(name: "B", ids: ["3"])])
        let load = try await combined.loadModelForecasts(at: ForecastLocation(latitude: 0, longitude: 0, name: "Zero"), modelIDs: ["1", "3", "2"])
        XCTAssertEqual(load.forecasts.compactMap(\.model), ["3"])
        XCTAssertEqual(load.failedModelIDs, ["1", "2"])
    }

    func testCombinedProviderReportsAProviderOutOfCalls() async throws {
        let limit = ForecastProviderLimitError(providerID: "a", providerName: "A", dailyLimit: 10, resetsAt: Date(timeIntervalSince1970: 1_765_238_400))
        let combined = CombinedForecastProvider(providers: [StubProvider(name: "A", ids: ["1"], failure: limit), StubProvider(name: "B", ids: ["3"])])
        let load = try await combined.loadModelForecasts(at: ForecastLocation(latitude: 0, longitude: 0, name: "Zero"), modelIDs: ["1", "3"])
        XCTAssertEqual(load.forecasts.compactMap(\.model), ["3"])
        XCTAssertEqual(load.limits, [limit])
        let other = CombinedForecastProvider(providers: [StubProvider(name: "A", ids: ["1"], fails: true), StubProvider(name: "B", ids: ["3"])])
        let otherLoad = try await other.loadModelForecasts(at: ForecastLocation(latitude: 0, longitude: 0, name: "Zero"), modelIDs: ["1", "3"])
        XCTAssertTrue(otherLoad.limits.isEmpty)
    }

    func testCallsResetAtTheNextUTCMidnight() {
        let lateEvening = Date(timeIntervalSince1970: 1_765_238_399)
        XCTAssertEqual(ForecastProviderLimitError.nextUTCMidnight(after: lateEvening), Date(timeIntervalSince1970: 1_765_238_400))
        XCTAssertEqual(ForecastProviderLimitError.nextUTCMidnight(after: Date(timeIntervalSince1970: 1_765_238_400)), Date(timeIntervalSince1970: 1_765_324_800))
    }

    func testASingleProviderReportsNoFailedModels() async throws {
        let load = try await StubProvider(name: "B", ids: ["3"]).loadModelForecasts(at: ForecastLocation(latitude: 0, longitude: 0, name: "Zero"), modelIDs: ["3"])
        XCTAssertEqual(load.forecasts.compactMap(\.model), ["3"])
        XCTAssertEqual(load.failedModelIDs, [])
    }

    func testCombinedProviderDropsDuplicateModelIDs() {
        let combined = CombinedForecastProvider(providers: [StubProvider(name: "A", ids: ["1"]), StubProvider(name: "B", ids: ["1", "2"])])
        XCTAssertEqual(combined.availableModelIDs, ["1", "2"])
        XCTAssertEqual(combined.modelGroups.map { $0.models.map(\.id) }, [["1"], ["2"]])
    }

    func testSourceShortNamesFollowTheModelsUsed() {
        let combined = CombinedForecastProvider(providers: [StubProvider(name: "Primary", ids: ["101"], defaults: ["101"]), StubProvider(name: "Second Source", ids: ["3"], defaults: ["3"])])
        XCTAssertEqual(combined.sourceShortNames(for: ["101"]), ["P"])
        XCTAssertEqual(combined.sourceShortNames(for: ["3"]), ["SS"])
        XCTAssertEqual(combined.sourceShortNames(for: ["3", "101"]), ["P", "SS"])
        XCTAssertEqual(combined.sourceShortNames(for: ["unknown"]), ["P"])
        XCTAssertEqual(StubProvider(name: "Primary", ids: ["101"], defaults: ["101"]).sourceShortNames(for: []), ["P"])
    }
}

actor StubProvider: ForecastProviding {
    nonisolated let providerName: String
    nonisolated let ids: [String]
    nonisolated let defaultModelIDs: [String]
    nonisolated let fails: Bool
    nonisolated let failure: (any Error)?
    private(set) var requests = [[String]]()

    init(name: String, ids: [String], defaults: [String] = [], fails: Bool = false, failure: (any Error)? = nil) {
        providerName = name
        self.ids = ids
        defaultModelIDs = defaults
        self.fails = fails || failure != nil
        self.failure = failure
    }

    nonisolated var availableModels: [ForecastModelInfo] {
        ids.map { ForecastModelInfo(id: $0, name: "\(providerName) \($0)", provider: providerName) }
    }

    func forecast(at location: ForecastLocation, modelIDs: [String]) async throws -> SpotForecast? {
        try await modelForecasts(at: location, modelIDs: modelIDs).first
    }

    func modelForecasts(at location: ForecastLocation, modelIDs: [String]) async throws -> [SpotForecast] {
        requests.append(modelIDs)
        if fails { throw failure ?? URLError(.badServerResponse) }
        return try modelIDs.map { id in
            let map: [String: Any] = [
                "id_spot": "0", "spotname": location.name, "country": "",
                "lat": location.latitude, "lon": location.longitude, "tz": "UTC", "models": [Int(id)!],
                "forecast": [id: ["initstamp": 1_765_180_800, "model_name": id, "WINDSPD": ["0": 5.0], "TMP": ["0": 10.0]]],
            ]
            return try XCTUnwrap(SpotForecast(map: map))
        }
    }

    func searchPlaces(_ query: String) async throws -> [ForecastLocation] { [] }
}

final class ForecastProviderSwitchTests: XCTestCase {
    private let suite = "ForecastProviderSwitchTests-\(UUID().uuidString)"
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
        ForecastProviderRegistry.resetForTesting()
        ForecastProviderRegistry.registerDevelopmentProvider(.init(id: "sample", name: "Sample") { StubProvider(name: "Sample", ids: ["1"], defaults: ["1"]) })
    }

    override func tearDown() {
        ForecastProviderRegistry.resetForTesting()
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    func testEveryProviderStartsOn() {
        XCTAssertTrue(ForecastProviderRegistry.allowsChoosingProviders)
        XCTAssertEqual(ForecastProviderRegistry.enabledOptions(in: defaults).map(\.id), ["primary", "sample"])
        XCTAssertTrue(ForecastProviderRegistry.current(in: defaults) is CombinedForecastProvider)
    }

    func testTurningOneOffUsesTheOtherAlone() {
        let changed = expectation(forNotification: ForecastProviderRegistry.didChange, object: nil)
        ForecastProviderRegistry.setEnabled("primary", false, in: defaults)
        wait(for: [changed], timeout: 1)
        XCTAssertEqual(ForecastProviderRegistry.enabledOptions(in: defaults).map(\.id), ["sample"])
        XCTAssertFalse(ForecastProviderRegistry.current(in: defaults) is CombinedForecastProvider)
        ForecastProviderRegistry.setEnabled("primary", true, in: defaults)
        XCTAssertEqual(ForecastProviderRegistry.enabledOptions(in: defaults).map(\.id), ["primary", "sample"])
    }

    func testTheLastProviderCannotBeTurnedOff() {
        ForecastProviderRegistry.setEnabled("primary", false, in: defaults)
        ForecastProviderRegistry.setEnabled("sample", false, in: defaults)
        XCTAssertEqual(ForecastProviderRegistry.enabledOptions(in: defaults).map(\.id), ["sample"])
    }

    func testProvidersThatDisappearDoNotLeaveTheAppEmpty() {
        defaults.set(["primary", "sample"], forKey: ForecastProviderRegistry.disabledKey)
        XCTAssertEqual(ForecastProviderRegistry.enabledOptions(in: defaults).map(\.id), ["primary", "sample"])
    }
}
