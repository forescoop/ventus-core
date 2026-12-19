import XCTest
@testable import Ventus

final class RemoteSettingsTests: XCTestCase {
    private var original: UserDefaults!
    private var suiteName: String!
    private let defaults = RemoteSettings()

    override func setUp() {
        super.setUp()
        original = RemoteSettings.store
        suiteName = "RemoteSettingsTests.\(UUID().uuidString)"
        RemoteSettings.store = UserDefaults(suiteName: suiteName)!
        RemoteSettings.reload()
        ForecastProviderRegistry.resetForTesting()
    }

    override func tearDown() {
        RemoteSettings.store.removePersistentDomain(forName: suiteName)
        RemoteSettings.store = original
        RemoteSettings.reload()
        ForecastProviderRegistry.resetForTesting()
        super.tearDown()
    }

    func testMissingValuesKeepDefaults() {
        XCTAssertEqual(RemoteSettings.parse([:]), defaults)
        XCTAssertTrue(defaults.isVentusMixEnabled)
        XCTAssertTrue(defaults.disabledProviderIDs.isEmpty)
        XCTAssertEqual(ForecastFreshness.maxAge, 30 * 60)
        XCTAssertEqual(ForecastFreshness.storedMaxAge, 24 * 60 * 60)
        XCTAssertEqual(ForecastFreshness.storedLimit, 20)
    }

    func testValidValuesOverrideDefaults() {
        let settings = RemoteSettings.parse([
            "minimum_version": #"{"android":"0.2","ios":"1.1"}"#,
            "forecast_models": #"{"default":"45","mix":["9001","accuweather"],"hidden":["69"]}"#,
            "features": #"{"ventusMix":false,"providers":{"accuweather":false,"metno":true}}"#,
            "tuning": #"{"forecastFreshnessMinutes":15,"storedMaxAgeHours":12,"recentForecastsKept":10}"#,
            "links": #"{"models":"https://example.com/models","appStore":"https://apps.apple.com/app/id1"}"#,
        ], platform: "ios")
        XCTAssertEqual(settings.minimumVersion, "1.1")
        XCTAssertEqual(settings.defaultModelID, "45")
        XCTAssertEqual(settings.mixModelIDs, ["9001", "accuweather"])
        XCTAssertEqual(settings.hiddenModelIDs, ["69"])
        XCTAssertFalse(settings.isVentusMixEnabled)
        XCTAssertEqual(settings.disabledProviderIDs, ["accuweather"])
        XCTAssertEqual(settings.forecastFreshnessMinutes, 15)
        XCTAssertEqual(settings.storedMaxAgeHours, 12)
        XCTAssertEqual(settings.recentForecastsKept, 10)
        XCTAssertEqual(settings.modelsHelpURL.absoluteString, "https://example.com/models")
        XCTAssertEqual(settings.appStoreURL.absoluteString, "https://apps.apple.com/app/id1")
    }

    func testInvalidValuesAreIgnored() {
        XCTAssertEqual(RemoteSettings.parse([
            "minimum_version": #"{"ios":"latest"}"#,
            "message_banner": "not json",
            "forecast_models": #"{"default":"","mix":["a b"],"hidden":"69"}"#,
            "features": #"{"ventusMix":"no","providers":{"accuweather":"off","metno":0,"open-meteo":false}}"#,
            "tuning": #"{"forecastFreshnessMinutes":0,"storedMaxAgeHours":1000,"recentForecastsKept":2.5}"#,
            "links": #"{"models":"javascript:alert(1)","appStore":"https://apps.apple.com.example.com/x"}"#,
        ], platform: "ios"), defaults)
        XCTAssertEqual(RemoteSettings.parse(["features": #"{"providers":["accuweather"]}"#]), defaults)
    }

    func testVersionComparison() {
        XCTAssertEqual(RemoteSettings.compareVersions("1.1", "1.1.0"), 0)
        XCTAssertGreaterThan(RemoteSettings.compareVersions("1.10", "1.9"), 0)
        var settings = RemoteSettings()
        XCTAssertFalse(settings.requiresUpdate(version: "0.1"))
        settings.minimumVersion = "0.2"
        XCTAssertTrue(settings.requiresUpdate(version: "0.1"))
        XCTAssertFalse(settings.requiresUpdate(version: "0.2"))
        XCTAssertFalse(settings.requiresUpdate(version: ""))
    }

    func testBannerTargeting() {
        let settings = RemoteSettings.parse(["message_banner": #"{"id":"x","title":"Hi","link":"http://example.com","severity":"warning","platforms":["ios"],"minVersion":"0.1","maxVersion":"0.5"}"#])
        XCTAssertEqual(settings.banner(forVersion: "0.3", platform: "ios")?.severity, .warning)
        XCTAssertNil(settings.banner?.link)
        XCTAssertNil(settings.banner(forVersion: "0.6", platform: "ios"))
        XCTAssertNil(settings.banner(forVersion: "0.0.9", platform: "ios"))
        XCTAssertNil(settings.banner(forVersion: "0.3", platform: "macos"))
        XCTAssertNil(RemoteSettings.parse(["message_banner": #"{"severity":"critical"}"#]).banner)
    }

    func testOnlyUrgentValuesApplyBeforeTheNextLaunch() {
        RemoteSettings.apply([
            "features": #"{"ventusMix":false,"providers":{"accuweather":false}}"#,
            "tuning": #"{"forecastFreshnessMinutes":60}"#,
        ])
        XCTAssertEqual(RemoteSettings.live.disabledProviderIDs, ["accuweather"])
        XCTAssertTrue(RemoteSettings.current.isVentusMixEnabled)
        XCTAssertEqual(ForecastFreshness.maxAge, 30 * 60)
        RemoteSettings.reload()
        XCTAssertFalse(RemoteSettings.current.isVentusMixEnabled)
        XCTAssertEqual(ForecastFreshness.maxAge, 60 * 60)
        XCTAssertEqual(ForecastFreshness.backgroundInterval, 60 * 60)
        XCTAssertEqual(RemoteSettings.live.disabledProviderIDs, ["accuweather"])
    }

    func testAProviderTurnedOffRemotelyStopsAndComesBack() {
        ForecastProviderRegistry.register(.init(id: "limited", name: "Limited", isMixable: false) { StubProvider(name: "Limited", ids: ["201"], defaults: ["201"]) })
        XCTAssertTrue(ForecastProviderRegistry.current.recognizes(modelID: "201"))
        let changed = expectation(forNotification: ForecastProviderRegistry.didChange, object: nil)
        RemoteSettings.apply(["features": #"{"providers":{"limited":false}}"#])
        wait(for: [changed], timeout: 1)
        XCTAssertEqual(ForecastProviderRegistry.options.map(\.id), ["primary"])
        XCTAssertFalse(ForecastProviderRegistry.current.recognizes(modelID: "201"))
        XCTAssertFalse(ForecastProviderRegistry.isMixable(modelID: "201"))
        XCTAssertEqual(ForecastPlaceLoader.requestedModelIDs(["201"], provider: ForecastProviderRegistry.current), ["101"])
        XCTAssertEqual(RemoteSettings.providersToAnnounce().map(\.id), ["limited"])
        RemoteSettings.dismissProviders(["limited"])
        XCTAssertTrue(RemoteSettings.providersToAnnounce().isEmpty)
        RemoteSettings.apply([:])
        XCTAssertEqual(ForecastProviderRegistry.options.map(\.id), ["primary", "limited"])
        RemoteSettings.apply(["features": #"{"providers":{"limited":false}}"#])
        XCTAssertEqual(RemoteSettings.providersToAnnounce().map(\.id), ["limited"])
    }

    func testAProviderNobodyUsesIsNotAnnounced() {
        ForecastProviderRegistry.register(.init(id: "keyed", name: "Keyed", requiresAPIKey: true) { StubProvider(name: "Keyed", ids: ["301"]) })
        let unchanged = expectation(forNotification: ForecastProviderRegistry.didChange, object: nil)
        unchanged.isInverted = true
        RemoteSettings.apply(["features": #"{"providers":{"keyed":false}}"#])
        wait(for: [unchanged], timeout: 0.2)
        XCTAssertTrue(RemoteSettings.providersToAnnounce().isEmpty)
        XCTAssertEqual(ForecastProviderRegistry.options.map(\.id), ["primary"])
    }

    func testOpenMeteoTakesOverWhenNothingElseIsLeft() {
        let suite = UserDefaults(suiteName: suiteName)!
        ForecastProviderRegistry.removeAllProviders()
        for id in ["open-meteo", "metno", "weatherkit"] {
            ForecastProviderRegistry.register(.init(id: id, name: id) { StubProvider(name: id, ids: ["1"]) })
        }
        suite.set(["open-meteo", "weatherkit"], forKey: ForecastProviderRegistry.disabledKey)
        RemoteSettings.apply(["features": #"{"providers":{"metno":false}}"#])
        XCTAssertEqual(ForecastProviderRegistry.enabledOptions(in: suite).map(\.id), ["open-meteo"])
    }

    func testRemoteMixAndHiddenModels() {
        RemoteSettings.store.set(["forecast_models": #"{"mix":["102","999"],"hidden":["101"]}"#], forKey: RemoteSettings.valuesKey)
        RemoteSettings.reload()
        let provider = StubProvider(name: "Primary", ids: ["101", "102"], defaults: ["101"])
        XCTAssertEqual(provider.startingModelIDs, ["102"])
        XCTAssertEqual(provider.visibleModelGroups.flatMap(\.models).map(\.id), ["102"])
        XCTAssertEqual(StubProvider(name: "Other", ids: ["5"], defaults: ["5"]).startingModelIDs, ["5"])
    }
}
