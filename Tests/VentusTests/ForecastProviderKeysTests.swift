import XCTest
@testable import Ventus

final class ForecastProviderKeysTests: XCTestCase {
    private let suite = "ForecastProviderKeysTests-\(UUID().uuidString)"
    private var defaults: UserDefaults!
    private var savedStore: (any ForecastProviderKeyStoring)!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
        savedStore = ForecastProviderKeys.store
        ForecastProviderKeys.store = InMemoryForecastProviderKeyStore()
        ForecastProviderRegistry.resetForTesting()
        ForecastProviderRegistry.register(.init(id: "keyed", name: "Keyed", requiresAPIKey: true, isMixable: false) {
            StubProvider(name: "Keyed", ids: ["900"], defaults: ["900"])
        })
    }

    override func tearDown() {
        ForecastProviderRegistry.resetForTesting()
        ForecastProviderKeys.store = savedStore
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    func testKeysAreTrimmedAndBlankKeysAreRemoved() {
        let changed = expectation(forNotification: ForecastProviderRegistry.didChange, object: nil)
        ForecastProviderKeys.setAPIKey("  abc123 \n", for: "keyed")
        wait(for: [changed], timeout: 1)
        XCTAssertEqual(ForecastProviderKeys.apiKey(for: "keyed"), "abc123")
        ForecastProviderKeys.setAPIKey("   ", for: "keyed")
        XCTAssertNil(ForecastProviderKeys.apiKey(for: "keyed"))
        ForecastProviderKeys.setAPIKey("abc", for: "keyed")
        ForecastProviderKeys.setAPIKey(nil, for: "keyed")
        XCTAssertNil(ForecastProviderKeys.apiKey(for: "keyed"))
        XCTAssertNil(ForecastProviderKeys.store.key(for: "keyed"))
    }

    func testKeysAreStoredPerProvider() {
        ForecastProviderKeys.setAPIKey("one", for: "keyed")
        ForecastProviderKeys.setAPIKey("two", for: "other")
        XCTAssertEqual(ForecastProviderKeys.apiKey(for: "keyed"), "one")
        XCTAssertEqual(ForecastProviderKeys.apiKey(for: "other"), "two")
    }

    func testAnOptionalKeyProviderIsOnWithoutAKey() {
        ForecastProviderRegistry.register(.init(id: "optional", name: "Optional", acceptsAPIKey: true) {
            StubProvider(name: "Optional", ids: ["800"], defaults: ["800"])
        })
        let option = ForecastProviderRegistry.options.first { $0.id == "optional" }
        XCTAssertEqual(option?.showsAPIKeyField, true)
        XCTAssertEqual(option?.requiresAPIKey, false)
        XCTAssertTrue(ForecastProviderRegistry.isEnabled("optional", in: defaults))
        XCTAssertTrue(ForecastProviderRegistry.enabledOptions(in: defaults).map(\.id).contains("optional"))
        XCTAssertEqual(ForecastProviderRegistry.options.first { $0.id == "keyed" }?.showsAPIKeyField, true)
    }

    func testAKeyProviderStartsOff() {
        ForecastProviderKeys.setAPIKey("abc", for: "keyed")
        XCTAssertFalse(ForecastProviderRegistry.isEnabled("keyed", in: defaults))
        XCTAssertEqual(ForecastProviderRegistry.enabledOptions(in: defaults).map(\.id), ["primary"])
        XCTAssertTrue(ForecastProviderRegistry.current(in: defaults) is StubProvider)
    }

    func testAKeyProviderIsUsedOnlyWhenOnAndKeyed() {
        ForecastProviderRegistry.setEnabled("keyed", true, in: defaults)
        XCTAssertTrue(ForecastProviderRegistry.isEnabled("keyed", in: defaults))
        XCTAssertEqual(defaults.stringArray(forKey: ForecastProviderRegistry.enabledKey), ["keyed"])
        XCTAssertEqual(ForecastProviderRegistry.toggledOnIDs(in: defaults), ["primary", "keyed"])
        XCTAssertEqual(ForecastProviderRegistry.enabledOptions(in: defaults).map(\.id), ["primary"])

        ForecastProviderKeys.setAPIKey("abc", for: "keyed")
        XCTAssertEqual(ForecastProviderRegistry.enabledOptions(in: defaults).map(\.id), ["primary", "keyed"])
        XCTAssertTrue(ForecastProviderRegistry.current(in: defaults) is CombinedForecastProvider)

        ForecastProviderRegistry.setEnabled("keyed", false, in: defaults)
        XCTAssertEqual(ForecastProviderRegistry.enabledOptions(in: defaults).map(\.id), ["primary"])
    }

    func testAKeyProviderDoesNotKeepTheLastRegularProviderOn() {
        ForecastProviderKeys.setAPIKey("abc", for: "keyed")
        ForecastProviderRegistry.setEnabled("keyed", true, in: defaults)
        XCTAssertFalse(ForecastProviderRegistry.canDisable("primary", in: defaults))
        ForecastProviderRegistry.setEnabled("primary", false, in: defaults)
        XCTAssertEqual(ForecastProviderRegistry.enabledOptions(in: defaults).map(\.id), ["primary", "keyed"])
        XCTAssertTrue(ForecastProviderRegistry.canDisable("keyed", in: defaults))
    }

    func testAKeyProviderDoesNotBlockTurningOffOtherRegularProviders() {
        ForecastProviderRegistry.registerDevelopmentProvider(.init(id: "sample", name: "Sample") { StubProvider(name: "Sample", ids: ["1"], defaults: ["1"]) })
        ForecastProviderKeys.setAPIKey("abc", for: "keyed")
        ForecastProviderRegistry.setEnabled("keyed", true, in: defaults)
        ForecastProviderRegistry.setEnabled("primary", false, in: defaults)
        XCTAssertEqual(ForecastProviderRegistry.enabledOptions(in: defaults).map(\.id), ["keyed", "sample"])
        XCTAssertFalse(ForecastProviderRegistry.canDisable("sample", in: defaults))
    }

    func testOnlyOptionsWithALogoAndAShownModelHaveLogos() {
        XCTAssertTrue(ForecastProviderRegistry.logoOptions(forModelIDs: ["900"]).isEmpty)
        ForecastProviderRegistry.register(.init(
            id: "keyed",
            name: "Keyed",
            requiresAPIKey: true,
            isMixable: false,
            apiKeyURL: URL(string: "https://example.com/keys"),
            logo: ForecastProviderLogo(imageName: "logo", bundle: .main, link: URL(string: "https://example.com")!, accessibilityLabel: "Keyed")
        ) { StubProvider(name: "Keyed", ids: ["900"]) })
        XCTAssertEqual(ForecastProviderRegistry.logoOptions(forModelIDs: ["101", "900"]).map(\.id), ["keyed"])
        XCTAssertTrue(ForecastProviderRegistry.logoOptions(forModelIDs: ["101"]).isEmpty)
    }

    func testNonMixableModelsAreKnownByTheRegistry() {
        XCTAssertTrue(ForecastProviderRegistry.isMixable(modelID: "101"))
        XCTAssertFalse(ForecastProviderRegistry.isMixable(modelID: "900"))
    }

    func testVentusMixLeavesOutNonMixableModels() throws {
        let mix = try XCTUnwrap(SpotForecast.blended([model("101", rh: 20), model("102", rh: 40), model("900", rh: 90)]))
        XCTAssertEqual(mix.model, SpotForecast.blendedModelID)
        XCTAssertEqual(mix.forecast?.relativeHumidity(hh: "0"), 30)
    }

    func testOneMixableModelIsShownWithoutAMix() throws {
        let mixable = model("101", rh: 20)
        let shown = try XCTUnwrap(SpotForecast.blended([model("900", rh: 90), mixable]))
        XCTAssertTrue(shown === mixable)
    }

    func testOnlyNonMixableModelsAreShownWithoutAMix() throws {
        let first = model("900", rh: 90)
        let shown = try XCTUnwrap(SpotForecast.blended([first, model("901", rh: 10)]) { _ in false })
        XCTAssertTrue(shown === first)
    }

    func testNonMixableModelsHaveNoShareOfTheMix() {
        XCTAssertEqual(mixWeights(for: [model("101", rh: 20), model("900", rh: 90)]), [1, 0])
    }

    private func model(_ id: String, rh: Double) -> SpotForecast {
        try! XCTUnwrap(SpotForecast(map: [
            "id_spot": "test-spot",
            "spotname": "Test spot",
            "country": "Testland",
            "models": [id],
            "forecast": [id: ["initstamp": 1_796_018_400, "model_name": "Model \(id)", "WINDSPD": ["0": 5.0], "RH": ["0": rh]]]
        ]))
    }
}
