//
//  VentusSettingsWindow.swift
//  Ventus package
//
//  The Mac app's Settings window (⌘,), with tabs (#578). It edits the same
//  stores as the Settings sheet on the other platforms and tells every open
//  forecast window to reload them.
//

#if os(macOS)
import SwiftUI

public extension Notification.Name {
    /// Posted by the Mac Settings window after it saves a setting.
    static let ventusSettingsDidChange = Notification.Name("org.forescoop.ventus.settingsDidChange")
}

/// Add to the Mac app with `Settings { VentusSettingsWindow(environment: environment) }`.
public struct VentusSettingsWindow: View {
    private let environment: AppEnvironment
    @State private var weatherBackgroundStyle: WeatherBackgroundStyle
    @State private var forecastViewMode: ForecastViewMode
    @State private var theme: VentusTheme
    @State private var appLanguage: AppLanguage
    @State private var appAppearanceMode: AppAppearanceMode
    @State private var preferredReadingSize: PreferredReadingSize
    @State private var gridHourStep: Int
    @State private var units: ForecastUnitPreferences

    public init(environment: AppEnvironment) {
        self.environment = environment
        _weatherBackgroundStyle = State(initialValue: environment.weatherBackgroundStyleStore.load())
        _forecastViewMode = State(initialValue: environment.forecastViewModeStore.load())
        _theme = State(initialValue: environment.ventusThemeStore.load())
        _appLanguage = State(initialValue: environment.appLanguageStore.load())
        _appAppearanceMode = State(initialValue: environment.appAppearanceModeStore.load())
        _preferredReadingSize = State(initialValue: environment.preferredReadingSizeStore.load())
        _gridHourStep = State(initialValue: environment.gridHourStepStore.load())
        _units = State(initialValue: environment.ventusForecastUnitStore.load(
            fallback: DeviceForecastPreferenceProvider().forecastUnitPreferences
        ))
    }

    public var body: some View {
        SettingsView(
            weatherBackgroundStyle: changed($weatherBackgroundStyle) { environment.weatherBackgroundStyleStore.save($0) },
            forecastViewMode: changed($forecastViewMode) { environment.forecastViewModeStore.save($0) },
            theme: changed($theme) { environment.ventusThemeStore.save($0) },
            appLanguage: changed($appLanguage) { environment.appLanguageStore.save($0) },
            appAppearanceMode: changed($appAppearanceMode) { environment.appAppearanceModeStore.save($0) },
            preferredReadingSize: changed($preferredReadingSize) { environment.preferredReadingSizeStore.save($0) },
            gridHourStep: changed($gridHourStep) { environment.gridHourStepStore.save($0) },
            units: changed($units) { environment.ventusForecastUnitStore.save($0) },
            isSettingsWindow: true,
            environment: environment
        )
        .environment(\.appEnvironment, environment)
        .modifier(VentusThemeModifier(theme: theme))
        .appLanguage(appLanguage)
        .appAppearance(appAppearanceMode)
        .id(appLanguage)
    }

    /// Saves the new value first, then tells the forecast windows, so they
    /// read the saved value when they reload.
    private func changed<Value: Equatable & Sendable>(
        _ binding: Binding<Value>,
        save: @escaping @MainActor (Value) -> Void
    ) -> Binding<Value> {
        Binding(
            get: { binding.wrappedValue },
            set: { newValue in
                guard newValue != binding.wrappedValue else { return }
                binding.wrappedValue = newValue
                save(newValue)
                NotificationCenter.default.post(name: .ventusSettingsDidChange, object: nil)
            }
        )
    }
}
#endif
