#if !os(watchOS)
import SwiftUI

struct RemoteNoticesView: View {
    let environment: AppEnvironment

    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @State private var settings = RemoteSettings.live
    @State private var providers = RemoteSettings.providersToAnnounce()
    @State private var dismissedBannerID: String?

    var body: some View {
        Group {
            if settings.requiresUpdate(version: RemoteSettings.appVersion) {
                updateNotice
            } else {
                VStack(spacing: 12) {
                    Spacer(minLength: 0)
                    if !providers.isEmpty { providersNotice }
                    if let banner = settings.banner(forVersion: RemoteSettings.appVersion), banner.id != dismissedBannerID {
                        bannerNotice(banner)
                    }
                }
                .padding(16)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: RemoteSettings.didChange).receive(on: RunLoop.main)) { _ in
            settings = RemoteSettings.live
            providers = RemoteSettings.providersToAnnounce()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { environment.syncRemoteConfig() }
        }
    }

    private var updateNotice: some View {
        VStack(spacing: 16) {
            Image(systemName: "arrow.down.app")
                .font(.largeTitle)
                .accessibilityHidden(true)
            Text("Update Ventus".localized(locale: locale))
                .font(.title2.bold())
            Text("This version of Ventus is no longer supported. Please install the latest version to keep getting forecasts.".localized(locale: locale))
                .multilineTextAlignment(.center)
#if !os(tvOS)
            Button("Update".localized(locale: locale)) { openURL(settings.appStoreURL) }
                .buttonStyle(.borderedProminent)
#endif
        }
        .padding(24)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.regularMaterial)
        .accessibilityAddTraits(.isModal)
    }

    private var providersNotice: some View {
        let names = providers.map(\.name).formatted(.list(type: .and).locale(locale))
        return RemoteNoticeCard(
            title: "",
            text: "Turned off for now: %@. Your forecast uses the other providers.".localized(locale: locale, formatArguments: [names]),
            severity: .info,
            link: nil
        ) {
            RemoteSettings.dismissProviders(providers.map(\.id))
            providers = []
        }
    }

    private func bannerNotice(_ banner: RemoteBanner) -> some View {
        RemoteNoticeCard(title: banner.title, text: banner.text, severity: banner.severity, link: banner.link) {
            dismissedBannerID = banner.id
        }
    }
}

private struct RemoteNoticeCard: View {
    let title: String
    let text: String
    let severity: RemoteBanner.Severity
    let link: URL?
    let onDismiss: () -> Void

    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                if !title.isEmpty { Text(verbatim: title).font(.headline) }
                if !text.isEmpty { Text(verbatim: text).font(.subheadline) }
#if !os(tvOS)
                if let link {
                    Button("More info".localized(locale: locale)) { openURL(link) }
                        .font(.subheadline)
                        .buttonStyle(.plain)
                        .foregroundStyle(.tint)
                }
#endif
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onDismiss) {
                Image(systemName: "xmark")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss".localized(locale: locale))
        }
        .padding(16)
        .frame(maxWidth: 560)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .contain)
    }

    private var symbol: String {
        switch severity {
        case .info: "info.circle.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .critical: "exclamationmark.octagon.fill"
        }
    }

    private var tint: Color {
        switch severity {
        case .info: .accentColor
        case .warning: .orange
        case .critical: .red
        }
    }
}
#endif
