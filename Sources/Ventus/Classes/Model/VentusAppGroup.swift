import Foundation

public enum VentusAppGroup {
    public static let defaultIdentifier = "group.org.forescoop.shared"

    public static let identifier: String = identifier(from: Bundle.main.object(forInfoDictionaryKey: "VentusAppGroup"))

    public static var defaults: UserDefaults { UserDefaults(suiteName: identifier) ?? .standard }

    static func identifier(from value: Any?) -> String {
        guard let text = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty, !text.contains("$(") else { return defaultIdentifier }
        return text
    }
}
