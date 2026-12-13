import Foundation

public enum ForecastPlaceName {
    public static func compact(_ name: String) -> String {
        var parts = name.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard parts.count > 1 else { return name }
        if parts[0].contains(where: \.isNumber) {
            parts.removeFirst()
        }
        let cleaned = parts
            .map { $0.split(separator: " ").filter { !isPostalCode($0) }.joined(separator: " ") }
            .filter { !$0.isEmpty }
        return cleaned.isEmpty ? name : cleaned.joined(separator: ", ")
    }

    static func isPostalCode<S: StringProtocol>(_ word: S) -> Bool {
        word.count >= 3
            && word.contains(where: \.isNumber)
            && word.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" }
    }
}
