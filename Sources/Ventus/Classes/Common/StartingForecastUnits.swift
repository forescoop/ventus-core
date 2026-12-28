import Foundation

enum StartingForecastUnits {
    static let decidedKey = "forecastUnit.startingUnits.v1"

    static func prepare(defaults: UserDefaults, isExistingInstall: Bool, locale: Locale = .autoupdatingCurrent) {
        guard !defaults.bool(forKey: decidedKey) else { return }
        if isExistingInstall {
            let store = VentusForecastUnitStore(defaults: defaults, deviceLocale: locale)
            store.save(store.load(fallback: previousDefaults(locale: locale)))
        }
        defaults.set(true, forKey: decidedKey)
    }

    static func previousDefaults(locale: Locale) -> ForecastUnitPreferences {
        let usesMetricSystem = locale.measurementSystem != .us
        return ForecastUnitPreferences(
            temperatureUnit: usesMetricSystem ? .celsius : .fahrenheit,
            windSpeedUnit: usesMetricSystem ? .kilometersPerHour : .milesPerHour,
            waveHeightUnit: usesMetricSystem ? .meters : .feet,
            pressureUnit: usesMetricSystem ? .hectopascals : .inchesOfMercury,
            precipitationUnit: usesMetricSystem ? .millimeters : .inches,
            freezingLevelUnit: usesMetricSystem ? .meters : .feet
        )
    }
}
