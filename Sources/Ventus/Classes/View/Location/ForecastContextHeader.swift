#if !os(watchOS)
import SwiftUI

struct ForecastContextHeader: View {
    let title: String
    let subtitle: String
    var lastUpdatedAt: Date?
    var timeZone: TimeZone?
    var isCompact = false
    var isUpdating = false
    var onStopUpdating: (() -> Void)? = nil
    let onSelectLocation: () -> Void
    let onShowMap: () -> Void

    @Environment(\.ventusTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: isCompact ? 0 : 8) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: "mappin.circle")
                    .font(isCompact ? .title3 : .title2)
                    .foregroundStyle(accent)
                    .accessibilityHidden(true)
                Button(action: onSelectLocation) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(title)
                                .font(isCompact ? .headline : .title3.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                            Image(systemName: "chevron.down")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(accent)
                        }
                        if !isCompact, !subtitle.isEmpty {
                            Text(subtitle)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("\(title), \(subtitle)"))
                .accessibilityHint(Text("Choose location"))
#if !os(tvOS)
                Button(action: onShowMap) {
                    Image(systemName: "map")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(accent)
                        .frame(width: 40, height: 40)
                        .background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Show \(title) on the map"))
#endif
            }
            if !isCompact, isUpdating || lastUpdatedAt != nil || timeZone != nil {
                HStack(spacing: 6) {
                    Label {
                        if let lastUpdatedAt {
                            TimelineView(.periodic(from: .now, by: 30)) { context in
                                Text("Updated \(Self.relative(lastUpdatedAt, now: context.date))")
                            }
                        } else {
                            Text("Updating forecast…")
                        }
                    } icon: {
                        Image(systemName: "clock")
                    }
                    .opacity(isUpdating ? 0 : 1)
                    .overlay(alignment: .leading) {
                        if isUpdating {
                            HStack(spacing: 6) {
                                ProgressView()
                                    .controlSize(.mini)
                                Text("Updating forecast…")
                                if let onStopUpdating {
                                    Button("Stop", systemImage: "xmark", action: onStopUpdating)
                                        .labelStyle(.iconOnly)
                                        .buttonStyle(.borderless)
                                        .controlSize(.mini)
                                }
                            }
                            .fixedSize()
                        }
                    }
                    Spacer(minLength: 8)
                    if let zone = timeZone?.abbreviation() {
                        Text("Local time · \(zone)")
                    }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, isCompact ? 8 : 12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.primary.opacity(0.08))
        }
    }

    private var accent: Color { theme.accentColor(for: colorScheme) }

    private static func relative(_ date: Date, now: Date) -> String {
        let elapsed = max(0, now.timeIntervalSince(date))
        if elapsed < 60 { return "just now".localized }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = AppLanguageStore.currentLocale
        formatter.unitsStyle = .full
        return formatter.localizedString(fromTimeInterval: -elapsed)
    }
}

extension SpotForecast {
    func contextSubtitle(spotID: String?, savedLocations: [SavedMapLocation], isCoordinateForecast: Bool) -> String {
        ForecastLocationSubtitle.text(
            spotID: spotID,
            savedLocations: savedLocations,
            countryName: countryName,
            coordinate: location?.coordinate,
            isCoordinateForecast: isCoordinateForecast
        )
    }
}

#if DEBUG
#Preview("Forecast context header") {
    VStack(spacing: 16) {
        ForecastContextHeader(
            title: "Houston",
            subtitle: "United States · #42229",
            lastUpdatedAt: .now.addingTimeInterval(-360),
            timeZone: TimeZone(identifier: "America/Chicago"),
            onSelectLocation: {},
            onShowMap: {}
        )
        ForecastContextHeader(
            title: "Houston",
            subtitle: "United States · #42229",
            isCompact: true,
            onSelectLocation: {},
            onShowMap: {}
        )
    }
    .padding()
}
#endif
#endif
