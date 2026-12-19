import Foundation
import Synchronization

public struct ForecastProviderRemoteLogo: Sendable, Equatable {
    public let lightURL: URL
    public let darkURL: URL?
    public let link: URL?

    public init(lightURL: URL, darkURL: URL? = nil, link: URL? = nil) {
        self.lightURL = lightURL
        self.darkURL = darkURL
        self.link = link
    }

    public func imageURL(isDark: Bool) -> URL {
        isDark ? darkURL ?? lightURL : lightURL
    }
}

public struct ForecastProviderLogo: Sendable {
    public let imageName: String?
    public let darkImageName: String?
    public let bundle: Bundle
    public let link: URL
    public let accessibilityLabel: String
    public let title: String?
    public let remote: (@Sendable () async -> ForecastProviderRemoteLogo?)?

    public init(imageName: String, darkImageName: String? = nil, bundle: Bundle, link: URL, accessibilityLabel: String, title: String? = nil) {
        self.imageName = imageName
        self.darkImageName = darkImageName
        self.bundle = bundle
        self.link = link
        self.accessibilityLabel = accessibilityLabel
        self.title = title
        remote = nil
    }

    public init(link: URL, accessibilityLabel: String, remote: @escaping @Sendable () async -> ForecastProviderRemoteLogo?) {
        imageName = nil
        darkImageName = nil
        bundle = .main
        self.link = link
        self.accessibilityLabel = accessibilityLabel
        title = nil
        self.remote = remote
    }

    public var isRemote: Bool { remote != nil }

    public func loadRemote() async -> ForecastProviderRemoteLogo? {
        await remote?()
    }

    public func destination(for remoteLogo: ForecastProviderRemoteLogo?) -> URL {
        remoteLogo?.link ?? link
    }

    public func imageName(isDark: Bool) -> String? {
        isDark ? darkImageName ?? imageName : imageName
    }
}

public struct ForecastProviderOption: Sendable, Identifiable {
    public let id: String
    public let name: String
    public let requiresAPIKey: Bool
    public let acceptsAPIKey: Bool
    public let isMixable: Bool
    public let apiKeyURL: URL?
    public let logo: ForecastProviderLogo?
    public let usage: (@Sendable () -> ForecastProviderUsage?)?
    public let make: @Sendable () -> any ForecastProviding

    public init(
        id: String,
        name: String,
        requiresAPIKey: Bool = false,
        acceptsAPIKey: Bool = false,
        isMixable: Bool = true,
        apiKeyURL: URL? = nil,
        logo: ForecastProviderLogo? = nil,
        usage: (@Sendable () -> ForecastProviderUsage?)? = nil,
        make: @escaping @Sendable () -> any ForecastProviding
    ) {
        self.id = id
        self.name = name
        self.requiresAPIKey = requiresAPIKey
        self.acceptsAPIKey = acceptsAPIKey
        self.isMixable = isMixable
        self.apiKeyURL = apiKeyURL
        self.logo = logo
        self.usage = usage
        self.make = make
    }

    public var showsAPIKeyField: Bool { requiresAPIKey || acceptsAPIKey }
}

public enum ForecastProviderRegistry {
    public static let disabledKey = "forecastProviders.disabled"
    public static let enabledKey = "forecastProviders.enabled"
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
        let disabled = RemoteSettings.live.disabledProviderIDs
        return disabled.isEmpty ? allOptions : allOptions.filter { !disabled.contains($0.id) }
    }

    static func remotelyDisabledOptions(in defaults: UserDefaults = store) -> [ForecastProviderOption] {
        let remote = RemoteSettings.live.disabledProviderIDs
        let off = Set(defaults.stringArray(forKey: disabledKey) ?? [])
        let optedIn = Set(defaults.stringArray(forKey: enabledKey) ?? [])
        return allOptions.filter { option in
            remote.contains(option.id) && (option.requiresAPIKey
                ? optedIn.contains(option.id) && ForecastProviderKeys.hasAPIKey(for: option.id)
                : !off.contains(option.id))
        }
    }

    static var allOptions: [ForecastProviderOption] {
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
        let all = options
        let regular = enabledRegularIDs(in: defaults, options: all)
        let optedIn = Set(defaults.stringArray(forKey: enabledKey) ?? [])
        return all.filter { option in
            option.requiresAPIKey
                ? optedIn.contains(option.id) && ForecastProviderKeys.hasAPIKey(for: option.id)
                : regular.contains(option.id)
        }
    }

    public static func isEnabled(_ id: String, in defaults: UserDefaults = store) -> Bool {
        guard let option = options.first(where: { $0.id == id }) else { return false }
        if option.requiresAPIKey {
            return (defaults.stringArray(forKey: enabledKey) ?? []).contains(id)
        }
        return enabledRegularIDs(in: defaults, options: options).contains(id)
    }

    public static func toggledOnIDs(in defaults: UserDefaults = store) -> Set<String> {
        Set(options.map(\.id).filter { isEnabled($0, in: defaults) })
    }

    public static func canDisable(_ id: String, in defaults: UserDefaults = store) -> Bool {
        guard let option = options.first(where: { $0.id == id }) else { return false }
        return option.requiresAPIKey || enabledRegularIDs(in: defaults, options: options) != [id]
    }

    public static func setEnabled(_ id: String, _ enabled: Bool, in defaults: UserDefaults = store) {
        guard let option = options.first(where: { $0.id == id }), isEnabled(id, in: defaults) != enabled else { return }
        if option.requiresAPIKey {
            var optedIn = Set(defaults.stringArray(forKey: enabledKey) ?? [])
            if enabled {
                optedIn.insert(id)
            } else {
                optedIn.remove(id)
            }
            defaults.set(optedIn.sorted(), forKey: enabledKey)
        } else {
            var disabled = Set(defaults.stringArray(forKey: disabledKey) ?? [])
            if enabled {
                disabled.remove(id)
            } else {
                guard canDisable(id, in: defaults) else { return }
                disabled.insert(id)
            }
            defaults.set(disabled.sorted(), forKey: disabledKey)
        }
        NotificationCenter.default.post(name: didChange, object: nil)
    }

    public static func optionsNeedingKey() -> [ForecastProviderOption] {
        options.filter { $0.requiresAPIKey && !ForecastProviderKeys.hasAPIKey(for: $0.id) }
    }

    public static func isMixable(modelID: String) -> Bool {
        let unmixable = allOptions.filter { !$0.isMixable }
        guard !unmixable.isEmpty else { return true }
        return !unmixable.contains { $0.make().recognizes(modelID: modelID) }
    }

    public static func reachedLimit(forModelID modelID: String, now: Date = .now) -> ForecastProviderLimitError? {
        for option in allOptions {
            guard let usage = option.usage?(), usage.limit > 0, usage.calls >= usage.limit,
                  option.make().recognizes(modelID: modelID) else { continue }
            return ForecastProviderLimitError(
                providerID: option.id,
                providerName: option.name,
                dailyLimit: usage.limit,
                resetsAt: ForecastProviderLimitError.nextUTCMidnight(after: now)
            )
        }
        return nil
    }

    public static func logoOptions(forModelIDs modelIDs: [String]) -> [ForecastProviderOption] {
        let ids = Set(modelIDs)
        guard !ids.isEmpty else { return [] }
        return allOptions.filter { option in
            guard option.logo != nil else { return false }
            let provider = option.make()
            return ids.contains { provider.recognizes(modelID: $0) }
        }
    }

    private static func enabledRegularIDs(in defaults: UserDefaults, options all: [ForecastProviderOption]) -> [String] {
        let disabled = Set(defaults.stringArray(forKey: disabledKey) ?? [])
        let regular = all.filter { !$0.requiresAPIKey }.map(\.id)
        let enabled = regular.filter { !disabled.contains($0) }
        guard enabled.isEmpty else { return enabled }
        return regular.contains(RemoteSettings.alwaysOnProviderID) ? [RemoteSettings.alwaysOnProviderID] : regular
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
