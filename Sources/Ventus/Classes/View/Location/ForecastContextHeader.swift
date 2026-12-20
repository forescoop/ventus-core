#if !os(watchOS)
import SwiftUI

struct ForecastContextHeader: View {
    let title: String
    let subtitle: String
    var lastUpdatedAt: Date?
    var isCompact = false
    var isInline = false
    var isUpdating = false
    var onStopUpdating: (() -> Void)? = nil
    var modelUpdates: [ForecastModelUpdate] = []
    var onRefresh: (() -> Void)? = nil
    let onSelectLocation: () -> Void
    let onShowMap: () -> Void

    @Environment(\.ventusTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("header.changeHintShown") private var changeHintShown = false
    @State private var showsChangeHint = false
    @State private var showsModelUpdates = false

    @ViewBuilder
    private var titleText: some View {
        let compactTitle = ForecastPlaceName.compact(title)
        if !isCompact, Self.isPhone, compactTitle != title {
            ViewThatFits(in: .horizontal) {
                styledTitle(title).fixedSize(horizontal: true, vertical: false)
                styledTitle(compactTitle)
            }
        } else {
            styledTitle(title)
        }
    }

    private func styledTitle(_ text: String) -> some View {
        Text(text)
            .font(isCompact ? .headline : .title3.weight(.semibold))
            .foregroundStyle(.primary)
            .lineLimit(1)
            .minimumScaleFactor(isInline ? 0.6 : 1)
            .truncationMode(.tail)
    }

    private var isPortraitPhone: Bool {
        Self.isPhone && !isCompact
    }

    private var hidesChangeTitle: Bool {
        Self.isPhone
    }

    var body: some View {
        VStack(alignment: .leading, spacing: isCompact ? 0 : 8) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: "mappin.circle")
                    .font(isCompact ? .title3 : .title2)
                    .foregroundStyle(accent)
                    .accessibilityHidden(true)
                Button(action: onSelectLocation) {
                    VStack(alignment: .leading, spacing: 2) {
                        titleText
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
                if !isPortraitPhone {
                    changeButton
                    mapButton
                }
            }
            if isPortraitPhone {
                HStack(spacing: 8) {
                    updateStatus(short: true)
                    Spacer(minLength: 4)
                    changeButton
                    mapButton
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            } else if !isCompact, isUpdating || lastUpdatedAt != nil {
                HStack(spacing: 6) {
                    updateStatus(short: false)
                    Spacer(minLength: 8)
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, isInline ? 3 : (isCompact ? 8 : 12))
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.primary.opacity(0.08))
        }
        .overlay(alignment: .bottomTrailing) {
            if showsChangeHint {
                Text(hidesChangeTitle ? "Tap the magnifier to pick another place" : "Tap Change to pick another place")
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .overlay { Capsule().stroke(accent.opacity(0.4)) }
                    .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
                    .alignmentGuide(.bottom) { $0[.top] - 8 }
                    .padding(.trailing, 8)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                    .task {
                        try? await Task.sleep(for: .seconds(4))
                        withAnimation { showsChangeHint = false }
                    }
                    .onTapGesture { withAnimation { showsChangeHint = false } }
            }
        }
        .zIndex(1)
        .task {
            guard !changeHintShown else { return }
            changeHintShown = true
            try? await Task.sleep(for: .seconds(1))
            withAnimation(.snappy) { showsChangeHint = true }
        }
    }

    private var accent: Color { theme.accentColor(for: colorScheme) }

    private var changeButton: some View {
        Button(action: onSelectLocation) {
            Label("Change", systemImage: "magnifyingglass")
                .labelStyle(ForecastContextChangeLabelStyle(isCompact: hidesChangeTitle))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(accent)
                .padding(.horizontal, isCompact ? 10 : 12)
                .frame(height: isCompact ? 32 : 36)
                .background(accent.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Change location"))
    }

    @ViewBuilder
    private var mapButton: some View {
#if !os(tvOS)
        Button(action: onShowMap) {
            Image(systemName: "map")
                .font(.body.weight(.semibold))
                .foregroundStyle(accent)
                .frame(width: isInline ? 32 : (isPortraitPhone ? 36 : 40), height: isInline ? 32 : (isPortraitPhone ? 36 : 40))
                .background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Show \(title) on the map"))
#endif
    }

    @ViewBuilder
    private func updateStatus(short: Bool) -> some View {
#if os(tvOS)
        updateLabel(short: short)
#else
        if !isUpdating, lastUpdatedAt != nil, onRefresh != nil || !modelUpdates.isEmpty {
            Button { showsModelUpdates = true } label: {
                updateLabel(short: short)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows when each model was updated")
            .popover(isPresented: $showsModelUpdates) {
                modelUpdatesList
                    .presentationCompactAdaptation(.popover)
            }
        } else {
            updateLabel(short: short)
        }
#endif
    }

#if !os(tvOS)
    private var modelUpdatesList: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            VStack(alignment: .leading, spacing: 10) {
                Text("Updated")
                    .font(.headline)
                ForEach(modelUpdates) { update in
                    HStack(spacing: 16) {
                        Text(verbatim: update.name)
                        Spacer(minLength: 8)
                        Text(Self.relative(update.updatedAt, now: context.date))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    .font(.subheadline)
                }
                if let onRefresh {
                    Button("Refresh", systemImage: "arrow.clockwise") {
                        showsModelUpdates = false
                        onRefresh()
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 4)
                }
            }
            .padding()
            .frame(minWidth: 260, alignment: .leading)
        }
    }
#endif

    private func updateLabel(short: Bool) -> some View {
        Label {
            if let lastUpdatedAt {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(updatedText(lastUpdatedAt, now: context.date, short: short))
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
    }

    private func updatedText(_ date: Date, now: Date, short: Bool) -> String {
        guard short else { return "Updated %@".localized(formatArguments: [Self.relative(date, now: now)]) }
        let elapsed = Self.shortElapsed(max(0, now.timeIntervalSince(date)))
        return "Updated %@ ago".localized(formatArguments: [elapsed])
    }

    static func shortElapsed(_ seconds: TimeInterval) -> String {
        switch seconds {
        case ..<60: "\(Int(seconds))s"
        case ..<3_600: "\(Int(seconds / 60))m"
        case ..<86_400: "\(Int(seconds / 3_600))h"
        default: "\(Int(seconds / 86_400))d"
        }
    }

    private static func relative(_ date: Date, now: Date) -> String {
        let elapsed = max(0, now.timeIntervalSince(date))
        if elapsed < 60 { return "just now".localized }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = AppLanguageStore.currentLocale
        formatter.unitsStyle = .full
        return formatter.localizedString(fromTimeInterval: -elapsed)
    }
}

extension ForecastContextHeader {
    static var isPhone: Bool {
#if os(iOS)
        UIDevice.current.userInterfaceIdiom == .phone
#else
        false
#endif
    }
}

private struct ForecastContextChangeLabelStyle: LabelStyle {
    let isCompact: Bool

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon
            if !isCompact {
                configuration.title
                    .lineLimit(1)
                    .fixedSize()
            }
        }
    }
}

struct ForecastModelUpdate: Identifiable, Equatable {
    let id: String
    let name: String
    let updatedAt: Date
}

extension SpotForecast {
    func contextSubtitle(spotID: String?, savedLocations: [SavedMapLocation], isCoordinateForecast: Bool, locationName: String? = nil, resolvedRegion: String? = nil) -> String {
        ForecastLocationSubtitle.text(
            spotID: spotID,
            savedLocations: savedLocations,
            countryName: countryName,
            coordinate: location?.coordinate,
            isCoordinateForecast: isCoordinateForecast,
            locationName: locationName,
            resolvedRegion: resolvedRegion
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
