import Foundation
import Synchronization

public enum ForecastTimeFormat {
    public enum Style: String, CaseIterable, Sendable {
        case time
        case compactTime
        case compactHour
        case dayMonthTime
    }

    private static let formatters = Mutex<[String: DateFormatter]>([:])

    public static var deviceHourCycle: Locale.HourCycle {
        Locale.autoupdatingCurrent.hourCycle
    }

    public static func locale(_ language: Locale, hourCycle: Locale.HourCycle? = deviceHourCycle) -> Locale {
        guard let hourCycle else { return language }
        var components = Locale.Components(locale: language)
        components.hourCycle = hourCycle
        return Locale(components: components)
    }

    public static func uses24HourClock(locale: Locale) -> Bool {
        !localizedPattern("j", locale: locale).contains("a")
    }

    public static func zoneLabel(_ timeZone: TimeZone, at date: Date = .now) -> String {
        let seconds = timeZone.secondsFromGMT(for: date)
        guard seconds != 0 else { return "GMT" }
        let minutes = abs(seconds) / 60
        let sign = seconds < 0 ? "-" : "+"
        return minutes % 60 == 0
            ? "GMT\(sign)\(minutes / 60)"
            : String(format: "GMT%@%d:%02d", sign, minutes / 60, minutes % 60)
    }

    public static func pattern(for style: Style, locale: Locale) -> String {
        switch style {
        case .time:
            localizedPattern("jmm", locale: locale)
        case .compactTime:
            uses24HourClock(locale: locale)
                ? localizedPattern("jmm", locale: locale)
                : narrowDayPeriod(localizedPattern("jmm", locale: locale))
        case .compactHour:
            uses24HourClock(locale: locale)
                ? "H'h'"
                : narrowDayPeriod(localizedPattern("j", locale: locale))
        case .dayMonthTime:
            localizedPattern("ddMMjmm", locale: locale)
        }
    }

    public static func string(
        from date: Date,
        style: Style = .time,
        timeZone: TimeZone = .current,
        locale language: Locale = .autoupdatingCurrent,
        hourCycle: Locale.HourCycle? = deviceHourCycle
    ) -> String {
        let locale = locale(language, hourCycle: hourCycle)
        let key = "\(style.rawValue)|\(locale.identifier)|\(timeZone.identifier)"
        return formatters.withLock { cache in
            let formatter = cache[key] ?? makeFormatter(style: style, locale: locale, timeZone: timeZone)
            cache[key] = formatter
            return formatter.string(from: date)
        }
    }

    private static func makeFormatter(style: Style, locale: Locale, timeZone: TimeZone) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.dateFormat = pattern(for: style, locale: locale)
        return formatter
    }

    private static func localizedPattern(_ template: String, locale: Locale) -> String {
        DateFormatter.dateFormat(fromTemplate: template, options: 0, locale: locale) ?? template
    }

    private static func narrowDayPeriod(_ pattern: String) -> String {
        pattern.replacingOccurrences(of: "\\s*a+\\s*", with: "aaaaa", options: .regularExpression)
    }
}
