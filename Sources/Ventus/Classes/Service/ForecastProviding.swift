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

    public init(forecasts: [SpotForecast], failedModelIDs: [String] = []) {
        self.forecasts = forecasts
        self.failedModelIDs = failedModelIDs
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

    func recognizes(modelID: String) -> Bool { model(id: modelID) != nil }

    var providerShortName: String { ForecastModelGroup.initials(of: providerName) }

    var modelGroups: [ForecastModelGroup] { [ForecastModelGroup(name: providerName, shortName: providerShortName, models: availableModels)] }

    func sourceShortNames(for modelIDs: [String]) -> [String] { [providerShortName] }

    func loadModelForecasts(at location: ForecastLocation, modelIDs: [String]) async throws -> ForecastModelLoad {
        ForecastModelLoad(forecasts: try await modelForecasts(at: location, modelIDs: modelIDs))
    }
}
