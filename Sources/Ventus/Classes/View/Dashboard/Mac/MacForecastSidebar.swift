//
//  MacForecastSidebar.swift
//  Ventus package
//
//  The Mac window's sidebar: forecast views and saved places (#578).
//

#if os(macOS)
import SwiftUI

struct MacForecastSidebar: View {
    @Binding var section: MacForecastSection
    let savedLocations: [SavedMapLocation]
    let selectedLocationID: UUID?
    let onSelectLocation: (SavedMapLocation) -> Void
    let onSearchPlaces: () -> Void
    let modelSummary: String?
    let onShowModels: () -> Void

    private enum Row: Hashable {
        case section(MacForecastSection)
        case location(UUID)
    }

    private var selection: Binding<Row?> {
        Binding(
            get: { .section(section) },
            set: { row in
                switch row {
                case .section(let newSection):
                    section = newSection
                case .location(let id):
                    if let location = savedLocations.first(where: { $0.id == id }) {
                        onSelectLocation(location)
                    }
                case nil:
                    break
                }
            }
        )
    }

    var body: some View {
        List(selection: selection) {
            Section("Forecast".localized) {
                ForEach(MacForecastSection.available) { item in
                    Label(item.title.localized, systemImage: item.systemImage)
                        .badge(Text("⌘\(String(item.keyEquivalent.character))").foregroundStyle(.tertiary))
                        .tag(Row.section(item))
                        .accessibilityIdentifier("mac.sidebar.\(item.rawValue)")
                }
            }

            Section("Saved places".localized) {
                ForEach(savedLocations) { location in
                    Label {
                        Text(location.shortName)
                            .fontWeight(location.id == selectedLocationID ? .semibold : .regular)
                    } icon: {
                        Image(systemName: location.isPrimaryLocation ? "star.fill" : "mappin")
                    }
                    .help(location.detailText)
                    .tag(Row.location(location.id))
                }
                Button {
                    onSearchPlaces()
                } label: {
                    Label("Search places".localized, systemImage: "magnifyingglass")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            if let modelSummary {
                Button(action: onShowModels) {
                    Label {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Ventus Mix").font(.callout.weight(.semibold))
                            Text(modelSummary).font(.caption).foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "cpu")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(.background.secondary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(10)
                .accessibilityHint("Choose the forecast models".localized)
            }
        }
        .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 300)
    }
}
#endif
