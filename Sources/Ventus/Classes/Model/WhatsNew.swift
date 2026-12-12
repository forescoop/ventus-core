import Foundation

public struct WhatsNew: Decodable, Sendable, Equatable {
    public let version: String
    public let next: String
    public let new: [[String: String]]
    public let soon: [[String: String]]

    public static let current: WhatsNew? = {
        guard let url = Bundle.ventus.url(forResource: "whats-new", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WhatsNew.self, from: data)
    }()

    public static var language: String {
        String((AppLanguageStore.currentLocale.language.languageCode?.identifier ?? "en").prefix(2))
    }

    public func newItems(language: String = WhatsNew.language) -> [String] {
        Self.texts(new, language: language)
    }

    public func soonItems(language: String = WhatsNew.language) -> [String] {
        Self.texts(soon, language: language)
    }

    static func texts(_ items: [[String: String]], language: String) -> [String] {
        items.compactMap { $0[language] ?? $0["en"] }
    }
}
