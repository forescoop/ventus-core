#if os(macOS)
import AppKit
import SwiftUI

public extension Notification.Name {
    static let ventusSettingsDidChange = Notification.Name("org.forescoop.ventus.settingsDidChange")
    static let ventusDefaultViewDidChange = Notification.Name("org.forescoop.ventus.defaultViewDidChange")
}

struct VentusSettingsValues: Equatable {
    var weatherBackgroundStyle: WeatherBackgroundStyle
    var forecastViewMode: ForecastViewMode
    var theme: VentusTheme
    var appLanguage: AppLanguage
    var appAppearanceMode: AppAppearanceMode
    var preferredReadingSize: PreferredReadingSize
    var gridHourStep: Int
    var units: ForecastUnitPreferences

    @MainActor
    init(environment: AppEnvironment) {
        weatherBackgroundStyle = environment.weatherBackgroundStyleStore.load()
        forecastViewMode = environment.forecastViewModeStore.load()
        theme = environment.ventusThemeStore.load()
        appLanguage = environment.appLanguageStore.load()
        appAppearanceMode = environment.appAppearanceModeStore.load()
        preferredReadingSize = environment.preferredReadingSizeStore.load()
        gridHourStep = environment.gridHourStepStore.load()
        units = environment.ventusForecastUnitStore.load(
            fallback: DeviceForecastPreferenceProvider().forecastUnitPreferences
        )
    }
}

public struct VentusSettingsWindow: View {
    private let environment: AppEnvironment
    @State private var values: VentusSettingsValues

    public init(environment: AppEnvironment) {
        self.environment = environment
        _values = State(initialValue: VentusSettingsValues(environment: environment))
    }

    public var body: some View {
        SettingsView(
            weatherBackgroundStyle: changed(\.weatherBackgroundStyle) { environment.weatherBackgroundStyleStore.save($0) },
            forecastViewMode: changed(\.forecastViewMode, notification: .ventusDefaultViewDidChange) {
                environment.forecastViewModeStore.save($0)
            },
            theme: changed(\.theme) { environment.ventusThemeStore.save($0) },
            appLanguage: changed(\.appLanguage) { environment.appLanguageStore.save($0) },
            appAppearanceMode: changed(\.appAppearanceMode) { environment.appAppearanceModeStore.save($0) },
            preferredReadingSize: changed(\.preferredReadingSize) { environment.preferredReadingSizeStore.save($0) },
            gridHourStep: changed(\.gridHourStep) { environment.gridHourStepStore.save($0) },
            units: changed(\.units) { environment.ventusForecastUnitStore.save($0) },
            isSettingsWindow: true,
            environment: environment
        )
        .environment(\.appEnvironment, environment)
        .modifier(VentusThemeModifier(theme: values.theme))
        .appLanguage(values.appLanguage)
        .appAppearance(values.appAppearanceMode)
        .id(values.appLanguage)
        .onAppear(perform: reload)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            reload()
        }
    }

    private func reload() {
        let stored = VentusSettingsValues(environment: environment)
        if stored != values { values = stored }
    }

    private func changed<Value: Equatable & Sendable>(
        _ keyPath: WritableKeyPath<VentusSettingsValues, Value>,
        notification: Notification.Name = .ventusSettingsDidChange,
        save: @escaping @MainActor (Value) -> Void
    ) -> Binding<Value> {
        Binding(
            get: { values[keyPath: keyPath] },
            set: { newValue in
                guard newValue != values[keyPath: keyPath] else { return }
                values[keyPath: keyPath] = newValue
                save(newValue)
                NotificationCenter.default.post(name: notification, object: nil)
            }
        )
    }
}
#endif
