#if !os(watchOS)
import CoreLocation
@preconcurrency import MapKit
import SwiftUI
#if os(macOS)
import AppKit
#endif

@MainActor
public struct ForecastDashboardView: View {
    private enum DashboardSheet: String, Identifiable, Equatable {
        case spotPicker
        case modelPicker
        case forecastMap
        case weatherBackgroundSettings
        case tutorial
        case guide
        case help
        case about

        var id: String { rawValue }
    }

    private let environment: AppEnvironment
    private let analytics: AnalyticsLogging
    private let usesPreviewForecast: Bool
#if !os(macOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
#if os(iOS)
    @Environment(\.verticalSizeClass) private var verticalSizeClass
#endif
#endif
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var deviceDynamicTypeSize
    @State private var selectedSpotID: String
    @State private var selectedCoordinate: SelectedForecastCoordinate?
    @StateObject private var viewModel: ForecastDashboardViewModel
    @State private var windDirectionDisplayMode: WindDirectionDisplayMode = .arrow
    @State private var gridHourStep: Int
    @State private var activeSheet: DashboardSheet?
    @State private var settingsProviderID: String?
    @AppStorage("ventus.tutorial.automaticallyShows") private var automaticallyShowsTutorial = true
    @State private var showsInitialTutorial = false
    @State private var content: ForecastViewMode
    @State private var weatherBackgroundStyle: WeatherBackgroundStyle
    @State private var theme: VentusTheme
    @State private var appLanguage: AppLanguage
    @State private var appAppearanceMode: AppAppearanceMode
    @State private var preferredReadingSize: PreferredReadingSize
    @State private var showsDashboardModelComparison = false
    @State private var showsLocationTitle = false
    @State private var cachedSnapshot: SharedForecastSnapshot?
    @State private var forecastLoadTask: Task<Void, Never>?
    @StateObject private var networkConnection: NetworkConnectionMonitor
#if os(tvOS)
    @Namespace private var tvDashboardFocus
    @State private var showsTVMenu = false
#endif
#if os(macOS)
    /// What the Mac window shows: one of the forecast views, or the map (#578).
    @State private var macSection: MacForecastSection
    @AppStorage("mac.inspector.isPresented") private var isMacInspectorPresented = true
    @State private var macSidebarVisibility: NavigationSplitViewVisibility = .all
    @Environment(\.openSettings) private var openSettingsWindow
#endif

    public init(
        initialViewMode: ForecastViewMode? = nil,
        initialWeatherBackgroundStyle: WeatherBackgroundStyle? = nil,
        previewForecast: SpotForecast? = nil,
        previewModelForecasts: [SpotForecast] = [],
        environment: AppEnvironment
    ) {
        self.environment = environment
        self.analytics = environment.analytics
        usesPreviewForecast = previewForecast != nil
        let initialSpotID = previewForecast?.identifier ?? ForecastPlaceLoader.knownSpotID(
            environment.selectedSpotStore.load(),
            savedLocations: environment.savedMapLocationStore.load()
        )
        _selectedSpotID = State(initialValue: initialSpotID)
        _selectedCoordinate = State(initialValue: previewForecast == nil ? environment.selectedSpotStore.selectedCoordinate : nil)
        _weatherBackgroundStyle = State(
            initialValue: initialWeatherBackgroundStyle ?? environment.weatherBackgroundStyleStore.load()
        )
        _theme = State(initialValue: environment.ventusThemeStore.load())
        let initialContent = initialViewMode ?? environment.forecastViewModeStore.load()
        _content = State(initialValue: initialContent)
#if os(macOS)
        _macSection = State(initialValue: MacForecastSection(initialContent))
#endif
        _gridHourStep = State(initialValue: environment.gridHourStepStore.load())
        _appLanguage = State(initialValue: environment.appLanguageStore.load())
        _appAppearanceMode = State(initialValue: environment.appAppearanceModeStore.load())
        _preferredReadingSize = State(initialValue: environment.preferredReadingSizeStore.load())
        let cachedSnapshot = environment.sharedForecastSnapshotStore.load()
        let viewModel = ForecastDashboardViewModel(environment: environment)
        let restoredCurrentForecast: Bool
        if let previewForecast {
            viewModel.usePreviewForecast(previewForecast, spotID: initialSpotID, modelForecasts: previewModelForecasts)
            restoredCurrentForecast = true
        } else {
            restoredCurrentForecast = viewModel.restoreCachedForecast()
        }
        // A previous-day forecast must never be presented as current data. A
        // same-day widget snapshot remains a lightweight fallback while its
        // complete cache is restored or the network request is in flight.
        let hasCurrentSnapshot = cachedSnapshot.map {
            Calendar.autoupdatingCurrent.isDateInToday($0.date)
        } ?? false
        _cachedSnapshot = State(initialValue: restoredCurrentForecast || hasCurrentSnapshot ? cachedSnapshot : nil)
        _viewModel = StateObject(wrappedValue: viewModel)
        _networkConnection = StateObject(wrappedValue: NetworkConnectionMonitor())
        _showsDashboardModelComparison = State(initialValue: false)
    }

    private var forecast: SpotForecast? { get { viewModel.forecast } nonmutating set { viewModel.forecast = newValue } }
    private var coordinateLocationName: String? { get { viewModel.coordinateLocationName } nonmutating set { viewModel.coordinateLocationName = newValue } }
    private var lastUpdatedAt: Date? { viewModel.lastUpdatedAt }
    private var errorMessage: String? { get { viewModel.errorMessage } nonmutating set { viewModel.errorMessage = newValue } }
    private var isLoading: Bool { get { viewModel.isLoading } nonmutating set { viewModel.isLoading = newValue } }
    private var selectedHour: String? { get { viewModel.selectedHour } nonmutating set { viewModel.selectedHour = newValue } }
    private var selectedModelIDs: [String] { get { viewModel.selectedModelIDs } nonmutating set { viewModel.selectedModelIDs = newValue } }
    private var usableModelIDs: [String] { get { viewModel.usableModelIDs } nonmutating set { viewModel.usableModelIDs = newValue } }
    private var displayedForecastSpotID: String? { get { viewModel.displayedForecastSpotID } nonmutating set { viewModel.displayedForecastSpotID = newValue } }
    private var modelReloadTarget: ForecastModelReloadTarget {
        ForecastModelReloadTarget.target(
            displayedSpotID: displayedForecastSpotID,
            selectedSpotID: selectedSpotID,
            selectedCoordinate: selectedCoordinate
        )
    }
    private var modelIDsBySpot: [String: [String]] { get { viewModel.modelIDsBySpot } nonmutating set { viewModel.modelIDsBySpot = newValue } }
    private var selectedModelIDsBySpot: [String: [String]] { get { viewModel.selectedModelIDsBySpot } nonmutating set { viewModel.selectedModelIDsBySpot = newValue } }
    private var modelNamesByID: [String: String] { get { viewModel.modelNamesByID } nonmutating set { viewModel.modelNamesByID = newValue } }
    private var displayedModelForecasts: [SpotForecast] { get { viewModel.displayedModelForecasts } nonmutating set { viewModel.displayedModelForecasts = newValue } }
    private var savedMapLocations: [SavedMapLocation] { get { viewModel.savedMapLocations } nonmutating set { viewModel.savedMapLocations = newValue } }
    private var severeWeatherAlert: ForecastSevereWeatherAlert? { viewModel.severeWeatherAlert }

    private var selectedHourBinding: Binding<String?> {
        Binding(get: { viewModel.selectedHour }, set: { viewModel.selectedHour = $0 })
    }

    private var usesWideLayout: Bool {
#if os(macOS) || os(tvOS)
        true
#else
        horizontalSizeClass == .regular
#endif
    }

    private var unitPreferencesBinding: Binding<ForecastUnitPreferences> {
        Binding(
            get: {
                ForecastUnitPreferences(
                    temperatureUnit: viewModel.temperatureUnit,
                    windSpeedUnit: viewModel.windSpeedUnit,
                    waveHeightUnit: viewModel.waveHeightUnit,
                    pressureUnit: viewModel.pressureUnit,
                    precipitationUnit: viewModel.precipitationUnit,
                    freezingLevelUnit: viewModel.freezingLevelUnit
                )
            },
            set: { units in
                if viewModel.temperatureUnit != units.temperatureUnit { viewModel.temperatureUnit = units.temperatureUnit }
                if viewModel.windSpeedUnit != units.windSpeedUnit { viewModel.windSpeedUnit = units.windSpeedUnit }
                if viewModel.waveHeightUnit != units.waveHeightUnit { viewModel.waveHeightUnit = units.waveHeightUnit }
                if viewModel.pressureUnit != units.pressureUnit { viewModel.pressureUnit = units.pressureUnit }
                if viewModel.precipitationUnit != units.precipitationUnit { viewModel.precipitationUnit = units.precipitationUnit }
                if viewModel.freezingLevelUnit != units.freezingLevelUnit { viewModel.freezingLevelUnit = units.freezingLevelUnit }
            }
        )
    }

    private func sheetBinding(_ sheet: DashboardSheet) -> Binding<Bool> {
        Binding(
            get: { activeSheet == sheet },
            set: { isPresented in
                if isPresented {
                    activeSheet = sheet
                } else if activeSheet == sheet {
                    activeSheet = nil
                }
            }
        )
    }

    private var accountMenu: some View {
        DashboardAccountMenu(
            isShowingGrid: content == .grid,
            isShowingGraph: content == .graph,
            isShowingOverview: content == .overview,
            showsOverviewOption: ForecastViewMode.overview.isAvailable,
            onShowDashboard: { setContent(.dashboard) },
            onShowGrid: { setContent(.grid) },
            onShowGraph: { setContent(.graph) },
            onShowOverview: { setContent(.overview) },
            onShowSettings: { openSettings() },
            onShowTutorial: { activeSheet = .tutorial },
            onShowGuide: { activeSheet = .guide },
            onShowHelp: { activeSheet = .help },
            onShowAbout: { activeSheet = .about }
        )
    }

#if os(tvOS)
    private var tvMenu: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    tvMenuButton("Dashboard", symbol: "rectangle.3.group") { setContent(.dashboard) }
                    tvMenuButton("Grid", symbol: "tablecells") { setContent(.grid) }
                    tvMenuButton("Graph", symbol: "chart.xyaxis.line") { setContent(.graph) }
                    tvMenuButton("Overview", symbol: "square.grid.2x2") { setContent(.overview) }
                    tvMenuButton("Models", symbol: "cpu") { presentTVMenuSheet(.modelPicker) }

                    Divider()

                    tvMenuButton("Settings", symbol: "gearshape") { settingsProviderID = nil; presentTVMenuSheet(.weatherBackgroundSettings) }
                    tvMenuButton("Tutorial", symbol: "graduationcap") { presentTVMenuSheet(.tutorial) }
                    tvMenuButton("Guide", symbol: "book") { presentTVMenuSheet(.guide) }
                    tvMenuButton("Help", symbol: "questionmark.circle") { presentTVMenuSheet(.help) }
                    tvMenuButton("About", symbol: "info.circle") { presentTVMenuSheet(.about) }
                }
                .frame(maxWidth: 700, alignment: .leading)
                .padding(48)
            }
            .navigationTitle("Menu")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(action: { showsTVMenu = false }) {
                        Image(systemName: "xmark")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close menu")
                }
            }
        }
    }

    private func tvMenuButton(
        _ title: String,
        symbol: String,
        role: ButtonRole? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(role: role) {
            showsTVMenu = false
            action()
        } label: {
            Label(title, systemImage: symbol)
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func presentTVMenuSheet(_ sheet: DashboardSheet) {
        showsTVMenu = false
        DispatchQueue.main.async {
            activeSheet = sheet
        }
    }
#endif

    private func openSettings(providerID: String? = nil) {
#if os(macOS)
        // The Mac app has a Settings window (⌘,) instead of the sheet (#578).
        if providerID != nil {
            UserDefaults.standard.set(MacSettingsTab.providers.rawValue, forKey: MacSettingsTab.storageKey)
        }
        openSettingsWindow()
#else
        settingsProviderID = providerID
        guard activeSheet != nil else {
            activeSheet = .weatherBackgroundSettings
            return
        }
        activeSheet = nil
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            activeSheet = .weatherBackgroundSettings
        }
#endif
    }

#if os(macOS)
    /// Reads back what the Settings window saved, so this window follows it.
    private func reloadSettingsFromStores() {
        weatherBackgroundStyle = environment.weatherBackgroundStyleStore.load()
        theme = environment.ventusThemeStore.load()
        appLanguage = environment.appLanguageStore.load()
        appAppearanceMode = environment.appAppearanceModeStore.load()
        preferredReadingSize = environment.preferredReadingSizeStore.load()
        gridHourStep = environment.gridHourStepStore.load()
        viewModel.applyPersistedUnitPreferences()
        let mode = environment.forecastViewModeStore.load()
        if mode != content { setContent(mode) }
    }
#endif

    private func setContent(_ mode: ForecastViewMode) {
        content = mode
        analytics.log(.viewModeChanged(mode.rawValue))
    }

    public var body: some View {
        rootContent
#if !os(watchOS)
            .overlay {
                if !usesPreviewForecast { RemoteNoticesView(environment: environment) }
            }
#endif
            .modifier(VentusThemeModifier(theme: theme))
            .onReceive(NotificationCenter.default.publisher(for: NSLocale.currentLocaleDidChangeNotification)) { _ in
                SharedForecastSnapshotStore.reloadWidgets()
            }
            .preferredReadingSize(preferredReadingSize)
            .appLanguage(appLanguage)
            .appAppearance(appAppearanceMode)
            .id(appLanguage)
            .environment(\.appEnvironment, environment)
            .forecastAccessibilityContainer(
                "Ventus forecast dashboard",
                hint: "Choose a location, forecast hour, view mode, or settings.",
                identifier: "forecast.dashboard"
            )
#if !os(watchOS)
            .launchIntro(onFinish: presentInitialTutorialIfNeeded)
#endif
    }

    @ViewBuilder
    private var rootContent: some View {
#if os(macOS)
        NavigationSplitView(columnVisibility: $macSidebarVisibility) {
            macSidebar
        } detail: {
            dashboardStack
        }
        .focusedSceneValue(\.macForecastActions, macActions)
        .onReceive(NotificationCenter.default.publisher(for: .ventusSettingsDidChange)) { _ in
            reloadSettingsFromStores()
        }
        .onChange(of: content) { _, mode in
            if macSection != .map { macSection = MacForecastSection(mode) }
        }
#else
        dashboardStack
#endif
    }

    private var dashboardStack: some View {
        NavigationStack {
            Group {
                if showsMacMap {
                    macMap
                } else if let forecast {
                    Group {
                        if content == .grid {
                            forecastGridContent(for: forecast)
                        } else if content == .graph {
                            ForecastGraphView(
                                forecast: forecast,
                                selectedHour: selectedHourBinding,
                                coordinateLocationName: coordinateLocationName,
                                windSpeedUnit: $viewModel.windSpeedUnit,
                                waveHeightUnit: $viewModel.waveHeightUnit,
                                temperatureUnit: $viewModel.temperatureUnit,
                                pressureUnit: $viewModel.pressureUnit,
                                precipitationUnit: $viewModel.precipitationUnit,
                                windColors: [],
                                temperatureColors: [],
                                hourStep: gridHourStep,
                                showsLocationHeader: !usesGlobalLocationHeader,
                                onSelectLocation: { activeSheet = .spotPicker },
                                onShowMap: { activeSheet = .forecastMap }
                            )
                        } else if content == .overview {
                            overviewContent(for: forecast)
                        } else {
                            forecastContent(for: forecast)
                        }
                    }
                } else if let cachedSnapshot {
                    ForecastCachedSnapshotView(snapshot: cachedSnapshot, viewMode: content)
                } else if isLoading {
                    ProgressView("Loading forecast…")
                } else if let errorMessage {
                    unavailableForecastContent(errorMessage: errorMessage)
                } else {
                    ContentUnavailableView("Forecast unavailable", systemImage: "cloud.sun")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if forecast != nil {
                    ForecastProviderLogos(modelIDs: displayedModelForecasts.compactMap(\.model))
                }
            }
            .safeAreaInset(edge: .top) {
                VStack(spacing: 0) {
                    if let severeWeatherAlert {
                        Label(severeWeatherAlert.title, systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal)
                            .padding(.vertical, 8)
                            .background(.red.gradient)
                            .accessibilityLabel(severeWeatherAlert.title + ". " + severeWeatherAlert.body)
                    }
                    if usesGlobalLocationHeader, !isCompactHeight, let forecast {
                        locationContextHeader(for: forecast)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    forecastLoadStatusBanner
                }
                .animation(.snappy, value: isCompactHeight)
            }
            .background {
                if let forecast {
                    if content == .graph {
                        Group {
                            if theme.usesMaterial {
                                Rectangle().fill(.ultraThinMaterial)
                            } else {
                                theme.backgroundColor(for: colorScheme)
                            }
                        }
                        .ignoresSafeArea()
                    } else {
                        weatherBackground(for: forecast)
                    }
                }
            }
            .navigationTitle(navigationTitleText)
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .onChange(of: content) { _, _ in
                showsLocationTitle = false
            }
            .toolbar {
#if os(macOS)
                // Views, Settings, Guide, Tutorial, Help and About live in the
                // sidebar and the menu bar on the Mac (#578).
                if let forecast {
                    ToolbarItem(placement: .principal) {
                        MacHourStepper(forecast: forecast, selectedHour: selectedHourBinding, hourStep: gridHourStep)
                    }
                }
#elseif os(tvOS)
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showsTVMenu = true
                    } label: {
                        Image(systemName: "line.3.horizontal")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Menu")
                }
#else
                ToolbarItem(placement: .topBarLeading) {
                    accountMenu
                }
#endif
#if os(iOS)
                if isCompactHeight, let forecast {
                    ToolbarItem(placement: .principal) {
                        inlineLocationHeader(for: forecast)
                    }
                    .sharedBackgroundVisibility(.hidden)
                }
#endif
                ToolbarItem(placement: .primaryAction) {
                    HStack {
#if os(tvOS)
                        Button {
                            if isLoading {
                                cancelForecastLoad()
                            } else {
                                startForecastRefresh()
                            }
                        } label: {
                            Image(systemName: isLoading ? "xmark" : "arrow.clockwise")
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(isLoading ? "Stop loading forecast" : "Refresh forecast")
#else
                        if isLoading {
                            Button("Stop", systemImage: "xmark") { cancelForecastLoad() }
                        } else {
                            Button("Refresh", systemImage: "arrow.clockwise") { startForecastRefresh() }
                        }
#endif
                        if content == .dashboard, displayedModelForecasts.count > 1 {
#if os(tvOS)
                            Button {
                                showsDashboardModelComparison.toggle()
                            } label: {
                                Image(systemName: "square.stack.3d.up")
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Compare models")
                            .opacity(showsDashboardModelComparison ? 1 : 0.6)
#else
                            Button("Compare models", systemImage: "square.stack.3d.up") {
                                showsDashboardModelComparison.toggle()
                            }
                            .tint(showsDashboardModelComparison ? .accentColor : .secondary)
#endif
                        }
#if !os(tvOS)
                        Button("Forecast models", systemImage: "cpu") { activeSheet = .modelPicker }
#if os(macOS)
                        Button("Search places", systemImage: "magnifyingglass") { activeSheet = .spotPicker }
                            .help("Search places (⌘F)".localized)
                        Button(
                            isMacInspectorPresented ? "Hide Inspector".localized : "Show Inspector".localized,
                            systemImage: "sidebar.trailing"
                        ) {
                            isMacInspectorPresented.toggle()
                        }
                        .help("Show or hide the hour details (⌥⌘I)".localized)
                        .disabled(forecast == nil)
#else
                        VentusGuideButton(VentusGuideChapter(viewMode: content))
                            .labelStyle(.iconOnly)
#endif
#endif
                    }
                }
            }
            .task {
                guard !usesPreviewForecast else { return }
                startInitialForecastLoad()
            }
            .onChange(of: networkConnection.isDisconnected) { _, isDisconnected in
                guard isDisconnected, isLoading else { return }
                presentOfflineForecast()
            }
            .onChange(of: selectedSpotID) { _, spotID in environment.selectedSpotStore.save(spotID) }
            .onChange(of: content) { _, mode in environment.forecastViewModeStore.save(mode) }
#if os(macOS)
            .inspector(isPresented: macInspectorBinding) {
                macInspector
                    .inspectorColumnWidth(min: 240, ideal: 280, max: 380)
            }
#endif
#if os(tvOS)
            .sheet(isPresented: $showsTVMenu) {
                tvMenu
                    .presentationSizing(.page)
            }
#endif
            .sheet(isPresented: sheetBinding(.spotPicker), onDismiss: {
                refreshSavedMapLocations()
            }) {
                LocationPicker(
                    environment: environment,
                    onSpotIDSelected: { spotID in
                        activeSheet = nil
                        startForecastLoad { await selectSpot(spotID) }
                    },
                    onCoordinateSelected: { coordinate, locationName in
                        activeSheet = nil
                        startForecastLoad { await loadForecast(coordinate: coordinate, locationName: locationName) }
                    }
                )
#if os(tvOS) || os(iOS)
                .presentationSizing(.page)
#endif
#if os(macOS)
                .macSheetFrame(widthFraction: 0.45, minWidth: 560, heightFraction: 0.55, minHeight: 520)
#endif
            }
            .sheet(isPresented: sheetBinding(.modelPicker)) {
                let reloadCoordinate = modelReloadTarget.coordinate
                let forecastSpotID = displayedForecastSpotID ?? selectedSpotID
                let availableModelIDs = reloadCoordinate == nil ? modelIDsBySpot[forecastSpotID] ?? [] : usableModelIDs
                let shownModelIDs = displayedModelForecasts.compactMap(\.model).filter { $0 != SpotForecast.blendedModelID }
                let storedModelIDs = reloadCoordinate == nil ? selectedModelIDsBySpot[forecastSpotID] ?? [] : selectedModelIDs
                let selectedForecastModelIDs = shownModelIDs.isEmpty ? (storedModelIDs.isEmpty ? availableModelIDs : storedModelIDs) : shownModelIDs
                ForecastModelPicker(
                    spotID: forecastSpotID,
                    selectedModelIDs: Set(selectedForecastModelIDs),
                    usableModelIDs: Set(availableModelIDs),
                    modelIDsWithoutData: shownModelIDs.isEmpty || isLoading ? [] : Set(storedModelIDs).subtracting(shownModelIDs),
                    onAddProviderKey: { openSettings(providerID: $0) }
                ) { modelIDs in
                    activeSheet = nil
                    startForecastLoad {
                        if let reloadCoordinate {
                            // A coordinate forecast has no spot: reloading the last spot jumped to Bariloche.
                            await loadForecast(
                                coordinate: CLLocationCoordinate2D(latitude: reloadCoordinate.latitude, longitude: reloadCoordinate.longitude),
                                locationName: reloadCoordinate.locationName,
                                modelIDs: modelIDs
                            )
                        } else {
                            await loadForecast(
                                spotId: forecastSpotID,
                                modelIDs: modelIDs,
                                persistSelection: forecastSpotID == selectedSpotID
                            )
                        }
                    }
                }
            }
            .sheet(isPresented: sheetBinding(.weatherBackgroundSettings)) {
                SettingsView(
                    weatherBackgroundStyle: $weatherBackgroundStyle,
                    forecastViewMode: $content,
                    theme: $theme,
                    appLanguage: $appLanguage,
                    appAppearanceMode: $appAppearanceMode,
                    preferredReadingSize: $preferredReadingSize,
                    gridHourStep: $gridHourStep,
                    units: unitPreferencesBinding,
                    focusedProviderID: settingsProviderID,
                    environment: environment
                )
                // Keep Settings stable while its own reading-size controls
                // change; only the controls and sample text should update.
                .dynamicTypeSize(deviceDynamicTypeSize)
#if os(tvOS)
                .presentationSizing(.page)
#endif
            }
            .sheet(isPresented: sheetBinding(.tutorial)) {
                VentusTutorialView(automaticallyShowsTutorial: $automaticallyShowsTutorial)
                .preferredReadingSize(preferredReadingSize)
#if os(tvOS)
                .presentationSizing(.page)
#endif
            }
            .sheet(isPresented: sheetBinding(.guide)) {
                VentusGuideView()
                    .preferredReadingSize(preferredReadingSize)
#if os(tvOS)
                    .presentationSizing(.page)
#endif
            }
            .sheet(isPresented: sheetBinding(.help)) {
                NavigationStack {
                    VentusHelpView()
                }
                .preferredReadingSize(preferredReadingSize)
#if os(tvOS)
                .presentationSizing(.page)
#endif
            }
            .onReceive(NotificationCenter.default.publisher(for: ForecastProviderRegistry.didChange)) { _ in
                environment.forecastCacheStore.clearCurrent()
                environment.forecastCacheStore.clearRecent()
                startForecastRefresh()
            }
#if os(macOS)
            .onReceive(NotificationCenter.default.publisher(for: .ventusShowHelp)) { _ in
                presentFromMenu(.help)
            }
            .onReceive(NotificationCenter.default.publisher(for: .ventusShowAbout)) { _ in
                presentFromMenu(.about)
            }
#endif
            .sheet(isPresented: sheetBinding(.about)) {
                aboutSheet
                    .preferredReadingSize(preferredReadingSize)
            }
#if os(watchOS)
            .onAppear(perform: presentInitialTutorialIfNeeded)
#endif
            .sheet(isPresented: $showsInitialTutorial) {
                VentusTutorialView(automaticallyShowsTutorial: $automaticallyShowsTutorial)
                .preferredReadingSize(preferredReadingSize)
#if os(tvOS)
                .presentationSizing(.page)
#endif
            }
#if !os(tvOS)
            .sheet(isPresented: sheetBinding(.forecastMap)) {
                MapLocationPicker(
                    initialCoordinate: forecast?.location?.coordinate,
                    isSelectionEnabled: false,
                    savedLocations: savedMapLocations,
                    forecast: forecast,
                    selectedForecastHour: selectedHour,
                    environment: environment,
                    onSelection: { _ in }
                )
#if os(macOS)
                .macSheetFrame(widthFraction: 0.6, minWidth: 640, heightFraction: 0.6, minHeight: 520)
#endif
            }
#endif
        }
    }

    private func presentInitialTutorialIfNeeded() {
        guard automaticallyShowsTutorial, !usesPreviewForecast else { return }
        showsInitialTutorial = true
    }

    @ViewBuilder
    private var aboutSheet: some View {
        NavigationStack {
            AboutView()
        }
#if os(macOS)
        .macSheetFrame(widthFraction: 0.5, minWidth: 640, heightFraction: 0.5, minHeight: 480)
#endif
    }

    private func steppedHours(for forecast: SpotForecast) -> [String] {
        forecast.steppedForecastHours(anchorHour: forecast.currentForecastHour, step: environment.gridHourStepStore.load(), includingPast: false)
    }

    private func moveSelectedHour(by offset: Int, in forecast: SpotForecast) {
        let hours = steppedHours(for: forecast)
        guard let currentHour = selectedHour ?? forecast.currentForecastHour,
              let currentIndex = hours.firstIndex(of: currentHour) else { return }
        let newIndex = hours.index(currentIndex, offsetBy: offset)
        guard hours.indices.contains(newIndex) else { return }
        selectedHour = hours[newIndex]
    }

#if !os(tvOS)
    private func hourSwipeGesture(for forecast: SpotForecast) -> some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { value in
                let horizontal = value.translation.width
                let vertical = value.translation.height
                guard abs(horizontal) > abs(vertical) * 1.3, abs(horizontal) > 40 else { return }
                moveSelectedHour(by: horizontal < 0 ? 1 : -1, in: forecast)
            }
    }
#endif

    @ViewBuilder
    private func overviewContent(for forecast: SpotForecast) -> some View {
#if !os(watchOS) && canImport(WidgetKit)
        WidgetPreviewScreen(
            forecast: forecast,
            coordinateLocationName: coordinateLocationName,
            theme: theme,
            temperatureUnit: $viewModel.temperatureUnit,
            onSelectLocation: { activeSheet = .spotPicker },
            onShowMap: { activeSheet = .forecastMap }
        )
#else
        forecastContent(for: forecast)
#endif
    }

    private var usesGlobalLocationHeader: Bool {
#if os(tvOS)
        false
#else
        true
#endif
    }

    private var isCompactHeight: Bool {
#if os(iOS)
        verticalSizeClass == .compact
#else
        false
#endif
    }

    private func locationContextHeader(for forecast: SpotForecast) -> some View {
        ForecastContextHeader(
            title: forecast.locationDisplayName(coordinateLocationName: coordinateLocationName),
            subtitle: forecast.contextSubtitle(spotID: displayedForecastSpotID, savedLocations: savedMapLocations, isCoordinateForecast: coordinateLocationName != nil, locationName: coordinateLocationName, resolvedRegion: viewModel.coordinateLocationRegion),
            lastUpdatedAt: lastUpdatedAt,
            isCompact: isCompactHeight,
            isUpdating: isLoading,
            onStopUpdating: { cancelForecastLoad() },
            modelUpdates: viewModel.modelUpdates,
            onRefresh: { startForecastLoad { await refreshForecast() } },
            onSelectLocation: { activeSheet = .spotPicker },
            onShowMap: { activeSheet = .forecastMap }
        )
        .padding(.horizontal, usesWideLayout ? 20 : 12)
        .padding(.top, 4)
        .padding(.bottom, 6)
    }

#if os(iOS)
    private func inlineLocationHeader(for forecast: SpotForecast) -> some View {
        ForecastContextHeader(
            title: forecast.locationDisplayName(coordinateLocationName: coordinateLocationName),
            subtitle: forecast.contextSubtitle(spotID: displayedForecastSpotID, savedLocations: savedMapLocations, isCoordinateForecast: coordinateLocationName != nil, locationName: coordinateLocationName, resolvedRegion: viewModel.coordinateLocationRegion),
            lastUpdatedAt: lastUpdatedAt,
            isCompact: true,
            isInline: true,
            isUpdating: isLoading,
            onStopUpdating: { cancelForecastLoad() },
            modelUpdates: viewModel.modelUpdates,
            onRefresh: { startForecastLoad { await refreshForecast() } },
            onSelectLocation: { activeSheet = .spotPicker },
            onShowMap: { activeSheet = .forecastMap }
        )
        .frame(minWidth: 280, maxWidth: .infinity)
    }
#endif

    private var navigationTitleText: String {
#if os(iOS)
        guard showsLocationTitle else { return "" }
#endif
        return forecast?.locationDisplayName(coordinateLocationName: coordinateLocationName) ?? ""
    }

    private func updateLocationTitle(_ isLocationVisible: Bool) {
        withAnimation(.easeInOut(duration: 0.2)) {
            showsLocationTitle = !isLocationVisible
        }
    }

    private func forecastContent(
        for forecast: SpotForecast,
        showsLocationHeader: Bool = true,
        showsModelSummary: Bool = true,
        isCompactOverview: Bool = false
    ) -> some View {
        ScrollView {
            VStack(spacing: 28) {
#if !os(macOS)
                // The Mac window keeps the hour picker in its toolbar (#578).
                ForecastHourSelector(
                    forecast: forecast,
                    selectedHour: selectedHourBinding
                )
#if os(tvOS)
                .prefersDefaultFocus(true, in: tvDashboardFocus)
#endif
#endif
                ForecastDaylightSummary(forecast: forecast, selectedHour: selectedHour)

                if usesWideLayout {
                    HStack(alignment: .top, spacing: 56) {
                        VStack(alignment: .leading, spacing: 28) {
                            ForecastOverview(forecast: forecast, selectedHour: selectedHour, temperatureUnit: $viewModel.temperatureUnit, coordinateLocationName: coordinateLocationName, modelForecasts: displayedModelForecasts, modelNamesByID: modelNamesByID, isModelComparisonEnabled: showsDashboardModelComparison, showsLocationHeader: showsLocationHeader && !usesGlobalLocationHeader, showsModelSummary: showsModelSummary, isCompact: isCompactOverview, onSelectLocation: { activeSheet = .spotPicker }, onSelectModel: { activeSheet = .modelPicker }, onShowMap: { activeSheet = .forecastMap }, onLocationVisibilityChange: updateLocationTitle)
                        }
                        .frame(maxWidth: .infinity)

                        if showsDetailsInDashboard {
                            VStack(alignment: .leading, spacing: 28) {
                                ForecastDetailCard {
                                    ForecastWindDetails(forecast: forecast, selectedHour: selectedHour, windSpeedUnit: $viewModel.windSpeedUnit, windDirectionDisplayMode: $windDirectionDisplayMode, temperatureUnit: $viewModel.temperatureUnit, modelForecasts: displayedModelForecasts, modelNamesByID: modelNamesByID, isModelComparisonEnabled: showsDashboardModelComparison)
                                    ForecastWeatherDetails(forecast: forecast, selectedHour: selectedHour, waveHeightUnit: $viewModel.waveHeightUnit, precipitationUnit: $viewModel.precipitationUnit, freezingLevelUnit: $viewModel.freezingLevelUnit, pressureUnit: $viewModel.pressureUnit, modelForecasts: displayedModelForecasts, modelNamesByID: modelNamesByID, isModelComparisonEnabled: showsDashboardModelComparison)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }


                    ForecastIntelligenceSummary(forecast: forecast, hour: selectedHour, coordinateLocationName: coordinateLocationName, temperatureUnit: viewModel.temperatureUnit, windSpeedUnit: viewModel.windSpeedUnit, precipitationUnit: viewModel.precipitationUnit, freezingLevelUnit: viewModel.freezingLevelUnit, pressureUnit: viewModel.pressureUnit, waveHeightUnit: viewModel.waveHeightUnit)
                } else {
                    VStack(spacing: 24) {
                        ForecastOverview(forecast: forecast, selectedHour: selectedHour, temperatureUnit: $viewModel.temperatureUnit, coordinateLocationName: coordinateLocationName, modelForecasts: displayedModelForecasts, modelNamesByID: modelNamesByID, isModelComparisonEnabled: showsDashboardModelComparison, showsLocationHeader: showsLocationHeader && !usesGlobalLocationHeader, showsModelSummary: showsModelSummary, isCompact: isCompactOverview, onSelectLocation: { activeSheet = .spotPicker }, onSelectModel: { activeSheet = .modelPicker }, onShowMap: { activeSheet = .forecastMap }, onLocationVisibilityChange: updateLocationTitle)
                        ForecastDetailCard {
                            ForecastWindDetails(forecast: forecast, selectedHour: selectedHour, windSpeedUnit: $viewModel.windSpeedUnit, windDirectionDisplayMode: $windDirectionDisplayMode, temperatureUnit: $viewModel.temperatureUnit, modelForecasts: displayedModelForecasts, modelNamesByID: modelNamesByID, isModelComparisonEnabled: showsDashboardModelComparison)
                            ForecastWeatherDetails(forecast: forecast, selectedHour: selectedHour, waveHeightUnit: $viewModel.waveHeightUnit, precipitationUnit: $viewModel.precipitationUnit, freezingLevelUnit: $viewModel.freezingLevelUnit, pressureUnit: $viewModel.pressureUnit, modelForecasts: displayedModelForecasts, modelNamesByID: modelNamesByID, isModelComparisonEnabled: showsDashboardModelComparison)
                        }
                        ForecastIntelligenceSummary(forecast: forecast, hour: selectedHour, coordinateLocationName: coordinateLocationName, temperatureUnit: viewModel.temperatureUnit, windSpeedUnit: viewModel.windSpeedUnit, precipitationUnit: viewModel.precipitationUnit, freezingLevelUnit: viewModel.freezingLevelUnit, pressureUnit: viewModel.pressureUnit, waveHeightUnit: viewModel.waveHeightUnit)
                    }
                }

            }
            .frame(maxWidth: forecastContentMaximumWidth)
            .padding()
        }
#if os(tvOS)
        .focusScope(tvDashboardFocus)
#endif
#if !os(tvOS)
        .simultaneousGesture(hourSwipeGesture(for: forecast))
#endif
    }

    private var forecastContentMaximumWidth: CGFloat? {
#if os(tvOS)
        nil
#else
        1_100
#endif
    }

    @ViewBuilder
    private func weatherBackground(for forecast: SpotForecast) -> some View {
        ZStack {
            if theme.usesMaterial {
                Rectangle().fill(.ultraThinMaterial)
            } else {
                theme.backgroundColor(for: colorScheme)
            }
            WeatherBackgroundRenderer(
                style: weatherBackgroundStyle,
                forecast: forecast,
                hour: selectedHour
            )
            .opacity(theme.weatherBackgroundOpacity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
    }

    private func forecastGridContent(for forecast: SpotForecast) -> some View {
        let isCoordinateForecast = coordinateLocationName != nil || modelReloadTarget.coordinate != nil
        let forecastSpotID = displayedForecastSpotID ?? selectedSpotID
        let availableModelIDs = isCoordinateForecast
            ? usableModelIDs
            : modelIDsBySpot[forecastSpotID] ?? usableModelIDs
        let selectedForecastModelIDs = isCoordinateForecast
            ? selectedModelIDs
            : selectedModelIDsBySpot[forecastSpotID] ?? selectedModelIDs

        return WindguruForecastGridView(
            forecast: forecast,
            coordinateLocationName: coordinateLocationName,
            viewModel: viewModel,
            availableModelIDs: availableModelIDs,
            selectedModelIDs: selectedForecastModelIDs,
            windDirectionDisplayMode: $windDirectionDisplayMode,
            gridHourStep: $gridHourStep,
            showsLocationHeader: !usesGlobalLocationHeader,
            onSelectLocation: { activeSheet = .spotPicker },
            onToggleModel: { modelID in
                let isEnabling = !selectedForecastModelIDs.contains(modelID)
                toggleGridModel(
                    modelID,
                    for: forecastSpotID,
                    coordinate: isCoordinateForecast ? forecast.location?.coordinate : nil,
                    locationName: coordinateLocationName
                )
                analytics.log(.modelToggled(modelID: modelID, isEnabled: isEnabling))
            },
            onResetModels: {
                resetGridModels(
                    availableModelIDs,
                    for: forecastSpotID,
                    coordinate: isCoordinateForecast ? forecast.location?.coordinate : nil,
                    locationName: coordinateLocationName
                )
            },
            onSelectHour: { hour in
                selectedHour = hour
            },
            onShowMap: { activeSheet = .forecastMap },
            onModelComparisonChanged: { isEnabled in
                showsDashboardModelComparison = isEnabled
                analytics.log(.modelComparisonToggled(isEnabled: isEnabled))
            },
            showsModelComparisonInitially: false
        )
        .task(id: availableModelIDs) {
            await viewModel.loadModelNames(for: availableModelIDs)
        }
    }

    private func toggleGridModel(
        _ modelID: String,
        for spotID: String,
        coordinate: CLLocationCoordinate2D? = nil,
        locationName: String? = nil
    ) {
        let availableModelIDs = coordinate == nil ? modelIDsBySpot[spotID] ?? usableModelIDs : usableModelIDs
        var selectedModelIDs = coordinate == nil ? selectedModelIDsBySpot[spotID] ?? self.selectedModelIDs : self.selectedModelIDs

        if selectedModelIDs.contains(modelID) {
            guard selectedModelIDs.count > 1 else { return }
            selectedModelIDs.removeAll { $0 == modelID }
        } else if availableModelIDs.contains(modelID) {
            selectedModelIDs.append(modelID)
        }

        startForecastLoad {
            if let coordinate {
                await loadForecast(
                    coordinate: coordinate,
                    locationName: locationName,
                    modelIDs: selectedModelIDs
                )
            } else {
                await loadForecast(
                    spotId: spotID,
                    modelIDs: selectedModelIDs,
                    persistSelection: spotID == selectedSpotID
                )
            }
        }
    }

    private func resetGridModels(
        _ modelIDs: [String],
        for spotID: String,
        coordinate: CLLocationCoordinate2D? = nil,
        locationName: String? = nil
    ) {
        guard !modelIDs.isEmpty else { return }
        startForecastLoad {
            if let coordinate {
                await loadForecast(coordinate: coordinate, locationName: locationName, modelIDs: modelIDs)
            } else {
                await loadForecast(spotId: spotID, modelIDs: modelIDs, persistSelection: spotID == selectedSpotID)
            }
        }
    }

    private func refreshSavedMapLocations() {
        savedMapLocations = environment.savedMapLocationStore.load()
    }

    @MainActor
    private func loadPreferredForecast() async {
        if environment.selectedSpotStore.usesCurrentLocation {
            await loadCurrentLocationForecast()
            return
        }
        if let coordinate = selectedCoordinate {
            await loadForecast(
                coordinate: CLLocationCoordinate2D(latitude: coordinate.latitude, longitude: coordinate.longitude),
                locationName: coordinate.locationName
            )
            return
        }
        guard !environment.selectedSpotStore.hasSavedSelection else {
            await loadForecast(spotId: selectedSpotID, modelIDs: [])
            return
        }
        await loadDefaultForecast()
    }

    @MainActor
    private func loadDefaultForecast() async {
        await loadForecast(spotId: SavedMapLocationStore.primarySpotID, modelIDs: [])
    }

    @MainActor
    private func loadCurrentLocationForecast(forceRefresh: Bool = false) async {
        do {
            let location = try await CurrentLocationProvider().location()
            let placeName = try? await resolvePlaceDescription(for: location)
            await loadForecast(coordinate: location.coordinate, locationName: placeName, forceRefresh: forceRefresh)
        } catch {
            await loadDefaultForecast()
        }
    }

    @MainActor
    private func loadForecast(
        spotId: String? = nil,
        modelIDs: [String]? = nil,
        persistSelection: Bool = true,
        forceRefresh: Bool = false
    ) async {
        let requestedSpotID = spotId ?? selectedSpotID
        let isChangingSpot = requestedSpotID != selectedSpotID
        let didLoad = await viewModel.loadForecast(
            spotID: requestedSpotID,
            modelIDs: modelIDs,
            isChangingSpot: isChangingSpot,
            persistSelection: persistSelection,
            forceRefresh: forceRefresh
        )
        if didLoad, persistSelection {
            selectedSpotID = requestedSpotID
            if isChangingSpot {
                analytics.log(.spotSelected(id: requestedSpotID))
            }
        }
        if didLoad, let forecast {
            VentusSpotlightIndexer.index(forecast: forecast, savedLocations: savedMapLocations, temperatureUnit: viewModel.temperatureUnit, windSpeedUnit: viewModel.windSpeedUnit)
        }
    }

    @MainActor
    private func selectSpot(_ spotID: String) async {
        selectedCoordinate = nil
        environment.selectedSpotStore.saveUsesCurrentLocation(false)
        // Persist immediately as the spot can already be selected, in which case
        // the selectedSpotID change observer would not run to clear a prior map coordinate.
        environment.selectedSpotStore.save(spotID)
        await loadForecast(spotId: spotID)
    }

    @MainActor
    private func refreshForecast() async {
        if environment.selectedSpotStore.usesCurrentLocation {
            await loadCurrentLocationForecast(forceRefresh: true)
        } else if let coordinate = selectedCoordinate {
            await loadForecast(
                coordinate: CLLocationCoordinate2D(latitude: coordinate.latitude, longitude: coordinate.longitude),
                locationName: coordinate.locationName,
                forceRefresh: true
            )
        } else {
            await loadForecast(forceRefresh: true)
        }
    }

    private func startInitialForecastLoad() {
        startForecastLoad {
            viewModel.applyPersistedUnitPreferences()
            guard !Task.isCancelled else { return }
            await loadPreferredForecast()
        }
    }

    private func startForecastRefresh() {
        startForecastLoad {
            await refreshForecast()
        }
    }

    private func startForecastLoad(_ operation: @escaping @MainActor () async -> Void) {
        forecastLoadTask?.cancel()
        viewModel.beginForecastLoad()
        forecastLoadTask = Task {
            guard !networkConnection.isDisconnected else {
                presentOfflineForecast()
                return
            }
            await operation()
            if !Task.isCancelled {
                viewModel.finishForecastLoad()
                forecastLoadTask = nil
            }
        }
    }

    private func cancelForecastLoad() {
        forecastLoadTask?.cancel()
        forecastLoadTask = nil
        viewModel.cancelForecastLoad()
    }

    private func presentOfflineForecast() {
        cancelForecastLoad()
        // Keep a same-day forecast visible if one is already available. The
        // offline view is reserved for launches without current forecast data.
        viewModel.showNoInternetConnection()
    }

    @ViewBuilder
    private var forecastLoadStatusBanner: some View {
        if isLoading, !(usesGlobalLocationHeader && forecast != nil && !isCompactHeight) {
            HStack(spacing: 10) {
                ProgressView()
                    .controlSize(.small)
                Text(forecast == nil ? "Loading forecast…" : "Updating forecast…")
                    .font(.subheadline)
                Spacer(minLength: 8)
                Button { cancelForecastLoad() } label: {
                    Image(systemName: "xmark")
                }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Stop")
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.thinMaterial)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Forecast is updating")
        } else if let limit = viewModel.providerLimit, forecast != nil {
            HStack(spacing: 10) {
                Image(systemName: "key")
                Text(limit.message)
                    .font(.subheadline)
                    .lineLimit(3)
                Spacer(minLength: 8)
                Button("Settings") { openSettings(providerID: limit.providerID) }
                    .buttonStyle(.borderless)
                    .font(.subheadline.weight(.semibold))
                Button { viewModel.providerLimit = nil } label: {
                    Image(systemName: "xmark")
                }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Dismiss")
            }
            .foregroundStyle(.primary)
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.thinMaterial)
        } else if let errorMessage, forecast != nil {
            HStack(spacing: 10) {
                Image(systemName: "wifi.exclamationmark")
                Text(errorMessage)
                    .font(.subheadline)
                    .lineLimit(2)
                Spacer(minLength: 8)
                Button { self.errorMessage = nil } label: {
                    Image(systemName: "xmark")
                }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Dismiss")
            }
            .foregroundStyle(.primary)
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.thinMaterial)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Forecast update unavailable. \(errorMessage)")
        } else if let lastUpdatedAt, content != .grid, !usesGlobalLocationHeader {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                HStack(spacing: 5) {
                    Image(systemName: "clock")
                    Text("Updated")
                    Text(forecastUpdateDescription(for: lastUpdatedAt, now: context.date))
                    Spacer(minLength: 0)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
                .padding(.vertical, 6)
                .background(.thinMaterial)
            }
        }
    }

#if os(macOS)
    private func presentFromMenu(_ sheet: DashboardSheet) {
        guard activeSheet != sheet else { return }
        guard activeSheet != nil else {
            activeSheet = sheet
            return
        }
        activeSheet = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            activeSheet = sheet
        }
    }
#endif

    private func forecastUpdateDescription(for date: Date, now: Date) -> String {
        let elapsed = max(0, now.timeIntervalSince(date))
        if elapsed < 3_600 {
            let formatter = RelativeDateTimeFormatter()
            formatter.locale = AppLanguageStore.currentLocale
            return formatter.localizedString(fromTimeInterval: -elapsed)
        }
        let time = date.forecastTime()
        return "\("Today".localized), \(time)"
    }

    @MainActor
    private func loadForecast(
        coordinate: CLLocationCoordinate2D,
        locationName: String? = nil,
        modelIDs: [String]? = nil,
        forceRefresh: Bool = false
    ) async {
        let savedCoordinate = SelectedForecastCoordinate(
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            locationName: locationName
        )
        selectedCoordinate = savedCoordinate
        environment.selectedSpotStore.saveSelectedCoordinate(savedCoordinate)
        await viewModel.loadCoordinateForecast(
            coordinate: coordinate,
            locationName: locationName,
            modelIDs: modelIDs,
            forceRefresh: forceRefresh
        )
        if let forecast {
            VentusSpotlightIndexer.index(forecast: forecast, savedLocations: savedMapLocations, temperatureUnit: viewModel.temperatureUnit, windSpeedUnit: viewModel.windSpeedUnit)
        }
    }

    /// True while the Mac window shows the map instead of a forecast view.
    private var showsMacMap: Bool {
#if os(macOS)
        macSection == .map
#else
        false
#endif
    }

    /// On the Mac the inspector shows the hour details, so the Dashboard
    /// leaves them out while it is open.
    private var showsDetailsInDashboard: Bool {
#if os(macOS)
        !isMacInspectorPresented || forecast == nil
#else
        true
#endif
    }

    @ViewBuilder
    private var macMap: some View {
#if os(macOS)
        MapLocationPicker(
            initialCoordinate: forecast?.location?.coordinate,
            isSelectionEnabled: true,
            savedLocations: savedMapLocations,
            forecast: forecast,
            selectedForecastHour: selectedHour,
            isEmbedded: true,
            environment: environment,
            onSelection: { coordinate in
                setMacSection(MacForecastSection(content))
                environment.selectedSpotStore.saveUsesCurrentLocation(false)
                startForecastLoad {
                    let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
                    let placeName = try? await resolvePlaceDescription(for: location)
                    await loadForecast(coordinate: coordinate, locationName: placeName)
                }
            }
        )
        .id(displayedForecastSpotID ?? selectedCoordinate.map { "\($0.latitude),\($0.longitude)" })
#endif
    }

#if os(macOS)
    private func setMacSection(_ section: MacForecastSection) {
        macSection = section
        if let mode = section.viewMode, mode != content {
            setContent(mode)
        }
    }

    private var macInspectorBinding: Binding<Bool> {
        Binding(
            get: { isMacInspectorPresented && forecast != nil },
            set: { isMacInspectorPresented = $0 }
        )
    }

    @ViewBuilder
    private var macInspector: some View {
        if let forecast {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Selected hour".localized)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ForecastWindDetails(forecast: forecast, selectedHour: selectedHour, windSpeedUnit: $viewModel.windSpeedUnit, windDirectionDisplayMode: $windDirectionDisplayMode, temperatureUnit: $viewModel.temperatureUnit, modelForecasts: displayedModelForecasts, modelNamesByID: modelNamesByID, isModelComparisonEnabled: displayedModelForecasts.count > 1)
                    ForecastWeatherDetails(forecast: forecast, selectedHour: selectedHour, waveHeightUnit: $viewModel.waveHeightUnit, precipitationUnit: $viewModel.precipitationUnit, freezingLevelUnit: $viewModel.freezingLevelUnit, pressureUnit: $viewModel.pressureUnit, modelForecasts: displayedModelForecasts, modelNamesByID: modelNamesByID, isModelComparisonEnabled: showsDashboardModelComparison)
                }
                .padding()
            }
            .accessibilityIdentifier("mac.inspector")
        }
    }

    private var macSidebar: some View {
        MacForecastSidebar(
            section: Binding(get: { macSection }, set: { setMacSection($0) }),
            savedLocations: savedMapLocations,
            selectedLocationID: savedMapLocations.first(where: isShowing)?.id,
            onSelectLocation: selectSavedLocation,
            onSearchPlaces: { activeSheet = .spotPicker },
            modelSummary: macModelSummary,
            onShowModels: { activeSheet = .modelPicker }
        )
    }

    private var macModelSummary: String? {
        guard forecast != nil else { return nil }
        let count = displayedModelForecasts.compactMap(\.model).filter { $0 != SpotForecast.blendedModelID }.count
        guard count > 0 else { return nil }
        return String(format: "Average of %lld models".localized, count)
    }

    private func isShowing(_ location: SavedMapLocation) -> Bool {
        if let spotID = location.spotID, spotID != "0" {
            return selectedCoordinate == nil && spotID == (displayedForecastSpotID ?? selectedSpotID)
        }
        guard let selectedCoordinate else { return false }
        return abs(selectedCoordinate.latitude - location.latitude) < 0.0005
            && abs(selectedCoordinate.longitude - location.longitude) < 0.0005
    }

    /// Same as choosing the place in the location picker.
    private func selectSavedLocation(_ location: SavedMapLocation) {
        if macSection == .map { setMacSection(MacForecastSection(content)) }
        environment.selectedSpotStore.saveUsesCurrentLocation(false)
        if let spotID = location.spotID, spotID != "0" {
            startForecastLoad { await selectSpot(spotID) }
        } else {
            startForecastLoad {
                await loadForecast(
                    coordinate: location.coordinate,
                    locationName: location.placeDescription?.isEmpty == false ? location.placeDescription : location.name
                )
            }
        }
    }

    private var macActions: MacForecastActions {
        MacForecastActions(
            section: macSection,
            isInspectorPresented: isMacInspectorPresented,
            isModelComparisonEnabled: showsDashboardModelComparison,
            canCompareModels: content == .dashboard && macSection != .map && displayedModelForecasts.count > 1,
            hasForecast: forecast != nil,
            show: { setMacSection($0) },
            toggleInspector: { isMacInspectorPresented.toggle() },
            toggleModelComparison: { showsDashboardModelComparison.toggle() },
            refresh: { startForecastRefresh() },
            showModels: { presentFromMenu(.modelPicker) },
            moveHour: { offset in
                guard let forecast,
                      let hour = MacHourStepper.hour(selectedHour, movedBy: offset, in: forecast, step: gridHourStep) else { return }
                selectedHour = hour
            },
            goToNow: {
                if let hour = forecast?.currentForecastHour { selectedHour = hour }
            },
            searchPlaces: { presentFromMenu(.spotPicker) },
            showGuide: { presentFromMenu(.guide) },
            showTutorial: { presentFromMenu(.tutorial) },
            showHelp: { presentFromMenu(.help) },
            showAbout: { presentFromMenu(.about) }
        )
    }
#endif

    private func unavailableForecastContent(errorMessage: String) -> some View {
        ForecastOfflineView(retry: {
            startForecastRefresh()
        }, errorMessage: errorMessage)
    }

}

#Preview("Preview") {
    ForecastDashboardView(
        initialViewMode: .dashboard,
        initialWeatherBackgroundStyle: .animated,
        previewForecast: ForecastPreviewData.forecast,
        previewModelForecasts: ForecastPreviewData.forecasts,
        environment: .preview
    )
}

#Preview("Forecast Dashboard · macOS", traits: .fixedLayout(width: 1_280, height: 900)) {
    ForecastDashboardView(
        initialViewMode: .dashboard,
        initialWeatherBackgroundStyle: .animated,
        previewForecast: ForecastPreviewData.forecast,
        previewModelForecasts: ForecastPreviewData.forecasts,
        environment: .preview
    )
}

public extension Notification.Name {
    static let ventusShowHelp = Notification.Name("org.forescoop.ventus.showHelp")
    static let ventusShowAbout = Notification.Name("org.forescoop.ventus.showAbout")
}
#endif
