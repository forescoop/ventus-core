//
//  MacHourStepper.swift
//  Ventus package
//
//  The hour picker in the Mac window's toolbar (#578). Every view reads the
//  same selected hour, so changing it here moves the dashboard, grid, graph,
//  map and inspector together.
//

#if os(macOS)
import SwiftUI

struct MacHourStepper: View {
    let forecast: SpotForecast
    @Binding var selectedHour: String?
    let hourStep: Int
    @Environment(\.locale) private var locale

    static func hours(in forecast: SpotForecast, step: Int) -> [String] {
        forecast.steppedForecastHours(anchorHour: forecast.currentForecastHour, step: step, includingPast: false)
    }

    /// The hour `offset` steps away from `hour`, or nil at either end.
    static func hour(_ hour: String?, movedBy offset: Int, in forecast: SpotForecast, step: Int) -> String? {
        let hours = hours(in: forecast, step: step)
        let current = hour.flatMap { hours.firstIndex(of: $0) }
            ?? forecast.currentForecastHour.flatMap { hours.firstIndex(of: $0) }
            ?? 0
        let target = current + offset
        guard hours.indices.contains(target) else { return nil }
        return hours[target]
    }

    private var hours: [String] { Self.hours(in: forecast, step: hourStep) }

    private var selection: String? {
        if let selectedHour, hours.contains(selectedHour) { return selectedHour }
        return forecast.currentForecastHour.flatMap { hours.contains($0) ? $0 : nil } ?? hours.first
    }

    private var selectedIndex: Int? { selection.flatMap { hours.firstIndex(of: $0) } }

    var body: some View {
        HStack(spacing: 8) {
            ControlGroup {
                Button {
                    move(by: -1)
                } label: {
                    Label("Previous forecast hour", systemImage: "chevron.left")
                }
                .disabled(selectedIndex == nil || selectedIndex == 0)

                Menu {
                    Picker("Forecast date and hour", selection: Binding(get: { selection }, set: { selectedHour = $0 })) {
                        ForEach(hours, id: \.self) { hour in
                            Text(label(for: hour)).tag(Optional(hour))
                        }
                    }
                    .pickerStyle(.inline)
                } label: {
                    Text(selection.map(label(for:)) ?? "")
                        .monospacedDigit()
                        .frame(minWidth: 120)
                }
                .menuIndicator(.hidden)

                Button {
                    move(by: 1)
                } label: {
                    Label("Next forecast hour", systemImage: "chevron.right")
                }
                .disabled(selectedIndex == nil || selectedIndex == hours.count - 1)
            }
            .controlGroupStyle(.navigation)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Forecast date and hour")
            .accessibilityIdentifier("mac.toolbar.hour")

            Button("Now") {
                selectedHour = forecast.currentForecastHour
            }
            .disabled(selection == forecast.currentForecastHour)
            .help("Go to now (⌘T)".localized)
        }
    }

    private func move(by offset: Int) {
        if let hour = Self.hour(selection, movedBy: offset, in: forecast, step: hourStep) {
            selectedHour = hour
        }
    }

    private func label(for hour: String) -> String {
        guard let date = forecast.forecastDate(hour: hour) else {
            return String(format: "%02d:00", (Int(hour) ?? 0) % 24)
        }
        var calendar = Calendar.current
        calendar.timeZone = forecast.timezone ?? .current
        let day = calendar.isDateInToday(date)
            ? "today".localized(locale: locale)
            : date.forecastShortWeekdayAndDay(locale: locale, timeZone: calendar.timeZone)
        return "\(day), \(date.forecastTime(.compactHour, locale: locale, timeZone: calendar.timeZone))"
    }
}
#endif
