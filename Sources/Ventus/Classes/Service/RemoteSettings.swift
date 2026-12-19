import Foundation
import Synchronization

public struct RemoteBanner: Equatable, Sendable {
    public enum Severity: String, Sendable { case info, warning, critical }

    public let id: String
    public let title: String
    public let text: String
    public let link: URL?
    public let severity: Severity
    public let platforms: Set<String>
    public let minVersion: String?
    public let maxVersion: String?

    public func applies(to platform: String, version: String) -> Bool {
        if !platforms.isEmpty, !platforms.contains(platform) { return false }
        if let minVersion, RemoteSettings.compareVersions(version, minVersion) < 0 { return false }
        if let maxVersion, RemoteSettings.compareVersions(version, maxVersion) > 0 { return false }
        return true
    }
}

public struct RemoteSettings: Equatable, Sendable {
    public static let alwaysOnProviderID = "open-meteo"
    public static let keys = ["minimum_version", "message_banner", "forecast_models", "features", "tuning", "links"]
    public static let didChange = Notification.Name("RemoteSettings.didChange")

    public var minimumVersion: String?
    public var banner: RemoteBanner?
    public var defaultModelID: String?
    public var mixModelIDs = [String]()
    public var hiddenModelIDs = Set<String>()
    public var isVentusMixEnabled = true
    public var disabledProviderIDs = Set<String>()
    public var forecastFreshnessMinutes = 30
    public var storedMaxAgeHours = 24
    public var recentForecastsKept = 20
    public var modelsHelpURL = URL(string: "https://open-meteo.com/en/docs")!
    public var appStoreURL = VentusStoreLinks.appStore

    public init() {}

    public static var platform: String {
#if os(macOS)
        "macos"
#elseif os(tvOS)
        "tvos"
#elseif os(watchOS)
        "watchos"
#elseif os(visionOS)
        "visionos"
#else
        "ios"
#endif
    }

    public static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    public func requiresUpdate(version: String) -> Bool {
        guard let minimumVersion, !version.isEmpty else { return false }
        return Self.compareVersions(version, minimumVersion) < 0
    }

    public func banner(forVersion version: String, platform: String = Self.platform) -> RemoteBanner? {
        guard let banner, banner.applies(to: platform, version: version) else { return nil }
        return banner
    }

    func withImmediateValues(from other: RemoteSettings) -> RemoteSettings {
        var merged = self
        merged.minimumVersion = other.minimumVersion
        merged.banner = other.banner
        merged.disabledProviderIDs = other.disabledProviderIDs
        return merged
    }

    public static func compareVersions(_ lhs: String, _ rhs: String) -> Int {
        let left = lhs.split(separator: ".").map { Int($0) ?? 0 }
        let right = rhs.split(separator: ".").map { Int($0) ?? 0 }
        for index in 0..<max(left.count, right.count) {
            let first = index < left.count ? left[index] : 0
            let second = index < right.count ? right[index] : 0
            if first != second { return first < second ? -1 : 1 }
        }
        return 0
    }

    public static func parse(_ values: [String: String], platform: String = Self.platform) -> RemoteSettings {
        func json(_ key: String) -> RemoteJSON? { values[key].flatMap(RemoteJSON.init) }
        var settings = RemoteSettings()
        settings.minimumVersion = json("minimum_version")?.string(platform).flatMap { isVersion($0) ? $0 : nil }
        settings.banner = json("message_banner").flatMap(banner)
        if let models = json("forecast_models") {
            settings.defaultModelID = models.string("default").flatMap { isModelID($0) ? $0 : nil }
            settings.mixModelIDs = models.strings("mix", where: isAnyModelID) ?? []
            settings.hiddenModelIDs = Set(models.strings("hidden", where: isAnyModelID) ?? [])
        }
        if let features = json("features") {
            settings.isVentusMixEnabled = features.bool("ventusMix") ?? settings.isVentusMixEnabled
            settings.disabledProviderIDs = features.disabledIDs("providers").subtracting([alwaysOnProviderID])
        }
        if let tuning = json("tuning") {
            settings.forecastFreshnessMinutes = tuning.int("forecastFreshnessMinutes", in: 5...240) ?? settings.forecastFreshnessMinutes
            settings.storedMaxAgeHours = tuning.int("storedMaxAgeHours", in: 1...168) ?? settings.storedMaxAgeHours
            settings.recentForecastsKept = tuning.int("recentForecastsKept", in: 1...100) ?? settings.recentForecastsKept
        }
        if let links = json("links") {
            settings.modelsHelpURL = links.string("models").flatMap(httpsURL) ?? settings.modelsHelpURL
            settings.appStoreURL = links.string("appStore").flatMap(httpsURL).flatMap { $0.host() == "apps.apple.com" ? $0 : nil } ?? settings.appStoreURL
        }
        return settings
    }

    private static func banner(_ json: RemoteJSON) -> RemoteBanner? {
        let title = json.string("title") ?? ""
        let text = json.string("text") ?? ""
        guard !title.isEmpty || !text.isEmpty else { return nil }
        return RemoteBanner(
            id: json.string("id") ?? "\(title)|\(text)",
            title: title,
            text: text,
            link: json.string("link").flatMap(httpsURL),
            severity: json.string("severity").flatMap { RemoteBanner.Severity(rawValue: $0.lowercased()) } ?? .info,
            platforms: Set((json.strings("platforms") { _ in true } ?? []).map { $0.lowercased() }),
            minVersion: json.string("minVersion").flatMap { isVersion($0) ? $0 : nil },
            maxVersion: json.string("maxVersion").flatMap { isVersion($0) ? $0 : nil }
        )
    }

    private static func isModelID(_ value: String) -> Bool { value.wholeMatch(of: /[0-9]{1,5}/) != nil }
    private static func isAnyModelID(_ value: String) -> Bool { value.wholeMatch(of: /[A-Za-z0-9._-]{1,40}/) != nil }
    private static func isVersion(_ value: String) -> Bool { value.wholeMatch(of: /[0-9]+(\.[0-9]+){0,3}/) != nil }
    private static func httpsURL(_ value: String) -> URL? { VentusStoreLinks.validWebsite(value) }
}

public extension RemoteSettings {
    static let valuesKey = "remoteSettings.values"
    static let dismissedProvidersKey = "remoteSettings.dismissedProviders"

    private struct State {
        var current: RemoteSettings
        var live: RemoteSettings
    }

    private static let state = Mutex<State?>(nil)

    nonisolated(unsafe) static var store: UserDefaults = VentusAppGroup.defaults

    private static func loaded(_ state: inout State?) -> State {
        if let state { return state }
        let stored = parse(store.dictionary(forKey: valuesKey) as? [String: String] ?? [:])
        let loaded = State(current: stored, live: stored)
        state = loaded
        return loaded
    }

    static var current: RemoteSettings { state.withLock { loaded(&$0).current } }

    static var live: RemoteSettings { state.withLock { loaded(&$0).live } }

    static func apply(_ values: [String: String]) {
        let providersBefore = ForecastProviderRegistry.enabledOptions().map(\.id)
        let fetched = parse(values)
        let changed = state.withLock { state in
            var next = loaded(&state)
            let before = next.live
            next.live = next.current.withImmediateValues(from: fetched)
            state = next
            return next.live != before
        }
        store.set(values, forKey: valuesKey)
        let dismissed = store.stringArray(forKey: dismissedProvidersKey) ?? []
        store.set(dismissed.filter(fetched.disabledProviderIDs.contains), forKey: dismissedProvidersKey)
        guard changed else { return }
        NotificationCenter.default.post(name: didChange, object: nil)
        if ForecastProviderRegistry.enabledOptions().map(\.id) != providersBefore {
            NotificationCenter.default.post(name: ForecastProviderRegistry.didChange, object: nil)
        }
    }

    static func reload() {
        state.withLock { $0 = nil }
    }

    static func providersToAnnounce() -> [ForecastProviderOption] {
        let dismissed = Set(store.stringArray(forKey: dismissedProvidersKey) ?? [])
        return ForecastProviderRegistry.remotelyDisabledOptions().filter { !dismissed.contains($0.id) }
    }

    static func dismissProviders(_ ids: [String]) {
        let dismissed = Set(store.stringArray(forKey: dismissedProvidersKey) ?? []).union(ids)
        store.set(dismissed.sorted(), forKey: dismissedProvidersKey)
    }
}

private struct RemoteJSON {
    private let object: [String: Any]

    init?(_ raw: String) {
        guard let object = try? JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any] else { return nil }
        self.object = object
    }

    func string(_ key: String) -> String? {
        guard let value = (object[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }

    func bool(_ key: String) -> Bool? { Self.bool(object[key]) }

    func int(_ key: String, in range: ClosedRange<Int>) -> Int? {
        guard let number = object[key] as? NSNumber, Self.bool(number) == nil,
              let value = Int(exactly: number.doubleValue), range.contains(value) else { return nil }
        return value
    }

    func strings(_ key: String, where isValid: (String) -> Bool) -> [String]? {
        guard let values = object[key] as? [String], values.allSatisfy(isValid) else { return nil }
        return values
    }

    func disabledIDs(_ key: String) -> Set<String> {
        let flags = object[key] as? [String: Any] ?? [:]
        return Set(flags.filter { Self.bool($0.value) == false }.keys)
    }

    private static func bool(_ value: Any?) -> Bool? {
        guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else { return nil }
        return number.boolValue
    }
}
