import Foundation

enum ForecastFreshness {
    static var maxAge: TimeInterval { TimeInterval(RemoteSettings.current.forecastFreshnessMinutes) * 60 }
    static var backgroundInterval: TimeInterval { max(30 * 60, maxAge) }
    static var storedMaxAge: TimeInterval { TimeInterval(RemoteSettings.current.storedMaxAgeHours) * 3_600 }
    static var storedLimit: Int { RemoteSettings.current.recentForecastsKept }
    static let watchStoredLimit = 5
}

struct RecentForecastCache<Value> {
    struct Entry {
        let value: Value
        let fetchedAt: Date
    }

    private var entries: [String: Entry] = [:]

    mutating func store(_ value: Value, for key: String, fetchedAt: Date = .now) {
        entries[key] = Entry(value: value, fetchedAt: fetchedAt)
    }

    func fresh(for key: String, now: Date = .now, maxAge: TimeInterval = ForecastFreshness.maxAge) -> Entry? {
        guard let entry = entries[key], now.timeIntervalSince(entry.fetchedAt) < maxAge, entry.fetchedAt <= now else {
            return nil
        }
        return entry
    }

    mutating func removeAll() {
        entries.removeAll()
    }

    static func spotKey(_ spotID: String) -> String { "spot:\(spotID)" }

    static func coordinateKey(latitude: Double, longitude: Double) -> String {
        String(format: "coordinate:%.4f,%.4f", latitude, longitude)
    }
}
