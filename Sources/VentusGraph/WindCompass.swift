import Foundation

public enum WindCompass {
    private static let points = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]

    public static func letters(for degrees: Double, locale: Locale = Locale(identifier: "en")) -> String {
        guard degrees.isFinite else { return "—" }
        let turn = degrees.truncatingRemainder(dividingBy: 360)
        let normalized = turn < 0 ? turn + 360 : turn
        let point = points[Int((normalized / 22.5).rounded()) % points.count]
        switch locale.language.languageCode?.identifier {
        case "es", "fr", "pt": return point.replacingOccurrences(of: "W", with: "O")
        case "de": return point.replacingOccurrences(of: "E", with: "O")
        default: return point
        }
    }
}
