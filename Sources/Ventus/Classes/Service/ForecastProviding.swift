import Foundation

public struct ForecastLocation: Sendable, Hashable, Codable {
    public let latitude: Double
    public let longitude: Double
    public let name: String
    public let region: String?
    public let country: String?
    public let timeZone: String?
    public let spotID: String?

    public init(latitude: Double, longitude: Double, name: String, region: String? = nil, country: String? = nil, timeZone: String? = nil, spotID: String? = nil) {
        self.latitude = latitude
        self.longitude = longitude
        self.name = name
        self.region = region
        self.country = country
        self.timeZone = timeZone
        self.spotID = spotID
    }

    public var id: String { Self.id(latitude: latitude, longitude: longitude) }

    public static func id(latitude: Double, longitude: Double) -> String {
        String(format: "%.4f,%.4f", latitude, longitude)
    }

    public var subtitle: String {
        [region, country].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: ", ")
    }
}

public struct ForecastModelInfo: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String
    public let provider: String
    public let summary: String?

    public init(id: String, name: String, provider: String, summary: String? = nil) {
        self.id = id
        self.name = name
        self.provider = provider
        self.summary = summary
    }
}

public struct ForecastModelGroup: Sendable, Equatable, Identifiable {
    public let name: String
    public let shortName: String
    public let models: [ForecastModelInfo]

    public init(name: String, shortName: String? = nil, models: [ForecastModelInfo]) {
        self.name = name
        self.shortName = shortName ?? ForecastModelGroup.initials(of: name)
        self.models = models
    }

    public static func initials(of name: String) -> String {
        name.split { !$0.isLetter }.compactMap(\.first).map { String($0).uppercased() }.joined()
    }

    public var id: String { name }
}

/// The forecasts a load returned, and the models left out because their
/// provider failed while another provider answered.
public struct ForecastModelLoad: Sendable {
    public let forecasts: [SpotForecast]
    public let failedModelIDs: [String]
    public let limits: [ForecastProviderLimitError]

    public init(forecasts: [SpotForecast], failedModelIDs: [String] = [], limits: [ForecastProviderLimitError] = []) {
        self.forecasts = forecasts
        self.failedModelIDs = failedModelIDs
        self.limits = limits
    }
}

public struct ForecastProviderLimitError: Error, Equatable, Sendable {
    public let providerID: String
    public let providerName: String
    public let dailyLimit: Int
    public let resetsAt: Date

    public init(providerID: String, providerName: String, dailyLimit: Int, resetsAt: Date) {
        self.providerID = providerID
        self.providerName = providerName
        self.dailyLimit = dailyLimit
        self.resetsAt = resetsAt
    }

    public static func nextUTCMidnight(after date: Date = .now) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        let start = calendar.startOfDay(for: date)
        return calendar.date(byAdding: .day, value: 1, to: start) ?? date.addingTimeInterval(86_400)
    }

    public var message: String {
        "Your %1$@ key has no calls left today (%2$lld a day). They reset at %3$@.".localized(formatArguments: [
            providerName,
            dailyLimit,
            resetsAt.formatted(date: .omitted, time: .shortened)
        ])
    }
}

public struct ForecastProviderUsage: Equatable, Sendable {
    public let calls: Int
    public let limit: Int

    public init(calls: Int, limit: Int) {
        self.calls = calls
        self.limit = limit
    }

    public var text: String {
        "%1$lld of %2$lld calls today".localized(formatArguments: [calls, limit])
    }
}

public protocol ForecastProviding: Sendable {
    var providerName: String { get }
    var providerShortName: String { get }
    var availableModels: [ForecastModelInfo] { get }
    var modelGroups: [ForecastModelGroup] { get }
    var defaultModelIDs: [String] { get }
    func forecast(at location: ForecastLocation, modelIDs: [String]) async throws -> SpotForecast?
    func modelForecasts(at location: ForecastLocation, modelIDs: [String]) async throws -> [SpotForecast]
    func loadModelForecasts(at location: ForecastLocation, modelIDs: [String]) async throws -> ForecastModelLoad
    func searchPlaces(_ query: String) async throws -> [ForecastLocation]
    func recognizes(modelID: String) -> Bool
    func sourceShortNames(for modelIDs: [String]) -> [String]
}

public extension ForecastProviding {
    func model(id: String) -> ForecastModelInfo? {
        availableModels.first { $0.id == id }
    }

    var availableModelIDs: [String] { availableModels.map(\.id) }

    var startingModelIDs: [String] {
        let remote = RemoteSettings.current.mixModelIDs.filter { model(id: $0) != nil }
        return remote.isEmpty ? defaultModelIDs : remote
    }

    var visibleModelGroups: [ForecastModelGroup] {
        let hidden = RemoteSettings.current.hiddenModelIDs
        guard !hidden.isEmpty else { return modelGroups }
        return modelGroups.compactMap { group in
            let models = group.models.filter { !hidden.contains($0.id) }
            return models.isEmpty ? nil : ForecastModelGroup(name: group.name, shortName: group.shortName, models: models)
        }
    }

    func recognizes(modelID: String) -> Bool { model(id: modelID) != nil }

    var providerShortName: String { ForecastModelGroup.initials(of: providerName) }

    var modelGroups: [ForecastModelGroup] { [ForecastModelGroup(name: providerName, shortName: providerShortName, models: availableModels)] }

    func sourceShortNames(for modelIDs: [String]) -> [String] { [providerShortName] }

    func loadModelForecasts(at location: ForecastLocation, modelIDs: [String]) async throws -> ForecastModelLoad {
        ForecastModelLoad(forecasts: try await modelForecasts(at: location, modelIDs: modelIDs))
    }
}
