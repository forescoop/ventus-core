import SwiftUI

struct WhatsNewView: View {
    let whatsNew: WhatsNew

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(whatsNew.newItems(), id: \.self) { item in
                        Label(item, systemImage: "checkmark.circle.fill")
                    }
                } header: {
                    Text(verbatim: "New in %@".localized(formatArguments: [whatsNew.version]))
                }
                Section {
                    ForEach(whatsNew.soonItems(), id: \.self) { item in
                        Label(item, systemImage: "clock")
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text(verbatim: "Coming soon in %@".localized(formatArguments: [whatsNew.next]))
                }
            }
            .navigationTitle(Text(verbatim: "What's new".localized))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done".localized) { dismiss() }
                }
            }
        }
    }
}

#if DEBUG
#Preview {
    if let whatsNew = WhatsNew.current {
        WhatsNewView(whatsNew: whatsNew)
    }
}
#endif
