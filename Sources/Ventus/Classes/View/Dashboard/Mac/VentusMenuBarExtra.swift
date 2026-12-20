#if os(macOS)
import AppKit
import SwiftUI

public enum VentusMenuBarExtra {
    public static let isShownKey = "mac.menuBarExtra.isShown"
    public static let isShownByDefault = true
}

public struct VentusMenuBarLabel: View {
    private let environment: AppEnvironment
    private let refreshTimer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()
    @State private var snapshot: SharedForecastSnapshot?

    public init(environment: AppEnvironment) {
        self.environment = environment
        _snapshot = State(initialValue: VentusMenuBarSnapshot.current(in: environment))
    }

    public var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "wind")
            if let snapshot {
                Text(snapshot.wind)
                    .monospacedDigit()
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(snapshot.map { "\($0.locationName), \($0.wind)" } ?? "Ventus")
        .onReceive(refreshTimer) { _ in
            snapshot = VentusMenuBarSnapshot.current(in: environment)
        }
    }
}

public struct VentusMenuBarContent: View {
    private let environment: AppEnvironment
    private let windowID: String
    @Environment(\.openWindow) private var openWindow

    public init(environment: AppEnvironment, windowID: String) {
        self.environment = environment
        self.windowID = windowID
    }

    public var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { _ in
            VStack(alignment: .leading, spacing: 12) {
                if let snapshot = VentusMenuBarSnapshot.current(in: environment) {
                    forecast(snapshot)
                } else {
                    Text("Open Ventus to update the forecast.".localized)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Divider()

                HStack {
                    Button("Open Ventus".localized, action: openVentus)
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                    SettingsLink {
                        Text("Settings…".localized)
                    }
                    Spacer()
                    Button("Quit Ventus".localized) { NSApp.terminate(nil) }
                        .buttonStyle(.borderless)
                }
            }
            .padding(14)
            .frame(width: 300)
        }
    }

    @ViewBuilder
    private func forecast(_ snapshot: SharedForecastSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(snapshot.locationName)
                .font(.headline)
            if let subtitle = snapshot.locationSubtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }

        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "location.north.fill")
                .rotationEffect(.degrees(snapshot.windDirectionDegrees + 180))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text(snapshot.wind)
                .font(.system(size: 28, weight: .bold))
                .monospacedDigit()
            VStack(alignment: .leading, spacing: 0) {
                Text(snapshot.windDirection)
                Text("\("Gusts".localized) \(snapshot.gust)")
                    .foregroundStyle(.secondary)
            }
            .font(.callout)
        }

        HStack(spacing: 6) {
            Image(systemName: snapshot.symbolName)
                .symbolRenderingMode(.multicolor)
            Text(snapshot.temperature)
                .monospacedDigit()
            Text(snapshot.condition)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }

        if !snapshot.hourly.isEmpty {
            HStack(spacing: 0) {
                ForEach(Array(snapshot.hourly.prefix(6).enumerated()), id: \.offset) { _, hour in
                    VStack(spacing: 4) {
                        Text(hour.displayLabel)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Image(systemName: hour.symbolName)
                            .symbolRenderingMode(.multicolor)
                        Text(hour.temperature)
                            .font(.caption)
                            .monospacedDigit()
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func openVentus() {
        NSApp.activate()
        let hasForecastWindow = NSApp.windows.contains { $0.isVisible && $0.canBecomeMain }
        if !hasForecastWindow {
            openWindow(id: windowID)
        }
    }
}

enum VentusMenuBarSnapshot {
    static func current(in environment: AppEnvironment, now: Date = .now) -> SharedForecastSnapshot? {
        guard let snapshot = environment.sharedForecastSnapshotStore.load(),
              Calendar.autoupdatingCurrent.isDate(snapshot.date, inSameDayAs: now) else { return nil }
        return snapshot
    }
}
#endif
