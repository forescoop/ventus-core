import Foundation
import Synchronization

public struct ForecastProviderOption: Sendable, Identifiable {
    public let id: String
    public let name: String
    public let make: @Sendable () -> any ForecastProviding

    public init(id: String, name: String, make: @escaping @Sendable () -> any ForecastProviding) {
        self.id = id
        self.name = name
        self.make = make
    }
}

public enum ForecastProviderRegistry {
    public static let disabledKey = "forecastProviders.disabled"
    public static let didChange = Notification.Name("ForecastProviderRegistry.didChange")

    public static var store: UserDefaults { VentusAppGroup.defaults }

    private static let registered = Mutex<[ForecastProviderOption]>([])

    public static func register(_ option: ForecastProviderOption) {
        registered.withLock { options in
            if let index = options.firstIndex(where: { $0.id == option.id }) {
                options[index] = option
            } else {
                options.append(option)
            }
        }
    }

#if DEBUG
    private static let developmentOptions = Mutex<[ForecastProviderOption]>([])

    public static func registerDevelopmentProvider(_ option: ForecastProviderOption) {
        developmentOptions.withLock { options in
            if let index = options.firstIndex(where: { $0.id == option.id }) {
                options[index] = option
            } else {
                options.append(option)
            }
        }
    }

    static func removeAllProviders() {
        registered.withLock { $0.removeAll() }
        developmentOptions.withLock { $0.removeAll() }
    }
#endif

    public static var options: [ForecastProviderOption] {
        let regular = registered.withLock { $0 }
#if DEBUG
        let development = developmentOptions.withLock { $0 }.filter { option in !regular.contains { $0.id == option.id } }
        return regular + development
#else
        return regular
#endif
    }

    public static var allowsChoosingProviders: Bool { options.count > 1 }

    public static func enabledOptions(in defaults: UserDefaults = store) -> [ForecastProviderOption] {
        let disabled = Set(defaults.stringArray(forKey: disabledKey) ?? [])
        let all = options
        let enabled = all.filter { !disabled.contains($0.id) }
        return enabled.isEmpty ? all : enabled
    }

    public static func isEnabled(_ id: String, in defaults: UserDefaults = store) -> Bool {
        enabledOptions(in: defaults).contains { $0.id == id }
    }

    public static func setEnabled(_ id: String, _ enabled: Bool, in defaults: UserDefaults = store) {
        guard options.contains(where: { $0.id == id }), isEnabled(id, in: defaults) != enabled else { return }
        var disabled = Set(defaults.stringArray(forKey: disabledKey) ?? [])
        if enabled {
            disabled.remove(id)
        } else {
            guard enabledOptions(in: defaults).count > 1 else { return }
            disabled.insert(id)
        }
        defaults.set(disabled.sorted(), forKey: disabledKey)
        NotificationCenter.default.post(name: didChange, object: nil)
    }

    public static func current(in defaults: UserDefaults) -> any ForecastProviding {
        let enabled = enabledOptions(in: defaults)
        switch enabled.count {
        case 0: return UnavailableForecastProvider()
        case 1: return enabled[0].make()
        default: return CombinedForecastProvider(providers: enabled.map { $0.make() })
        }
    }

    public static var current: any ForecastProviding { current(in: store) }
}

public enum ForecastProviderError: Error, Equatable {
    case noProviderRegistered
}

public struct UnavailableForecastProvider: ForecastProviding {
    public init() {}
    public var providerName: String { "No provider" }
    public var availableModels: [ForecastModelInfo] { [] }
    public var defaultModelIDs: [String] { [] }
    public func forecast(at location: ForecastLocation, modelIDs: [String]) async throws -> SpotForecast? { throw ForecastProviderError.noProviderRegistered }
    public func modelForecasts(at location: ForecastLocation, modelIDs: [String]) async throws -> [SpotForecast] { throw ForecastProviderError.noProviderRegistered }
    public func searchPlaces(_ query: String) async throws -> [ForecastLocation] { throw ForecastProviderError.noProviderRegistered }
}
