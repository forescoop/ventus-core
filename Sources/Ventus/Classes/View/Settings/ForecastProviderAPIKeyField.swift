import SwiftUI

struct ForecastProviderAPIKeyField: View {
    let option: ForecastProviderOption
    var onChange: () -> Void = {}
    @State private var draft = ""
    @State private var hasKey = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if hasKey {
                Label("API key saved".localized, systemImage: "key.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if let usage = option.usage?() {
                    Label(usage.text, systemImage: "gauge.with.dots.needle.33percent")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            SecureField("API key".localized, text: $draft)
                .autocorrectionDisabled()
#if os(iOS) || os(tvOS) || os(visionOS)
                .textInputAutocapitalization(.never)
#endif
                .onSubmit(save)
            HStack(spacing: 16) {
                Button("Save".localized, action: save)
                    .buttonStyle(.borderedProminent)
                    .disabled(trimmedDraft.isEmpty)
                if hasKey {
                    Button("Remove".localized, role: .destructive, action: remove)
                        .buttonStyle(.bordered)
                }
            }
            .controlSize(.large)
            if let url = option.apiKeyURL {
                CreditLink(destination: url) {
                    Label("Get a free key".localized, systemImage: "arrow.up.right.square")
                }
                .buttonStyle(.borderless)
                .padding(.top, 6)
            }
            Text((option.requiresAPIKey ? "Add your API key to use %@. The key stays on this device." : "Optional: your %@ API key is used only where the free data is not available. The key stays on this device.").localized(formatArguments: [option.name]))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .onAppear { hasKey = ForecastProviderKeys.hasAPIKey(for: option.id) }
    }

    private var trimmedDraft: String {
        draft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func save() {
        guard !trimmedDraft.isEmpty else { return }
        ForecastProviderKeys.setAPIKey(trimmedDraft, for: option.id)
        draft = ""
        hasKey = ForecastProviderKeys.hasAPIKey(for: option.id)
        onChange()
    }

    private func remove() {
        ForecastProviderKeys.setAPIKey(nil, for: option.id)
        draft = ""
        hasKey = false
        onChange()
    }
}
