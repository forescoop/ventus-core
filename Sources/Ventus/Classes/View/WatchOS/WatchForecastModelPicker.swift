#if os(watchOS)
import SwiftUI

struct WatchForecastModelPicker: View {
    let forecast: SpotForecast
    let selectedModelID: String?
    let chosenModelIDs: [String]
    let select: (String) -> Void
    let choose: ([String]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var chosen: Set<String>
    private let initial: Set<String>

    init(forecast: SpotForecast, selectedModelID: String?, chosenModelIDs: [String], select: @escaping (String) -> Void, choose: @escaping ([String]) -> Void) {
        self.forecast = forecast
        self.selectedModelID = selectedModelID
        self.chosenModelIDs = chosenModelIDs
        self.select = select
        self.choose = choose
        let provider = ForecastProviderRegistry.current
        let known = chosenModelIDs.filter(provider.recognizes(modelID:))
        let start = Set(known.isEmpty ? provider.defaultModelIDs : known)
        _chosen = State(initialValue: start)
        initial = start
    }

    var body: some View {
        List {
            if shownModels.count > 1 {
                Section("Showing") {
                    ForEach(shownModels, id: \.identifier) { model in
                        Button {
                            select(model.identifier)
                            dismiss()
                        } label: {
                            HStack {
                                Text(model.name)
                                Spacer()
                                if model.identifier == selectedModelID {
                                    Image(systemName: "checkmark").foregroundStyle(.tint)
                                }
                            }
                        }
                    }
                }
            }
            ForEach(groups) { group in
                Section(group.name) {
                    ForEach(group.models) { model in
                        Toggle(model.name, isOn: Binding(
                            get: { chosen.contains(model.id) },
                            set: { isOn in
                                if isOn { chosen.insert(model.id) } else if chosen.count > 1 { chosen.remove(model.id) }
                            }
                        ))
                        .disabled(chosen == [model.id])
                    }
                }
            }
        }
        .navigationTitle("Forecast models")
        .onDisappear {
            guard chosen != initial else { return }
            choose(groups.flatMap(\.models).map(\.id).filter(chosen.contains))
        }
    }

    private var groups: [ForecastModelGroup] {
        ForecastProviderRegistry.current.modelGroups.filter { !$0.models.isEmpty }
    }

    private var shownModels: [(identifier: String, name: String)] {
        forecast.forecasts.compactMap { model in
            guard let identifier = model.model else { return nil }
            let name = identifier == SpotForecast.blendedModelID ? "Ventus Mix".localized : (model.forecast?.modelName ?? "Model \(identifier)")
            return (identifier, name)
        }
    }
}
#endif
