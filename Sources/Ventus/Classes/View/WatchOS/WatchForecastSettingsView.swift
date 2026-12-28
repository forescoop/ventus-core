#if os(watchOS)
import SwiftUI

/// Watch-sized settings for the units visible in its dashboard and grid.
struct WatchForecastSettingsView: View {
    @Binding var temperatureUnitRaw: String
    @Binding var windSpeedUnitRaw: String
    @Binding var waveHeightUnitRaw: String
    @Binding var pressureUnitRaw: String
    @Binding var precipitationUnitRaw: String
    @Binding var freezingLevelUnitRaw: String
    @Binding var appLanguage: AppLanguage
    @Binding var theme: VentusTheme
    var onProvidersChange: () -> Void = {}
    @State private var enabledProviderIDs = ForecastProviderRegistry.toggledOnIDs()
    @Environment(\.locale) private var locale
    @Environment(\.appEnvironment) private var environment

    var body: some View {
        Form {
            Section {
                Picker("Language", selection: $appLanguage) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(language.title(locale: locale)).tag(language)
                    }
                }
            } footer: {
                Text("Takes effect the next time you open Ventus.".localized(locale: locale))
            }

            Picker("Temperature", selection: $temperatureUnitRaw) {
                ForEach(TemperatureUnit.allCases) { unit in Text(unit.label).tag(unit.rawValue) }
            }
            Picker("Wind", selection: $windSpeedUnitRaw) {
                ForEach(WindSpeedUnit.allCases) { unit in Text(unit.label).tag(unit.rawValue) }
            }
            Picker("Pressure", selection: $pressureUnitRaw) {
                ForEach(PressureUnit.allCases) { unit in Text(unit.label).tag(unit.rawValue) }
            }
            Picker("Rain", selection: $precipitationUnitRaw) {
                ForEach(PrecipitationUnit.allCases) { unit in Text(unit.label).tag(unit.rawValue) }
            }
            Picker("Wave height", selection: $waveHeightUnitRaw) {
                ForEach(WaveHeightUnit.allCases) { unit in Text(unit.label).tag(unit.rawValue) }
            }
            Picker("Freezing level", selection: $freezingLevelUnitRaw) {
                ForEach(FreezingLevelUnit.allCases) { unit in Text(unit.label).tag(unit.rawValue) }
            }
            Button("Reset to defaults".localized(locale: locale), systemImage: "arrow.counterclockwise", action: resetUnits)

            Section("Appearance".localized(locale: locale)) {
                Picker("Theme".localized(locale: locale), selection: $theme) {
                    ForEach(VentusTheme.allCases) { theme in
                        Text(theme.title.localized(locale: locale)).tag(theme)
                    }
                }
            }

            if ForecastProviderRegistry.allowsChoosingProviders {
                Section {
                    ForEach(ForecastProviderRegistry.options) { option in
                        Toggle(isOn: Binding(
                            get: { enabledProviderIDs.contains(option.id) },
                            set: { _ in toggleProvider(option.id) }
                        )) {
                            Text(verbatim: option.name)
                        }
                        .disabled(enabledProviderIDs.contains(option.id) && !ForecastProviderRegistry.canDisable(option.id))
                        if option.showsAPIKeyField, enabledProviderIDs.contains(option.id) {
                            ForecastProviderAPIKeyField(option: option, onChange: onProvidersChange)
                        }
                    }
                } header: {
                    Text("Forecast providers".localized(locale: locale))
                } footer: {
                    Text("At least one stays on.".localized(locale: locale))
                }
            }

            Section {
                if FeatureFlags.forecastAlerts {
                    NavigationLink {
                        WatchForecastAlertsListView(environment: environment)
                    } label: {
                        Label("Forecast Alerts", systemImage: "bell.badge")
                    }
                }
                NavigationLink {
                    WatchAboutView()
                } label: {
                    Label("About Ventus", systemImage: "info.circle")
                }
            }
        }
        .navigationTitle("Settings")
        .onChange(of: theme) { _, theme in
            environment.ventusThemeStore.save(theme)
        }
        .forecastAccessibilityContainer(
            "Watch settings",
            hint: "Choose the units used in the forecast dashboard.",
            identifier: "watch.settings"
        )
    }
}

extension WatchForecastSettingsView {
    fileprivate func resetUnits() {
        let units = DeviceForecastPreferenceProvider().forecastUnitPreferences
        temperatureUnitRaw = units.temperatureUnit.rawValue
        windSpeedUnitRaw = units.windSpeedUnit.rawValue
        waveHeightUnitRaw = units.waveHeightUnit.rawValue
        pressureUnitRaw = units.pressureUnit.rawValue
        precipitationUnitRaw = units.precipitationUnit.rawValue
        freezingLevelUnitRaw = units.freezingLevelUnit.rawValue
    }

    fileprivate func toggleProvider(_ id: String) {
        ForecastProviderRegistry.setEnabled(id, !enabledProviderIDs.contains(id))
        enabledProviderIDs = ForecastProviderRegistry.toggledOnIDs()
        onProvidersChange()
    }
}
#endif
