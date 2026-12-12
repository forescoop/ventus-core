import Foundation

public struct CombinedForecastProvider: ForecastProviding {
    public let providers: [any ForecastProviding]

    public init(providers: [any ForecastProviding]) {
        self.providers = providers
    }

    public var providerName: String { providers.map(\.providerName).joined(separator: " + ") }
    public var providerShortName: String { providers.map(\.providerShortName).joined(separator: " · ") }

    public var modelGroups: [ForecastModelGroup] {
        var seen = Set<String>()
        return providers.flatMap(\.modelGroups).compactMap { group in
            let models = group.models.filter { seen.insert($0.id).inserted }
            return models.isEmpty ? nil : ForecastModelGroup(name: group.name, shortName: group.shortName, models: models)
        }
    }

    public var availableModels: [ForecastModelInfo] { modelGroups.flatMap(\.models) }

    public var defaultModelIDs: [String] {
        let available = Set(availableModelIDs)
        var seen = Set<String>()
        return providers.flatMap(\.defaultModelIDs).filter { available.contains($0) && seen.insert($0).inserted }
    }

    func owner(of modelID: String) -> Int? {
        providers.firstIndex { $0.model(id: modelID) != nil } ?? providers.firstIndex { $0.recognizes(modelID: modelID) }
    }

    public func recognizes(modelID: String) -> Bool { owner(of: modelID) != nil }

    public func sourceShortNames(for modelIDs: [String]) -> [String] {
        let owners = Set((modelIDs.isEmpty ? defaultModelIDs : modelIDs).compactMap(owner(of:)))
        let used = providers.indices.filter(owners.contains).map { providers[$0].providerShortName }
        return used.isEmpty ? Array(providers.prefix(1).map(\.providerShortName)) : used
    }

    public func forecast(at location: ForecastLocation, modelIDs: [String]) async throws -> SpotForecast? {
        let forecasts = try await modelForecasts(at: location, modelIDs: modelIDs)
        guard let first = forecasts.first else { return nil }
        return forecasts.count == 1 ? first : try SpotForecast.blended(forecasts) ?? first
    }

    public func modelForecasts(at location: ForecastLocation, modelIDs: [String]) async throws -> [SpotForecast] {
        var requests = [Int: [String]]()
        for id in modelIDs {
            guard let index = owner(of: id) else { continue }
            requests[index, default: []].append(id)
        }
        let results = await withTaskGroup(of: (Int, Result<[SpotForecast], Error>).self) { group in
            for (index, ids) in requests {
                let provider = providers[index]
                group.addTask {
                    do { return (index, .success(try await provider.modelForecasts(at: location, modelIDs: ids))) }
                    catch { return (index, .failure(error)) }
                }
            }
            var collected = [Int: Result<[SpotForecast], Error>]()
            for await (index, result) in group { collected[index] = result }
            return collected
        }
        var forecasts = [SpotForecast]()
        var firstError: Error?
        for index in results.keys.sorted() {
            switch results[index] {
            case .success(let values): forecasts.append(contentsOf: values)
            case .failure(let error): firstError = firstError ?? error
            case nil: break
            }
        }
        if forecasts.isEmpty, let firstError { throw firstError }
        let order = Dictionary(modelIDs.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        return forecasts.enumerated().sorted { lhs, rhs in
            let left = lhs.element.model.flatMap { order[$0] } ?? Int.max
            let right = rhs.element.model.flatMap { order[$0] } ?? Int.max
            return left == right ? lhs.offset < rhs.offset : left < right
        }.map(\.element)
    }

    public func searchPlaces(_ query: String) async throws -> [ForecastLocation] {
        var lastError: Error?
        for provider in providers {
            do { return try await provider.searchPlaces(query) } catch { lastError = error }
        }
        if let lastError { throw lastError }
        return []
    }
}
