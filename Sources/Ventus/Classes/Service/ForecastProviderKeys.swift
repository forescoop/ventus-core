import Foundation
import Security
import Synchronization

public protocol ForecastProviderKeyStoring: Sendable {
    func key(for id: String) -> String?
    func setKey(_ key: String?, for id: String)
}

public final class InMemoryForecastProviderKeyStore: ForecastProviderKeyStoring {
    private let keys = Mutex<[String: String]>([:])

    public init(_ keys: [String: String] = [:]) {
        self.keys.withLock { $0 = keys }
    }

    public func key(for id: String) -> String? {
        keys.withLock { $0[id] }
    }

    public func setKey(_ key: String?, for id: String) {
        keys.withLock { $0[id] = key }
    }
}

public struct KeychainForecastProviderKeyStore: ForecastProviderKeyStoring {
    public static let service = "org.forescoop.ventus.provider-keys"

    public let accessGroup: String?

    public init(accessGroup: String? = nil) {
        self.accessGroup = accessGroup
    }

    private func query(for id: String) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: id,
            kSecUseDataProtectionKeychain as String: true,
        ]
        if let accessGroup { query[kSecAttrAccessGroup as String] = accessGroup }
        return query
    }

    public func key(for id: String) -> String? {
        var query = query(for: id)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public func setKey(_ key: String?, for id: String) {
        let query = query(for: id)
        guard let key, let data = key.data(using: .utf8) else {
            SecItemDelete(query as CFDictionary)
            return
        }
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        if SecItemUpdate(query as CFDictionary, attributes as CFDictionary) == errSecItemNotFound {
            SecItemAdd(query.merging(attributes) { _, new in new } as CFDictionary, nil)
        }
    }
}

public enum ForecastProviderKeys {
    private static let storage = Mutex<any ForecastProviderKeyStoring>(KeychainForecastProviderKeyStore())
    private static let cache = Mutex<[String: String]>([:])

    public static var store: any ForecastProviderKeyStoring {
        get { storage.withLock { $0 } }
        set {
            storage.withLock { $0 = newValue }
            cache.withLock { $0.removeAll() }
        }
    }

    public static func apiKey(for id: String) -> String? {
        if let cached = cache.withLock({ $0[id] }) { return cached }
        guard let key = store.key(for: id)?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty else { return nil }
        cache.withLock { $0[id] = key }
        return key
    }

    public static func hasAPIKey(for id: String) -> Bool {
        apiKey(for: id) != nil
    }

    public static func setAPIKey(_ key: String?, for id: String) {
        let trimmed = key?.trimmingCharacters(in: .whitespacesAndNewlines)
        store.setKey(trimmed?.isEmpty == false ? trimmed : nil, for: id)
        cache.withLock { _ = $0.removeValue(forKey: id) }
        NotificationCenter.default.post(name: ForecastProviderRegistry.didChange, object: nil)
    }
}
