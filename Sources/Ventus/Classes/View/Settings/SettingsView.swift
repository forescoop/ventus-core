//
//  SettingsView.swift
//  Ventus package
//
//  Created by Javier Fuchs on 07/31/26.
//  Copyright © 2026 Mobile Patagonia. All rights reserved.
//

import SwiftUI

public struct SettingsView: View {
    private enum SettingsDestination: Hashable {
        case readingSize
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.appEnvironment) private var environment
    @Binding private var weatherBackgroundStyle: WeatherBackgroundStyle
    @Binding private var forecastViewMode: ForecastViewMode
    @Binding private var theme: VentusTheme
    @Binding private var appLanguage: AppLanguage
    @Binding private var appAppearanceMode: AppAppearanceMode
    @Binding private var preferredReadingSize: PreferredReadingSize
    private var units: Binding<ForecastUnitPreferences>?
    private let focusedProviderID: String?
    private let isSettingsWindow: Bool
#if os(macOS)
    @AppStorage(MacSettingsTab.storageKey) private var macSettingsTab: MacSettingsTab = .general
    @AppStorage(VentusMenuBarExtra.isShownKey) private var showsMenuBarExtra = VentusMenuBarExtra.isShownByDefault
#endif
    @State private var navigationPath = NavigationPath()
    @State private var notificationsEnabled: Bool
    @State private var enabledProviderIDs = ForecastProviderRegistry.toggledOnIDs()
    @State private var moonPhasesEnabled: Bool
    @AppStorage(WindDirectionDisplayMode.storageKey) private var windDirectionStyle: WindDirectionDisplayMode = .arrow
    @AppStorage(ForecastPrecipitationPreferences.agreementKey, store: ForecastPrecipitationPreferences.store)
    private var showsRainAgreement = false
    @AppStorage(ForecastPrecipitationPreferences.mixModeKey, store: ForecastPrecipitationPreferences.store)
    private var precipitationMixMode: PrecipitationMixMode = .median
#if !os(watchOS)
    @Binding private var gridHourStep: Int
#endif

#if !os(watchOS)
    public init(
        weatherBackgroundStyle: Binding<WeatherBackgroundStyle>,
        forecastViewMode: Binding<ForecastViewMode>,
        theme: Binding<VentusTheme>,
        appLanguage: Binding<AppLanguage>,
        appAppearanceMode: Binding<AppAppearanceMode>,
        preferredReadingSize: Binding<PreferredReadingSize>,
        gridHourStep: Binding<Int>,
        units: Binding<ForecastUnitPreferences>? = nil,
        focusedProviderID: String? = nil,
        isSettingsWindow: Bool = false,
        environment: AppEnvironment
    ) {
        self.units = units
        self.focusedProviderID = focusedProviderID
        self.isSettingsWindow = isSettingsWindow
        _weatherBackgroundStyle = weatherBackgroundStyle
        _forecastViewMode = forecastViewMode
        _theme = theme
        _appLanguage = appLanguage
        _appAppearanceMode = appAppearanceMode
        _preferredReadingSize = preferredReadingSize
        _gridHourStep = gridHourStep
        _notificationsEnabled = State(initialValue: environment.forecastSevereWeatherNotificationsStore.load())
        _moonPhasesEnabled = State(initialValue: ForecastMoonPreference.isEnabled)
    }
#else
    public init(
        weatherBackgroundStyle: Binding<WeatherBackgroundStyle>,
        forecastViewMode: Binding<ForecastViewMode>,
        theme: Binding<VentusTheme>,
        appLanguage: Binding<AppLanguage>,
        appAppearanceMode: Binding<AppAppearanceMode>,
        preferredReadingSize: Binding<PreferredReadingSize>,
        focusedProviderID: String? = nil,
        environment: AppEnvironment
    ) {
        self.focusedProviderID = focusedProviderID
        self.isSettingsWindow = false
        _weatherBackgroundStyle = weatherBackgroundStyle
        _forecastViewMode = forecastViewMode
        _theme = theme
        _appLanguage = appLanguage
        _appAppearanceMode = appAppearanceMode
        _preferredReadingSize = preferredReadingSize
        _notificationsEnabled = State(initialValue: environment.forecastSevereWeatherNotificationsStore.load())
        _moonPhasesEnabled = State(initialValue: ForecastMoonPreference.isEnabled)
    }
#endif

    public var body: some View {
        NavigationStack(path: $navigationPath) {
            Group {
#if os(macOS)
                if isSettingsWindow {
                    macTabsBody
                } else {
                    macColumnsBody
                }
#elseif os(tvOS)
                tvSettingsBody
#else
                ScrollViewReader { proxy in
                Form {
                    layoutSection
#if !os(watchOS)
                    forecastHoursSection
#endif
                    if units != nil {
                        unitsSection
                    }
                    animationsSection
                    systemSection
                    displaySection
                    astronomySection
                    rainSection
                    appearanceSection
                    languageSection
                    if FeatureFlags.severeWeatherAlerts {
                        notificationsSection
                    }
                    if ForecastProviderRegistry.allowsChoosingProviders {
                        forecastProviderSection
                    }
                }
                .task {
                    guard let id = focusedProviderID else { return }
                    try? await Task.sleep(for: .milliseconds(300))
                    withAnimation { proxy.scrollTo(Self.providerRowID(id), anchor: .top) }
                }
                }
#endif
            }
            .navigationDestination(for: SettingsDestination.self) { destination in
                switch destination {
                case .readingSize:
#if os(tvOS)
                    tvReadingSizeScreen
#else
                    readingSizeScreen
#endif
                }
            }
            .onAppear(perform: enableFocusedProvider)
            .navigationTitle("Settings".localized)
            .toolbar {
                if !isSettingsWindow {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done".localized) { dismiss() }
                    }
                }
            }
        }
#if os(macOS)
        .frame(minWidth: isSettingsWindow ? 560 : 720, idealWidth: isSettingsWindow ? 620 : 760, minHeight: 420, idealHeight: 560)
#endif
        .onChange(of: weatherBackgroundStyle) { _, style in
            environment.weatherBackgroundStyleStore.save(style)
            environment.analytics.log(.weatherBackgroundChanged(style.rawValue))
        }
        .onChange(of: forecastViewMode) { _, mode in
            if isSettingsWindow { return }
            environment.forecastViewModeStore.save(mode)
            environment.analytics.log(.viewModeChanged(mode.rawValue))
        }
        .onChange(of: theme) { _, theme in
            environment.ventusThemeStore.save(theme)
            environment.analytics.log(.themeChanged(theme.rawValue))
        }
        .onChange(of: appLanguage) { _, appLanguage in
            environment.appLanguageStore.save(appLanguage)
            environment.analytics.log(.languageChanged(appLanguage.rawValue))
        }
        .onChange(of: appAppearanceMode) { _, mode in
            environment.appAppearanceModeStore.save(mode)
            environment.analytics.log(.appearanceModeChanged(mode.rawValue))
        }
        .onChange(of: preferredReadingSize) { _, size in
            environment.preferredReadingSizeStore.save(size)
        }
        .onChange(of: notificationsEnabled) { _, isEnabled in
            environment.forecastSevereWeatherNotificationsStore.save(isEnabled)
        }
        .onChange(of: moonPhasesEnabled) { _, isEnabled in
            ForecastMoonPreference.save(isEnabled)
        }
        .onChange(of: precipitationMixMode) { _, _ in
            NotificationCenter.default.post(name: ForecastPrecipitationPreferences.didChange, object: nil)
#if os(iOS) && canImport(WatchConnectivity)
            WatchAccountSync.shared.sendSettings()
#endif
        }
#if !os(watchOS)
        .onChange(of: gridHourStep) { _, step in
            environment.gridHourStepStore.save(step)
        }
#endif
        .forecastAccessibilityContainer(
            "Settings",
            hint: "Choose appearance, forecast layout, and weather animation preferences.",
            identifier: "settings"
        )
        .trackScreenView("Settings")
    }

    // MARK: - macOS two-column layout

#if os(macOS)
    @ViewBuilder
    private var macColumnsBody: some View {
        ScrollView {
            HStack(alignment: .top, spacing: 28) {
                VStack(alignment: .leading, spacing: 22) {
                    macLayoutGroup
                    macForecastHoursGroup
                    macUnitsGroup
                    macAnimationsGroup
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 22) {
                    macDisplayGroup
                    macSystemGroup
                    macAstronomyGroup
                    macRainGroup
                    macAppearanceGroup
                    macLanguageGroup
                    macNotificationsGroup
                    macProvidersGroup
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(24)
        }
    }

    private var macTabsBody: some View {
        TabView(selection: macTabSelection) {
            macTab {
                macLayoutGroup
                macForecastHoursGroup
                macMenuBarGroup
                macAstronomyGroup
                macRainGroup
                macLanguageGroup
            }
            .tabItem { Label("General".localized, systemImage: "gearshape") }
            .tag(MacSettingsTab.general)

            if units != nil {
                macTab { macUnitsGroup }
                    .tabItem { Label("Units".localized, systemImage: "ruler") }
                    .tag(MacSettingsTab.units)
            }

            if ForecastProviderRegistry.allowsChoosingProviders {
                macTab { macProvidersGroup }
                    .tabItem { Label("Providers".localized, systemImage: "cpu") }
                    .tag(MacSettingsTab.providers)
            }

            if FeatureFlags.severeWeatherAlerts {
                macTab { macNotificationsGroup }
                    .tabItem { Label("Alerts".localized, systemImage: "bell") }
                    .tag(MacSettingsTab.alerts)
            }

            macTab {
                macDisplayGroup
                macAppearanceGroup
                macSystemGroup
                macAnimationsGroup
            }
            .tabItem { Label("Appearance".localized, systemImage: "paintpalette") }
            .tag(MacSettingsTab.appearance)
        }
    }

    private var availableMacTabs: [MacSettingsTab] {
        MacSettingsTab.allCases.filter { tab in
            switch tab {
            case .general, .appearance: true
            case .units: units != nil
            case .providers: ForecastProviderRegistry.allowsChoosingProviders
            case .alerts: FeatureFlags.severeWeatherAlerts
            }
        }
    }

    private var macTabSelection: Binding<MacSettingsTab> {
        Binding(
            get: { availableMacTabs.contains(macSettingsTab) ? macSettingsTab : .general },
            set: { macSettingsTab = $0 }
        )
    }

    private func macTab<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
    }

    private var macMenuBarGroup: some View {
        macGroup(header: "Menu bar".localized, footer: "Wind and temperature for the place open in Ventus, one click away.".localized) {
            Toggle("Show Ventus in the menu bar".localized, isOn: $showsMenuBarExtra)
        }
    }

    private var macLayoutGroup: some View {
        macGroup(header: "Layout".localized, footer: "Choose the default presentation for forecasts on this device.".localized) {
            layoutPicker
        }
    }

    private var macForecastHoursGroup: some View {
        macGroup(header: "Forecast hours".localized, footer: "How many hours apart forecast columns and hour pickers are, across the app and other devices.".localized) {
            forecastHourStepControl
        }
    }

    @ViewBuilder
    private var macUnitsGroup: some View {
        if units != nil {
            macGroup(header: "Units".localized, footer: Self.unitsFooter) {
                unitPickers
            }
        }
    }

    private var macAnimationsGroup: some View {
        macGroup(header: "Animations".localized, footer: "The selected animation is used as the forecast background on this device.".localized) {
            weatherBackgroundPicker
        }
    }

    private var macDisplayGroup: some View {
        macGroup(header: "Display".localized, footer: "System follows this device's Light or Dark appearance setting.".localized) {
            appearanceModePicker
        }
    }

    private var macSystemGroup: some View {
        macGroup(header: "System".localized, footer: "Choose a comfortable reading size for Ventus. Semantic text still follows Dynamic Type.".localized) {
            readingSizeControl
        }
    }

    private var macAstronomyGroup: some View {
        macGroup(header: "Astronomy".localized, footer: "Show moon phases, illumination, moonrise, and moonset across forecasts.".localized) {
            moonPhasesToggle
        }
    }

    private var macRainGroup: some View {
        macGroup(header: "Rain".localized, footer: rainFooter) {
            rainControls
        }
    }

    private var macAppearanceGroup: some View {
        macGroup(header: "Appearance".localized, footer: "Themes change colors and font design without changing text sizes. System Default follows the current device appearance.".localized) {
            themePicker
        }
    }

    private var macLanguageGroup: some View {
        macGroup(header: "Language".localized, footer: "System follows the device's language. Choosing a language overrides it for Ventus only.".localized) {
            languagePicker
        }
    }

    @ViewBuilder
    private var macNotificationsGroup: some View {
        if FeatureFlags.severeWeatherAlerts {
            macGroup(header: "Notifications".localized, footer: "Get notified about heavy snow, extreme cold, or extreme heat forecast near your selected location, or set up your own push alerts for specific spots, models, and conditions.".localized) {
                notificationsControls
            }
        }
    }

    @ViewBuilder
    private var macProvidersGroup: some View {
        if ForecastProviderRegistry.allowsChoosingProviders {
            macGroup(header: "Forecast providers".localized, footer: Self.forecastProviderFooter) {
                forecastProviderToggles
            }
        }
    }

    private func macGroup<Content: View>(
        header: String,
        footer: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(header).font(.headline)
            GroupBox {
                content()
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Text(footer)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
#endif

    // MARK: - Shared section content

#if os(tvOS)
    /// tvOS does not present inline `Picker`s compactly: their focus treatment
    /// becomes a full-width, glassy band. Keep the settings overview as a
    /// concise list and push each set of choices onto its own focused screen.
    private var tvSettingsBody: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 30) {
                tvSettingsSection("Layout".localized) {
                    NavigationLink {
                        tvChoiceList(
                            title: "Forecast view".localized,
                            selection: $forecastViewMode,
                            options: ForecastViewMode.availableCases,
                            label: { $0.title.localized },
                            symbol: { $0.systemImage }
                        )
                    } label: {
                        tvSettingsRow(
                            title: "Forecast view".localized,
                            value: forecastViewMode.title.localized,
                            symbol: forecastViewMode.systemImage
                        )
                    }
                }

                tvSettingsSection("Forecast hours".localized) {
                    NavigationLink {
                        tvHourStepPicker
                    } label: {
                        tvSettingsRow(
                            title: "Forecast hour step".localized,
                            value: gridHourStep == 1 ? "Hourly".localized : "Every %lld hours".localized(formatArguments: [gridHourStep]),
                            symbol: "clock"
                        )
                    }
                }

                tvSettingsSection("Appearance".localized) {
                    NavigationLink {
                        tvChoiceList(title: "Weather background".localized, selection: $weatherBackgroundStyle, options: WeatherBackgroundStyle.allCases, label: { $0.title.localized }, symbol: { $0.systemImage })
                    } label: {
                        tvSettingsRow(title: "Weather background".localized, value: weatherBackgroundStyle.title.localized, symbol: weatherBackgroundStyle.systemImage)
                    }
                    NavigationLink {
                        tvChoiceList(title: "Display".localized, selection: $appAppearanceMode, options: AppAppearanceMode.allCases, label: { $0.title.localized }, symbol: { _ in "circle.lefthalf.filled" })
                    } label: {
                        tvSettingsRow(title: "Display".localized, value: appAppearanceMode.title.localized, symbol: "circle.lefthalf.filled")
                    }
                    NavigationLink {
                        tvChoiceList(title: "Theme".localized, selection: $theme, options: VentusTheme.allCases, label: { $0.title.localized }, symbol: { _ in "paintpalette" })
                    } label: {
                        tvSettingsRow(title: "Theme".localized, value: theme.title.localized, symbol: "paintpalette")
                    }
                }

                tvSettingsSection("System".localized) {
                    NavigationLink(value: SettingsDestination.readingSize) {
                        tvSettingsRow(
                            title: "Preferred reading size".localized,
                            value: preferredReadingSize.title.localized,
                            symbol: "textformat.size"
                        )
                    }
                }

                tvSettingsSection("Astronomy".localized) {
                    Button { moonPhasesEnabled.toggle() } label: {
                        tvSettingsRow(
                            title: "Moon phases".localized,
                            value: moonPhasesEnabled ? "On".localized : "Off".localized,
                            symbol: moonPhasesEnabled ? "moon.stars.fill" : "moon.zzz"
                        )
                    }
                    .buttonStyle(.plain)
                }

                tvSettingsSection("Language".localized) {
                    NavigationLink {
                        tvChoiceList(title: "Language".localized, selection: $appLanguage, options: AppLanguage.allCases, label: { $0.title(locale: locale) }, symbol: { _ in "globe" })
                    } label: {
                        tvSettingsRow(title: "Language".localized, value: appLanguage.title(locale: locale), symbol: "globe")
                    }
                }

                if ForecastProviderRegistry.allowsChoosingProviders {
                    tvSettingsSection("Forecast providers".localized) {
                        ForEach(ForecastProviderRegistry.options) { option in
                            Button {
                                toggleProvider(option.id)
                            } label: {
                                tvSettingsRow(
                                    title: option.name,
                                    value: enabledProviderIDs.contains(option.id) ? "On" : "Off",
                                    symbol: "server.rack"
                                )
                            }
                            .buttonStyle(.plain)
                            if option.showsAPIKeyField, enabledProviderIDs.contains(option.id) {
                                ForecastProviderAPIKeyField(option: option)
                                    .padding(.horizontal, 22)
                            }
                        }
                    }
                }

                if FeatureFlags.severeWeatherAlerts {
                    tvSettingsSection("Notifications".localized) {
                        Button {
                            notificationsEnabled.toggle()
                        } label: {
                            tvSettingsRow(
                                title: "Severe weather alerts".localized,
                                value: notificationsEnabled ? "On".localized : "Off".localized,
                                symbol: notificationsEnabled ? "bell.badge.fill" : "bell.slash"
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 104)
            .padding(.vertical, 54)
            .frame(maxWidth: 1_360, alignment: .leading)
        }
    }

    private func tvSettingsSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.secondary)
            VStack(spacing: 10) {
                content()
            }
        }
    }

    private func tvSettingsRow(title: String, value: String, symbol: String) -> some View {
        HStack(spacing: 18) {
            Image(systemName: symbol)
                .frame(width: 28)
                .font(.title3)
            Text(title)
                .font(.title3)
            Spacer(minLength: 20)
            Text(value)
                .font(.body)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 22)
        .frame(height: 68)
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func tvChoiceList<Option: Identifiable & Hashable>(
        title: String,
        selection: Binding<Option>,
        options: [Option],
        label: @escaping (Option) -> String,
        symbol: @escaping (Option) -> String
    ) -> some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(options) { option in
                    Button {
                        selection.wrappedValue = option
                        dismiss()
                    } label: {
                        HStack(spacing: 18) {
                            Image(systemName: symbol(option)).frame(width: 28)
                            Text(label(option)).font(.title3)
                            Spacer()
                            if selection.wrappedValue == option {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.tint)
                            }
                        }
                        .padding(.horizontal, 22)
                        .frame(height: 68)
                        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(48)
            .frame(maxWidth: 900)
        }
        .navigationTitle(title)
    }

    private var tvHourStepPicker: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(Array(GridHourStepStore.range), id: \.self) { step in
                    Button {
                        gridHourStep = step
                        dismiss()
                    } label: {
                        HStack {
                            Text(step == 1 ? "Hourly".localized : "Every %lld hours".localized(formatArguments: [step]))
                                .font(.title3)
                            Spacer()
                            if gridHourStep == step {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint)
                            }
                        }
                        .padding(.horizontal, 22)
                        .frame(height: 68)
                        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(48)
            .frame(maxWidth: 900)
        }
        .navigationTitle("Forecast hour step".localized)
    }

    private var tvReadingSizeScreen: some View {
        ScrollView {
            readingSizeControl
                .padding(48)
                .frame(maxWidth: 700)
        }
        .navigationTitle("Preferred reading size".localized)
    }
#endif

    private var layoutPicker: some View {
        Picker("Forecast view".localized, selection: $forecastViewMode) {
            ForEach(ForecastViewMode.availableCases) { mode in
                Label(mode.title.localized, systemImage: mode.systemImage)
                    .tag(mode)
            }
        }
        .pickerStyle(.inline)
    }

    private static var unitsFooter: String {
        [
            "Units are used across the forecast, graphs and widgets.".localized,
            "Wind arrows point where the wind is going. Letters and degrees say where it comes from.".localized
        ].joined(separator: " ")
    }

    private func unitBinding<Value>(_ keyPath: KeyPath<ForecastUnitPreferences, Value>, _ update: @escaping (ForecastUnitPreferences, Value) -> ForecastUnitPreferences) -> Binding<Value>? {
        guard let units else { return nil }
        return Binding(
            get: { units.wrappedValue[keyPath: keyPath] },
            set: { units.wrappedValue = update(units.wrappedValue, $0) }
        )
    }

    @ViewBuilder
    private var unitPickers: some View {
        if let wind = unitBinding(\.windSpeedUnit, { $0.with(windSpeedUnit: $1) }) {
            Picker("Wind speed".localized, selection: wind) {
                ForEach(WindSpeedUnit.allCases) { Text(verbatim: $0.label).tag($0) }
            }
        }
        Picker("Wind direction".localized, selection: $windDirectionStyle) {
            ForEach(WindDirectionDisplayMode.allCases) { Text(verbatim: $0.title).tag($0) }
        }
        if let temperature = unitBinding(\.temperatureUnit, { $0.with(temperatureUnit: $1) }) {
            Picker("Temperature".localized, selection: temperature) {
                ForEach(TemperatureUnit.allCases) { Text(verbatim: $0.label).tag($0) }
            }
        }
        if let pressure = unitBinding(\.pressureUnit, { $0.with(pressureUnit: $1) }) {
            Picker("Pressure".localized, selection: pressure) {
                ForEach(PressureUnit.allCases) { Text(verbatim: $0.label).tag($0) }
            }
        }
        if let rain = unitBinding(\.precipitationUnit, { $0.with(precipitationUnit: $1) }) {
            Picker("Rain".localized, selection: rain) {
                ForEach(PrecipitationUnit.allCases) { Text(verbatim: $0.label).tag($0) }
            }
        }
        if let waves = unitBinding(\.waveHeightUnit, { $0.with(waveHeightUnit: $1) }) {
            Picker("Waves".localized, selection: waves) {
                ForEach(WaveHeightUnit.allCases) { Text(verbatim: $0.label).tag($0) }
            }
        }
        if let units {
            let deviceUnits = DeviceForecastPreferenceProvider().forecastUnitPreferences
            Button("Reset to defaults".localized, systemImage: "arrow.counterclockwise") {
                units.wrappedValue = deviceUnits
                windDirectionStyle = .arrow
            }
            .disabled(units.wrappedValue == deviceUnits && windDirectionStyle == .arrow)
        }
    }

    private var unitsSection: some View {
        Section {
            unitPickers
        } header: {
            Text("Units".localized)
        } footer: {
            Text(Self.unitsFooter)
        }
    }

    private var layoutSection: some View {
        Section {
            layoutPicker
        } header: {
            Text("Layout".localized)
        } footer: {
            Text("Choose the default presentation for forecasts on this device.".localized)
        }
    }

#if !os(watchOS)
    private var forecastHourStepControl: some View {
#if os(tvOS)
        Picker("Forecast hour step".localized, selection: $gridHourStep) {
            ForEach(Array(GridHourStepStore.range), id: \.self) { step in
                Text("\(step)").tag(step)
            }
        }
#else
        Stepper(value: $gridHourStep, in: GridHourStepStore.range) {
            Text(gridHourStep == 1 ? "Hourly".localized : "Every %lld hours".localized(formatArguments: [gridHourStep]))
                .foregroundStyle(.secondary)
                .accessibilityLabel("Forecast hour step".localized)
            }
#endif
    }

    private var forecastHoursSection: some View {
        Section {
            forecastHourStepControl
        } header: {
            Text("Forecast hours".localized)
        } footer: {
            Text("How many hours apart forecast columns and hour pickers are, across the app and other devices.".localized)
        }
    }
#endif

    private var weatherBackgroundPicker: some View {
        Picker("Weather background".localized, selection: $weatherBackgroundStyle) {
            ForEach(WeatherBackgroundStyle.allCases) { style in
                Label(style.title.localized, systemImage: style.systemImage)
                    .tag(style)
            }
        }
        .pickerStyle(.inline)
    }

    private var animationsSection: some View {
        Section {
            weatherBackgroundPicker
        } header: {
            Text("Animations".localized)
        } footer: {
            Text("The selected animation is used as the forecast background on this device.".localized)
        }
    }

    private var appearanceModePicker: some View {
        Picker("Appearance".localized, selection: $appAppearanceMode) {
            ForEach(AppAppearanceMode.allCases) { mode in
                Label(mode.title.localized, systemImage: mode.systemImage)
                    .tag(mode)
            }
        }
        .pickerStyle(.inline)
    }

    private var displaySection: some View {
        Section {
            appearanceModePicker
        } header: {
            Text("Display".localized)
        } footer: {
            Text("System follows this device's Light or Dark appearance setting.".localized)
        }
    }

    private var systemSection: some View {
        Section {
            useDeviceTextSizeToggle
#if !os(tvOS) && !os(watchOS)
                .listRowSeparator(.visible)
#endif
            if !usesDeviceTextSize {
                Text("Preferred reading size".localized)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
#if !os(tvOS) && !os(watchOS)
                    .listRowSeparator(.hidden)
#endif
                readingSizeButtons
#if !os(tvOS) && !os(watchOS)
                    .listRowSeparator(.hidden)
#endif
                readingSizeExample
            }
        } header: {
            Text("System".localized)
        } footer: {
            Text("Choose a comfortable reading size for Ventus. Semantic text still follows Dynamic Type.".localized)
        }
    }

    private var readingSizeControl: some View {
        VStack(alignment: .leading, spacing: 12) {
            useDeviceTextSizeToggle
            if !usesDeviceTextSize {
                Text("Preferred reading size".localized)
                    .lineLimit(1)
                readingSizeButtons
                readingSizeExample
            }
        }
    }

    private var readingSizeButtons: some View {
        HStack(spacing: 14) {
            Spacer()
            Button {
                preferredReadingSize = preferredReadingSize.adjusted(by: -1)
            } label: {
                Image(systemName: "minus").frame(width: 28, height: 28)
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)
            .disabled(!preferredReadingSize.canDecrease)
            .accessibilityLabel("Decrease text size".localized)

            Text(preferredReadingSize.title.localized)
                .font(.subheadline.weight(.semibold))
                .frame(minWidth: 68)

            Button {
                preferredReadingSize = preferredReadingSize.adjusted(by: 1)
            } label: {
                Image(systemName: "plus").frame(width: 28, height: 28)
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)
            .disabled(!preferredReadingSize.canIncrease)
            .accessibilityLabel("Increase text size".localized)
        }
    }

    private var readingSizeExample: some View {
        Text("Example forecast text: wind 12 knots, rain 1 mm, temperature 18°.")
            .font(.body)
            .preferredReadingSize(preferredReadingSize)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel("Reading-size example".localized)
    }

    private var readingSizeScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                Text("Preferred reading size".localized)
                    .font(.title2.weight(.semibold))

                useDeviceTextSizeToggle

                if !usesDeviceTextSize {
                    Text("Example forecast text: wind 12 knots, rain 1 mm, temperature 18°.")
                        .font(.body)
                        .preferredReadingSize(preferredReadingSize)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel("Reading-size example".localized)

                    HStack(spacing: 24) {
                        Button {
                            preferredReadingSize = preferredReadingSize.adjusted(by: -1)
                        } label: {
                            Image(systemName: "minus")
                                .frame(width: 44, height: 44)
                        }
                        .buttonStyle(.bordered)
                        .disabled(!preferredReadingSize.canDecrease)
                        .accessibilityLabel("Decrease text size".localized)

                        Text(preferredReadingSize.title.localized)
                            .font(.headline)
                            .frame(minWidth: 84)

                        Button {
                            preferredReadingSize = preferredReadingSize.adjusted(by: 1)
                        } label: {
                            Image(systemName: "plus")
                                .frame(width: 44, height: 44)
                        }
                        .buttonStyle(.bordered)
                        .disabled(!preferredReadingSize.canIncrease)
                        .accessibilityLabel("Increase text size".localized)
                    }
                    .frame(maxWidth: .infinity)
                }

            }
            .padding()
            .frame(maxWidth: 560, alignment: .leading)
        }
        .navigationTitle("Reading size".localized)
    }

    private var useDeviceTextSizeToggle: some View {
        Toggle("Use device text size".localized, isOn: Binding(
            get: { preferredReadingSize == .system },
            set: { useDeviceSize in
                preferredReadingSize = useDeviceSize ? .system : .standard
            }
        ))
    }

    private var usesDeviceTextSize: Bool {
        preferredReadingSize == .system
    }

    private var moonPhasesToggle: some View {
        Toggle("Moon phases".localized, isOn: $moonPhasesEnabled)
    }

    private var rainFooter: String {
        "Rain model agreement is the share of the selected models that forecast at least 0.1 mm in that hour. It isn't an official chance of rain. The median ignores rain that only one or two models forecast; the average counts every model the same. ≤ marks rain that only some models forecast.".localized
    }

    @ViewBuilder
    private var rainControls: some View {
        Toggle("Show rain model agreement".localized, isOn: $showsRainAgreement)
        Picker("Rain in Ventus Mix".localized, selection: $precipitationMixMode) {
            ForEach(PrecipitationMixMode.allCases) { mode in
                Text(mode.title.localized).tag(mode)
            }
        }
    }

    private var rainSection: some View {
        Section {
            rainControls
#if !os(tvOS)
            VentusGuideButton(.rain, title: "How Ventus shows rain".localized)
#endif
        } header: {
            Text("Rain".localized)
        } footer: {
            Text(rainFooter)
        }
    }

    private var astronomySection: some View {
        Section {
            moonPhasesToggle
        } header: {
            Text("Astronomy".localized)
        } footer: {
            Text("Show moon phases, illumination, moonrise, and moonset across forecasts.".localized)
        }
    }

    private var themePicker: some View {
        Picker("Theme".localized, selection: $theme) {
            ForEach(VentusTheme.allCases) { theme in
                Label(theme.title.localized, systemImage: "paintpalette")
                    .tag(theme)
            }
        }
        .pickerStyle(.inline)
    }

    private var appearanceSection: some View {
        Section {
            themePicker
        } header: {
            Text("Appearance".localized)
        } footer: {
            Text("Themes change colors and font design without changing text sizes. System Default follows the current device appearance.".localized)
        }
    }

    private var languagePicker: some View {
        Picker("Language".localized, selection: $appLanguage) {
            ForEach(AppLanguage.allCases) { language in
                Text(language.title(locale: locale)).tag(language)
            }
        }
        .pickerStyle(.inline)
    }

    private var languageSection: some View {
        Section {
            languagePicker
        } header: {
            Text("Language".localized)
        } footer: {
            Text("System follows the device's language. Choosing a language overrides it for Ventus only.".localized)
        }
    }

    @ViewBuilder
    private var notificationsControls: some View {
        Toggle("Severe weather alerts".localized, isOn: $notificationsEnabled)
#if !os(watchOS)
        if FeatureFlags.forecastAlerts {
            NavigationLink {
                ForecastAlertsListView(environment: environment)
            } label: {
                Label("Forecast Alerts".localized, systemImage: "bell.badge")
            }
        }
#endif
    }

    private static var forecastProviderFooter: String {
#if DEBUG
        "Turn off a provider to leave its models out of Forecast models and the forecast. At least one stays on. Debug build: development providers are listed here too; Release, TestFlight and App Store builds never include them."
#else
        "Turn off a provider to leave its models out of Forecast models and the forecast. At least one stays on."
#endif
    }

    static func providerRowID(_ id: String) -> String { "provider.\(id)" }

    private func enableFocusedProvider() {
        guard let id = focusedProviderID else { return }
        ForecastProviderRegistry.setEnabled(id, true)
        enabledProviderIDs = ForecastProviderRegistry.toggledOnIDs()
    }

    private func toggleProvider(_ id: String) {
        ForecastProviderRegistry.setEnabled(id, !enabledProviderIDs.contains(id))
        enabledProviderIDs = ForecastProviderRegistry.toggledOnIDs()
    }

    private var forecastProviderToggles: some View {
        ForEach(ForecastProviderRegistry.options) { option in
            Toggle(isOn: Binding(
                get: { enabledProviderIDs.contains(option.id) },
                set: { _ in toggleProvider(option.id) }
            )) {
                Text(verbatim: option.name)
            }
            .id(Self.providerRowID(option.id))
            .disabled(enabledProviderIDs.contains(option.id) && !ForecastProviderRegistry.canDisable(option.id))
            if option.showsAPIKeyField, enabledProviderIDs.contains(option.id) {
                ForecastProviderAPIKeyField(option: option)
            }
        }
    }

    private var forecastProviderSection: some View {
        Section {
            forecastProviderToggles
        } header: {
            Text(verbatim: "Forecast providers".localized)
        } footer: {
            Text(verbatim: Self.forecastProviderFooter)
        }
    }

    private var notificationsSection: some View {
        Section {
            notificationsControls
        } header: {
            Text("Notifications".localized)
        } footer: {
            Text("Get notified about heavy snow, extreme cold, or extreme heat forecast near your selected location, or set up your own push alerts for specific spots, models, and conditions.".localized)
        }
    }
}

#if os(watchOS)
#Preview("watchos") {
    SettingsView(
        weatherBackgroundStyle: .constant(.lottieAdriana),
        forecastViewMode: .constant(.dashboard),
        theme: .constant(.system),
        appLanguage: .constant(.system),
        appAppearanceMode: .constant(.system),
        preferredReadingSize: .constant(.standard),
        environment: .preview
    )
}
#else
#Preview {
    SettingsView(
        weatherBackgroundStyle: .constant(.lottieAdriana),
        forecastViewMode: .constant(.dashboard),
        theme: .constant(.system),
        appLanguage: .constant(.system),
        appAppearanceMode: .constant(.system),
        preferredReadingSize: .constant(.standard),
        gridHourStep: .constant(1),
        environment: .preview
    )
}
#endif

#if os(macOS)
enum MacSettingsTab: String, CaseIterable, Hashable {
    case general
    case units
    case providers
    case alerts
    case appearance

    static let storageKey = "mac.settings.tab"
}
#endif
