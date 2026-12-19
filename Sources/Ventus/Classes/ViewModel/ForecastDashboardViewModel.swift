#if !os(watchOS)
import Combine
import CoreLocation
import Foundation

@MainActor
public final class ForecastDashboardViewModel: ObservableObject {
    @Published var forecast: SpotForecast?
    @Published var coordinateLocationName: String?
    @Published var coordinateLocationRegion: String?
    @Published var lastUpdatedAt: Date?
    @Published var errorMessage: String?
    @Published var providerLimit: ForecastProviderLimitError?
    @Published var isLoading = false
    @Published var selectedHour: String?
    @Published var selectedModelIDs = [String]()
    @Published var usableModelIDs = [String]()
    @Published var displayedForecastSpotID: String?
    @Published var modelIDsBySpot = [String: [String]]()
    @Published var selectedModelIDsBySpot = [String: [String]]()
    @Published var modelNamesByID = [String: String]()
    @Published var displayedModelForecasts = [SpotForecast]()
    @Published var severeWeatherAlert: ForecastSevereWeatherAlert?
    @Published var savedMapLocations: [SavedMapLocation]
    @Published var temperatureUnit: TemperatureUnit {
        didSet {
            persistWidgetUnits()
            if oldValue != temperatureUnit { analytics.log(.unitChanged(kind: "temperature", value: temperatureUnit.rawValue)) }
        }
    }
    @Published var windSpeedUnit: WindSpeedUnit {
        didSet {
            persistWidgetUnits()
            if oldValue != windSpeedUnit { analytics.log(.unitChanged(kind: "wind_speed", value: windSpeedUnit.rawValue)) }
        }
    }
    @Published var waveHeightUnit: WaveHeightUnit {
        didSet {
            persistWidgetUnits()
            if oldValue != waveHeightUnit { analytics.log(.unitChanged(kind: "wave_height", value: waveHeightUnit.rawValue)) }
        }
    }
    @Published var pressureUnit: PressureUnit {
        didSet {
            persistWidgetUnits()
            if oldValue != pressureUnit { analytics.log(.unitChanged(kind: "pressure", value: pressureUnit.rawValue)) }
        }
    }
    @Published var precipitationUnit: PrecipitationUnit {
        didSet {
            persistWidgetUnits()
            if oldValue != precipitationUnit { analytics.log(.unitChanged(kind: "precipitation", value: precipitationUnit.rawValue)) }
        }
    }
    @Published var freezingLevelUnit: FreezingLevelUnit {
        didSet {
            persistWidgetUnits()
            if oldValue != freezingLevelUnit { analytics.log(.unitChanged(kind: "freezing_level", value: freezingLevelUnit.rawValue)) }
        }
    }

    private let analytics: AnalyticsLogging
    private let savedMapLocationStore: SavedMapLocationStoring
    private let ventusForecastUnitStore: VentusForecastUnitStoring
    private let sharedForecastSnapshotStore: SharedForecastSnapshotStoring
    private let forecastCacheStore: ForecastCacheStoring
    private var recentForecasts = RecentForecastCache<RecentForecast>()
    private var loadGeneration = 0

    struct RecentForecast {
        let forecast: SpotForecast
        let modelForecasts: [SpotForecast]
        let availableModelIDs: [String]
        let selectedModelIDs: [String]
        let coordinateLocationName: String?
    }
    private let gridHourStepStore: GridHourStepStoring
    private let severeWeatherNotifier: ForecastSevereWeatherNotifier
    private let preferencesProvider: any ForecastPreferencesProviding
    private let injectedForecastProvider: (any ForecastProviding)?
    private var forecastProvider: any ForecastProviding { injectedForecastProvider ?? ForecastProviderRegistry.current }

    public var deviceUnitPreferences: ForecastUnitPreferences {
        preferencesProvider.forecastUnitPreferences
    }

    public init(
        forecastProvider: (any ForecastProviding)? = nil,
        preferencesProvider: any ForecastPreferencesProviding = DeviceForecastPreferenceProvider(),
        environment: AppEnvironment
    ) {
        self.injectedForecastProvider = forecastProvider
        self.analytics = environment.analytics
        self.savedMapLocationStore = environment.savedMapLocationStore
        self.ventusForecastUnitStore = environment.ventusForecastUnitStore
        self.sharedForecastSnapshotStore = environment.sharedForecastSnapshotStore
        self.forecastCacheStore = environment.forecastCacheStore
        self.gridHourStepStore = environment.gridHourStepStore
        self.severeWeatherNotifier = environment.severeWeatherNotifier
        self.preferencesProvider = preferencesProvider
        SpotCoordinateMigration.run(
            locations: environment.savedMapLocationStore,
            cache: environment.forecastCacheStore,
            snapshots: environment.sharedForecastSnapshotStore
        )
        savedMapLocations = environment.savedMapLocationStore.load()
        let unitPreferences = environment.ventusForecastUnitStore.load(fallback: preferencesProvider.forecastUnitPreferences)
        temperatureUnit = unitPreferences.temperatureUnit
        windSpeedUnit = unitPreferences.windSpeedUnit
        waveHeightUnit = unitPreferences.waveHeightUnit
        pressureUnit = unitPreferences.pressureUnit
        precipitationUnit = unitPreferences.precipitationUnit
        freezingLevelUnit = unitPreferences.freezingLevelUnit
        precipitationPreferenceObserver = NotificationCenter.default
            .publisher(for: ForecastPrecipitationPreferences.didChange)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.reblendDisplayedForecast() }
        Task { [weak self] in await self?.refreshSavedPlaceRegions() }
    }

    private var precipitationPreferenceObserver: AnyCancellable?

    static func restoredForecast(
        _ forecast: SpotForecast,
        modelForecasts: [SpotForecast],
        precipitationMode: PrecipitationMixMode = ForecastPrecipitationPreferences.mixMode
    ) -> SpotForecast {
        guard modelForecasts.count > 1,
              let blended = try? SpotForecast.blended(modelForecasts, precipitationMode: precipitationMode) else {
            return forecast
        }
        return blended
    }

    func reblendDisplayedForecast() {
        guard displayedModelForecasts.count > 1,
              let blended = try? SpotForecast.blended(displayedModelForecasts) else { return }
        forecast = blended
        persistWidgetSnapshot()
    }

    public func applyDeviceUnitPreferences() {
        let preferences = preferencesProvider.forecastUnitPreferences
        temperatureUnit = preferences.temperatureUnit
        windSpeedUnit = preferences.windSpeedUnit
        waveHeightUnit = preferences.waveHeightUnit
        pressureUnit = preferences.pressureUnit
        precipitationUnit = preferences.precipitationUnit
        freezingLevelUnit = preferences.freezingLevelUnit
    }

    public func applyPersistedUnitPreferences() {
        let preferences = ventusForecastUnitStore.load(fallback: preferencesProvider.forecastUnitPreferences)
        temperatureUnit = preferences.temperatureUnit
        windSpeedUnit = preferences.windSpeedUnit
        waveHeightUnit = preferences.waveHeightUnit
        pressureUnit = preferences.pressureUnit
        precipitationUnit = preferences.precipitationUnit
        freezingLevelUnit = preferences.freezingLevelUnit
    }

    private func persistWidgetUnits() {
        ventusForecastUnitStore.save(
            ForecastUnitPreferences(
                temperatureUnit: temperatureUnit,
                windSpeedUnit: windSpeedUnit,
                waveHeightUnit: waveHeightUnit,
                pressureUnit: pressureUnit,
                precipitationUnit: precipitationUnit,
                freezingLevelUnit: freezingLevelUnit
            )
        )
        persistWidgetSnapshot()
    }

    private func persistWidgetSnapshot(savingForecastCache: Bool = false) {
        guard let forecast else { return }
        if savingForecastCache {
            forecastCacheStore.save(forecast, coordinateLocationName: coordinateLocationName)
            lastUpdatedAt = .now
        }
        let preferences = ForecastUnitPreferences(
            temperatureUnit: temperatureUnit,
            windSpeedUnit: windSpeedUnit,
            waveHeightUnit: waveHeightUnit,
            pressureUnit: pressureUnit,
            precipitationUnit: precipitationUnit,
            freezingLevelUnit: freezingLevelUnit
        )
        let subtitle = forecast.contextSubtitle(
            spotID: displayedForecastSpotID,
            savedLocations: savedMapLocations,
            isCoordinateForecast: false,
            locationName: coordinateLocationName,
            resolvedRegion: coordinateLocationRegion
        )
        sharedForecastSnapshotStore.save(.make(from: forecast, units: preferences, gridHourStepStore: gridHourStepStore, coordinateLocationName: coordinateLocationName, locationSubtitle: subtitle))
    }

    /// Restores the complete, last-successful forecast before networking starts.
    /// The caller immediately renders its selected layout using this data.
    @discardableResult
    func restoreCachedForecast() -> Bool {
        guard forecast == nil,
              let cached = forecastCacheStore.load(),
              Calendar.autoupdatingCurrent.isDateInToday(cached.savedAt) else {
            return false
        }
        let key: String? = if let spotID = cached.forecast.identifier {
            RecentForecastCache<RecentForecast>.spotKey(spotID)
        } else if let coordinate = cached.forecast.location?.coordinate {
            RecentForecastCache<RecentForecast>.coordinateKey(latitude: coordinate.latitude, longitude: coordinate.longitude)
        } else {
            nil
        }
        let stored = key.flatMap { forecastCacheStore.loadRecent(for: $0) }
        let modelIDs = stored?.availableModelIDs.filter { $0 != SpotForecast.blendedModelID }
            ?? cached.forecast.forecasts.compactMap(\.model).filter { $0 != SpotForecast.blendedModelID }
        let selectedIDs = stored?.selectedModelIDs.filter { modelIDs.contains($0) } ?? modelIDs
        let recent = RecentForecast(
            forecast: cached.forecast,
            modelForecasts: stored?.modelForecasts.isEmpty == false ? stored!.modelForecasts : [cached.forecast],
            availableModelIDs: modelIDs,
            selectedModelIDs: selectedIDs,
            coordinateLocationName: cached.coordinateLocationName
        )
        applyRecentForecast(.init(value: recent, fetchedAt: cached.savedAt), spotID: cached.forecast.identifier)
        if let key {
            recentForecasts.store(recent, for: key, fetchedAt: cached.savedAt)
        }
        return true
    }

    public func beginForecastLoad() {
        isLoading = true
        errorMessage = nil
    }

    /// The surrounding view owns the task, while the view model owns the
    /// visible loading state. Cancelling makes the cached forecast interactive
    /// again immediately; URLSession observes the task cancellation too.
    public func cancelForecastLoad() {
        isLoading = false
        errorMessage = nil
    }

    public func finishForecastLoad() {
        isLoading = false
    }

    public func showNoInternetConnection() {
        isLoading = false
        errorMessage = "No internet connection.".localized
    }

    func resetSessionForecastState() {
        selectedModelIDs = []
        usableModelIDs = []
        displayedForecastSpotID = nil
        modelIDsBySpot = [:]
        selectedModelIDsBySpot = [:]
        modelNamesByID = [:]
        displayedModelForecasts = []
        selectedHour = nil
        forecast = nil
        coordinateLocationName = nil
        coordinateLocationRegion = nil
        errorMessage = nil
        severeWeatherAlert = nil
        recentForecasts.removeAll()
        forecastCacheStore.clearRecent()
    }

    private enum RecentLookup {
        case fresh
        case stale
        case missing
    }

    private func showRecentForecast(for key: String, spotID: String?, now: Date = .now) -> RecentLookup {
        if let entry = recentForecasts.fresh(for: key, now: now) {
            applyRecentForecast(entry, spotID: spotID)
            return .fresh
        }
        guard let stored = forecastCacheStore.loadRecent(for: key) else { return .missing }
        let age = now.timeIntervalSince(stored.fetchedAt)
        guard age >= 0, age < ForecastFreshness.storedMaxAge else { return .missing }
        let recent = RecentForecast(
            forecast: stored.forecast,
            modelForecasts: stored.modelForecasts,
            availableModelIDs: stored.availableModelIDs,
            selectedModelIDs: stored.selectedModelIDs,
            coordinateLocationName: stored.coordinateLocationName
        )
        applyRecentForecast(.init(value: recent, fetchedAt: stored.fetchedAt), spotID: spotID)
        guard age < ForecastFreshness.maxAge else { return .stale }
        recentForecasts.store(recent, for: key, fetchedAt: stored.fetchedAt)
        return .fresh
    }

    /// A forecast missing a model because its provider failed is kept to show
    /// offline, but it counts as stale so the next visit asks that provider again.
    nonisolated static func recentFetchDate(failedModelIDs: [String], now: Date = .now) -> Date {
        failedModelIDs.isEmpty ? now : now.addingTimeInterval(-ForecastFreshness.maxAge)
    }

    private func rememberRecentForecast(_ recent: RecentForecast, for key: String, fetchedAt: Date = .now) {
        recentForecasts.store(recent, for: key, fetchedAt: fetchedAt)
        forecastCacheStore.saveRecent(StoredRecentForecast(
            forecast: recent.forecast,
            modelForecasts: recent.modelForecasts,
            availableModelIDs: recent.availableModelIDs,
            selectedModelIDs: recent.selectedModelIDs,
            coordinateLocationName: recent.coordinateLocationName,
            fetchedAt: fetchedAt
        ), for: key)
        forecastCacheStore.pruneRecent(
            keeping: ForecastFreshness.storedLimit,
            maxAge: ForecastFreshness.storedMaxAge,
            now: fetchedAt
        )
        if key.hasPrefix("spot:"), WatchForecastSettings.remember(recent.selectedModelIDs, forSpot: String(key.dropFirst(5))) {
#if os(iOS) && canImport(WatchConnectivity)
            WatchAccountSync.shared.sendSettings()
#endif
        }
    }

    private func applyRecentForecast(_ entry: RecentForecastCache<RecentForecast>.Entry, spotID: String?) {
        let recent = entry.value
        let restored = Self.restoredForecast(recent.forecast, modelForecasts: recent.modelForecasts)
        forecast = restored
        displayedModelForecasts = recent.modelForecasts
        coordinateLocationName = recent.coordinateLocationName
        coordinateLocationRegion = nil
        displayedForecastSpotID = spotID
        if recent.coordinateLocationName != nil, let coordinate = restored.location?.coordinate {
            let generation = loadGeneration
            Task { [weak self] in await self?.resolveCoordinateRegion(coordinate, generation: generation) }
        }
        if let spotID {
            modelIDsBySpot[spotID] = recent.availableModelIDs
            selectedModelIDsBySpot[spotID] = recent.selectedModelIDs
        }
        usableModelIDs = recent.availableModelIDs
        selectedModelIDs = recent.selectedModelIDs
        selectedHour = closestHour(to: Date(), in: restored)
        severeWeatherAlert = severeWeatherNotifier.evaluate(restored, temperatureUnit: temperatureUnit)
        errorMessage = nil
        lastUpdatedAt = entry.fetchedAt
        persistWidgetSnapshot()
    }

    func clearPersistedSessionData() {
        savedMapLocations = savedMapLocationStore.clearSessionData()
    }

    func usePreviewForecast(_ forecast: SpotForecast, spotID: String, modelForecasts: [SpotForecast] = []) {
        let sources = modelForecasts.isEmpty ? [forecast] : modelForecasts
        self.forecast = (try? SpotForecast.blended(sources)) ?? forecast
        coordinateLocationName = nil
        coordinateLocationRegion = nil
        errorMessage = nil
        isLoading = false
        displayedForecastSpotID = spotID

        let modelIDs = sources.compactMap(\.model)
        displayedModelForecasts = sources
        usableModelIDs = modelIDs
        selectedModelIDs = modelIDs
        modelIDsBySpot[spotID] = modelIDs
        selectedModelIDsBySpot[spotID] = modelIDs
        selectedHour = closestHour(to: Date(), in: forecast)
    }

    func loadModelNames(for modelIDs: [String]) async {
        for modelID in modelIDs where modelNamesByID[modelID] == nil {
            if let model = forecastProvider.model(id: modelID) {
                modelNamesByID[modelID] = model.name
            }
        }
    }

    @discardableResult
    func loadForecast(
        spotID: String,
        modelIDs: [String]? = nil,
        isChangingSpot: Bool,
        persistSelection: Bool,
        forceRefresh: Bool = false
    ) async -> Bool {
        let recentKey = RecentForecastCache<RecentForecast>.spotKey(spotID)
        if !forceRefresh, persistSelection, modelIDs?.isEmpty != false,
           showRecentForecast(for: recentKey, spotID: spotID) == .fresh {
            return true
        }
        coordinateLocationName = savedMapLocations.first(where: { $0.spotID == spotID })?.name
        loadGeneration += 1
        let generation = loadGeneration
        isLoading = true
        errorMessage = nil
        defer {
            if generation == loadGeneration {
                isLoading = false
            }
        }

        do {
            if isChangingSpot, persistSelection {
                selectedModelIDs = []
                usableModelIDs = []
            }
            let configuredModelIDs = modelIDs ?? (isChangingSpot ? [] : selectedModelIDs)
            let requestedModelIDs: [String]
            var validForecasts = [SpotForecast]()
            guard let openMeteoLocation = ForecastPlaceLoader.location(forSpotID: spotID, savedLocations: savedMapLocations) else {
                throw ForecastLocationError.needsReAdding
            }
            let provider = forecastProvider
            let knownModelIDs = orderedUnique(configuredModelIDs.filter(provider.recognizes(modelID:)))
            requestedModelIDs = knownModelIDs.isEmpty ? provider.startingModelIDs : knownModelIDs
            let load = try await provider.loadModelForecasts(at: openMeteoLocation, modelIDs: requestedModelIDs)
            providerLimit = load.limits.first
            validForecasts = load.forecasts.filter { !$0.availableForecastHours.isEmpty }
            try Task.checkCancellation()
            guard let first = validForecasts.first else { throw CustomError.notMappeable }
            forecast = validForecasts.count == 1 ? first : try SpotForecast.blended(validForecasts)

            guard let forecast else { return false }
            displayedModelForecasts = validForecasts.isEmpty ? [forecast] : validForecasts
            let loadedModelIDs = validForecasts.compactMap(\.model)
            let currentSpotModelIDs = loadedModelIDs.isEmpty
                ? [forecast.model ?? Model.defaultModel]
                : loadedModelIDs
            displayedForecastSpotID = spotID
            // Available models and selected models are deliberately separate.
            // A refresh for a smaller selected set must not make deselected
            // models disappear from the grid selector.
            // A model whose provider failed stays chosen, so the next load asks for it again.
            let chosenModelIDs = knownModelIDs.isEmpty ? orderedUnique(currentSpotModelIDs + load.failedModelIDs) : orderedUnique(requestedModelIDs)
            let availableSpotModelIDs = orderedUnique(chosenModelIDs + currentSpotModelIDs + provider.availableModelIDs)
            modelIDsBySpot[spotID] = availableSpotModelIDs
            selectedModelIDsBySpot[spotID] = chosenModelIDs
            if persistSelection {
                usableModelIDs = availableSpotModelIDs
                selectedModelIDs = chosenModelIDs
            }
            selectedHour = closestHour(to: Date(), in: forecast)
            severeWeatherAlert = severeWeatherNotifier.evaluate(forecast, temperatureUnit: temperatureUnit)
            severeWeatherNotifier.evaluateCustomAlerts(forecast)
            persistWidgetSnapshot(savingForecastCache: true)
            if persistSelection {
                rememberRecentForecast(RecentForecast(
                    forecast: forecast,
                    modelForecasts: displayedModelForecasts,
                    availableModelIDs: availableSpotModelIDs,
                    selectedModelIDs: chosenModelIDs,
                    coordinateLocationName: coordinateLocationName
                ), for: recentKey, fetchedAt: Self.recentFetchDate(failedModelIDs: load.failedModelIDs))
            }
            analytics.log(.forecastLoadSucceeded(spotID: spotID, modelCount: displayedModelForecasts.count))
            return true
        } catch {
            guard !Task.isCancelled, !(error is CancellationError) else { return false }
            providerLimit = error as? ForecastProviderLimitError
            errorMessage = forecastErrorMessage(for: error)
            analytics.log(.forecastLoadFailed(spotID: spotID, reason: "\(error)"))
            analytics.recordError(error)
            return false
        }
    }

    func loadCoordinateForecast(
        coordinate: CLLocationCoordinate2D,
        locationName: String? = nil,
        modelIDs: [String]? = nil,
        forceRefresh: Bool = false
    ) async {
        let recentKey = RecentForecastCache<RecentForecast>.coordinateKey(latitude: coordinate.latitude, longitude: coordinate.longitude)
        if !forceRefresh, modelIDs?.isEmpty != false,
           showRecentForecast(for: recentKey, spotID: nil) == .fresh {
            return
        }
        loadGeneration += 1
        let generation = loadGeneration
        isLoading = true
        errorMessage = nil
        coordinateLocationName = locationName
        coordinateLocationRegion = nil
        displayedForecastSpotID = nil
        defer {
            if generation == loadGeneration {
                isLoading = false
            }
        }

        do {
            let provider = forecastProvider
            let knownModelIDs = orderedUnique((modelIDs ?? []).filter(provider.recognizes(modelID:)))
            let requestedModelIDs = knownModelIDs.isEmpty ? provider.startingModelIDs : knownModelIDs
            let availableCoordinateModelIDs = orderedUnique(requestedModelIDs + provider.availableModelIDs)
            let location = ForecastLocation(
                latitude: coordinate.latitude,
                longitude: coordinate.longitude,
                name: locationName ?? ""
            )
            let load = try await provider.loadModelForecasts(at: location, modelIDs: requestedModelIDs)
            providerLimit = load.limits.first
            let coordinateForecasts = load.forecasts.filter { !$0.availableForecastHours.isEmpty }
            try Task.checkCancellation()
            guard !coordinateForecasts.isEmpty else { throw CustomError.notMappeable }
            forecast = coordinateForecasts.count == 1
                ? coordinateForecasts[0]
                : try SpotForecast.blended(coordinateForecasts)
            displayedModelForecasts = coordinateForecasts
            selectedModelIDs = knownModelIDs.isEmpty ? orderedUnique(coordinateForecasts.compactMap(\.model) + load.failedModelIDs) : requestedModelIDs
            // Keep all models reported for this coordinate available in the
            // picker; only selectedModelIDs controls which boxes are on.
            usableModelIDs = availableCoordinateModelIDs
            if let forecast {
                rememberRecentForecast(RecentForecast(
                    forecast: forecast,
                    modelForecasts: coordinateForecasts,
                    availableModelIDs: availableCoordinateModelIDs,
                    selectedModelIDs: selectedModelIDs,
                    coordinateLocationName: locationName
                ), for: recentKey, fetchedAt: Self.recentFetchDate(failedModelIDs: load.failedModelIDs))
            }
            selectedHour = forecast.flatMap { closestHour(to: Date(), in: $0) }
            severeWeatherAlert = forecast.flatMap { severeWeatherNotifier.evaluate($0, temperatureUnit: temperatureUnit) }
            if let forecast {
                severeWeatherNotifier.evaluateCustomAlerts(forecast)
            }
            persistWidgetSnapshot(savingForecastCache: true)
            analytics.log(.coordinateLocationSelected)
            await resolveCoordinateRegion(coordinate, generation: generation)
        } catch {
            guard !Task.isCancelled, !(error is CancellationError) else { return }
            providerLimit = error as? ForecastProviderLimitError
            errorMessage = forecastErrorMessage(for: error)
            analytics.log(.forecastLoadFailed(spotID: "coordinate", reason: "\(error)"))
            analytics.recordError(error)
        }
    }

    func refreshSavedPlaceRegions() async {
        guard await PlaceRegionResolver.refreshSavedRegions(in: savedMapLocationStore) else { return }
        savedMapLocations = savedMapLocationStore.load()
    }

    private func resolveCoordinateRegion(_ coordinate: CLLocationCoordinate2D, generation: Int) async {
        let saved = savedMapLocations.first {
            abs($0.latitude - coordinate.latitude) < 0.01 && abs($0.longitude - coordinate.longitude) < 0.01
        }
        if let saved, !ForecastLocationSubtitle.needsRegion(saved) { return }
        guard let region = await PlaceRegionResolver.region(for: coordinate), generation == loadGeneration else { return }
        coordinateLocationRegion = region
        if saved != nil { await refreshSavedPlaceRegions() }
        persistWidgetSnapshot()
    }

    var modelUpdates: [ForecastModelUpdate] {
        guard let lastUpdatedAt else { return [] }
        return displayedModelForecasts.compactMap { spot in
            guard let id = spot.model, id != SpotForecast.blendedModelID else { return nil }
            let name = modelNamesByID[id] ?? spot.forecast?.model_name ?? id
            return ForecastModelUpdate(id: id, name: name, updatedAt: min(spot.forecast?.retrievedAt ?? lastUpdatedAt, lastUpdatedAt))
        }
    }

    func forecastErrorMessage(for error: Error) -> String {
        if let error = error as? ForecastLocationError {
            return error.message
        }
        if let error = error as? ForecastProviderLimitError {
            return error.message
        }
#if DEBUG
        let nsError = error as NSError
        var details = [
            String(reflecting: error),
            "Domain: \(nsError.domain)",
            "Code: \(nsError.code)"
        ]
        if !error.localizedDescription.isEmpty { details.append("Description: \(error.localizedDescription)") }
        if !nsError.userInfo.isEmpty { details.append("Details: \(nsError.userInfo)") }
        return details.joined(separator: "\n")
#else
        return ""
#endif
    }

    private func closestHour(to date: Date, in forecast: SpotForecast) -> String? {
        forecast.availableForecastHours.last(where: {
            (forecast.forecastDate(hour: $0) ?? .distantFuture) <= date
        }) ?? forecast.availableForecastHours.first
    }

    private func orderedUnique(_ modelIDs: [String]) -> [String] {
        var seen = Set<String>()
        return modelIDs.filter { seen.insert($0).inserted }
    }
}
#endif
