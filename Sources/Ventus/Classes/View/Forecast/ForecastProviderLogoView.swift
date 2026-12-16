import SwiftUI

public struct ForecastProviderLogoView: View {
    public let logo: ForecastProviderLogo
    @Environment(\.colorScheme) private var colorScheme
    @State private var remoteLogo: ForecastProviderRemoteLogo?

    public init(logo: ForecastProviderLogo) {
        self.logo = logo
    }

    public var body: some View {
        Group {
#if os(tvOS)
            content
#else
            Link(destination: logo.destination(for: remoteLogo)) { content }
                .buttonStyle(.plain)
#endif
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(logo.accessibilityLabel)
        .accessibilityAddTraits(.isLink)
        .task {
            guard logo.isRemote, remoteLogo == nil else { return }
            remoteLogo = await logo.loadRemote()
        }
    }

    @ViewBuilder
    private var content: some View {
        if let imageName = logo.imageName(isDark: colorScheme == .dark) {
            sized(Image(imageName, bundle: logo.bundle).resizable())
        } else if let remoteLogo {
            AsyncImage(url: remoteLogo.imageURL(isDark: colorScheme == .dark)) { phase in
                if let image = phase.image {
                    sized(image.resizable())
                } else {
                    fallback
                }
            }
        } else {
            fallback
        }
    }

    private func sized(_ image: Image) -> some View {
        image
            .scaledToFit()
            .frame(minWidth: 70, maxHeight: 22)
    }

    private var fallback: some View {
        Text(verbatim: logo.accessibilityLabel)
            .font(.caption2)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .frame(minWidth: 70, minHeight: 22)
    }
}

public struct ForecastProviderLogos: View {
    public let modelIDs: [String]

    public init(modelIDs: [String]) {
        self.modelIDs = modelIDs
    }

    public var body: some View {
        let options = ForecastProviderRegistry.logoOptions(forModelIDs: modelIDs)
        if !options.isEmpty {
            HStack(spacing: 12) {
                ForEach(options) { option in
                    if let logo = option.logo {
                        ForecastProviderLogoView(logo: logo)
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
}
