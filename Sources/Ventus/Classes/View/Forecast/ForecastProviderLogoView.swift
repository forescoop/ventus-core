import SwiftUI

public struct ForecastProviderLogoView: View {
    public let logo: ForecastProviderLogo
    @Environment(\.colorScheme) private var colorScheme

    public init(logo: ForecastProviderLogo) {
        self.logo = logo
    }

    public var body: some View {
#if os(tvOS)
        image
#else
        Link(destination: logo.link) { image }
            .buttonStyle(.plain)
#endif
    }

    private var image: some View {
        Image(colorScheme == .dark ? logo.darkImageName ?? logo.imageName : logo.imageName, bundle: logo.bundle)
            .resizable()
            .scaledToFit()
            .frame(minWidth: 70, maxHeight: 22)
            .accessibilityLabel(logo.accessibilityLabel)
            .accessibilityAddTraits(.isLink)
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
