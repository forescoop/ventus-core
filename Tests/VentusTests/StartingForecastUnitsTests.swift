import XCTest
@testable import Ventus

final class StartingForecastUnitsTests: XCTestCase {
    private var suite = ""
    private var defaults: UserDefaults!

    override func setUp() {
        suite = "org.forescoop.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
    }

    private func device(_ identifier: String) -> ForecastUnitPreferences {
        DeviceForecastPreferenceProvider(locale: Locale(identifier: identifier)).forecastUnitPreferences
    }

    func testMetricRegionStartsInKnotsAndMetricUnits() {
        for identifier in ["es_AR", "en_GB", "de_DE"] {
            XCTAssertEqual(device(identifier), ForecastUnitPreferences(
                temperatureUnit: .celsius, windSpeedUnit: .knots, waveHeightUnit: .meters,
                pressureUnit: .hectopascals, precipitationUnit: .millimeters, freezingLevelUnit: .meters
            ), identifier)
        }
    }

    func testUnitedStatesStartsInKnotsAndImperialUnits() {
        XCTAssertEqual(device("en_US"), ForecastUnitPreferences(
            temperatureUnit: .fahrenheit, windSpeedUnit: .knots, waveHeightUnit: .feet,
            pressureUnit: .inchesOfMercury, precipitationUnit: .inches, freezingLevelUnit: .feet
        ))
    }

    func testTemperatureFollowsTheSystemTemperatureSetting() {
        XCTAssertEqual(device("es_AR@mu=fahrenhe").temperatureUnit, .fahrenheit)
        XCTAssertEqual(device("es_AR@mu=fahrenhe").precipitationUnit, .millimeters)
        XCTAssertEqual(device("en_US@mu=celsius").temperatureUnit, .celsius)
    }

    func testNewInstallKeepsFollowingTheSystem() {
        StartingForecastUnits.prepare(defaults: defaults, isExistingInstall: false, locale: Locale(identifier: "es_AR"))
        let store = VentusForecastUnitStore(defaults: defaults)
        XCTAssertFalse(store.hasStoredPreferences())
        XCTAssertEqual(store.load(fallback: device("en_US")), device("en_US"))
    }

    func testExistingInstallKeepsTheUnitsItShowed() {
        let locale = Locale(identifier: "es_AR")
        StartingForecastUnits.prepare(defaults: defaults, isExistingInstall: true, locale: locale)
        let units = VentusForecastUnitStore(defaults: defaults).load(fallback: device("es_AR"))
        XCTAssertEqual(units.windSpeedUnit, .kilometersPerHour)
        XCTAssertEqual(units, StartingForecastUnits.previousDefaults(locale: locale))
    }

    func testExistingInstallKeepsChosenUnits() {
        let store = VentusForecastUnitStore(defaults: defaults, deviceLocale: Locale(identifier: "en_US"))
        let chosen = device("es_AR").with(windSpeedUnit: .beaufort)
        store.save(chosen)
        StartingForecastUnits.prepare(defaults: defaults, isExistingInstall: true, locale: Locale(identifier: "en_US"))
        XCTAssertEqual(store.load(fallback: device("en_US")), chosen)
    }

    func testOnlyChangedUnitsStopFollowingTheSystem() {
        let store = VentusForecastUnitStore(defaults: defaults, deviceLocale: Locale(identifier: "es_AR"))
        store.save(device("es_AR").with(windSpeedUnit: .metersPerSecond))
        XCTAssertEqual(store.load(fallback: device("en_US")), device("en_US").with(windSpeedUnit: .metersPerSecond))
    }

    func testResettingFollowsTheSystemAgain() {
        let store = VentusForecastUnitStore(defaults: defaults, deviceLocale: Locale(identifier: "es_AR"))
        store.save(StartingForecastUnits.previousDefaults(locale: Locale(identifier: "en_US")))
        XCTAssertTrue(store.hasStoredPreferences())
        store.save(device("es_AR"))
        XCTAssertFalse(store.hasStoredPreferences())
        XCTAssertEqual(store.load(fallback: device("en_US")), device("en_US"))
    }

    func testDecisionIsMadeOnlyOnce() {
        StartingForecastUnits.prepare(defaults: defaults, isExistingInstall: false)
        StartingForecastUnits.prepare(defaults: defaults, isExistingInstall: true)
        XCTAssertFalse(VentusForecastUnitStore(defaults: defaults).hasStoredPreferences())
    }

    func testStoreOnDiskMarksAnExistingInstall() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        XCTAssertFalse(VentusPersistenceController.hasStore(in: nil))
        XCTAssertFalse(VentusPersistenceController.hasStore(in: directory))
        _ = VentusPersistenceController(inMemory: false, directory: directory)
        XCTAssertTrue(VentusPersistenceController.hasStore(in: directory))
    }
}
