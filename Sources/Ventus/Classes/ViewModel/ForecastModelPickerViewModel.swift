//
//  ForecastModelPickerViewModel.swift
//  Ventus package
//
//  Created by Javier Fuchs on 07/30/26.
//  Copyright © 2026 Mobile Patagonia. All rights reserved.
//

#if !os(watchOS)
import Combine
import Foundation

@MainActor
final class ForecastModelPickerViewModel: ObservableObject {
    @Published private(set) var models = [ForecastModelOption]()
    @Published private(set) var groups = [ForecastModelOptionGroup]()
    @Published private(set) var isLoading = true
    @Published private(set) var errorMessage: String?
    @Published var selectedIDs: Set<String>
    @Published private(set) var defaultIDs = Set<String>()
    private(set) var initialIDs: Set<String>

    init(selectedModelIDs: Set<String>) {
        selectedIDs = selectedModelIDs
        initialIDs = selectedModelIDs
    }

    func toggle(_ identifier: String) {
        if selectedIDs.contains(identifier) { selectedIDs.remove(identifier) } else { selectedIDs.insert(identifier) }
    }

    var availableIDs: Set<String> { Set(models.map(\.identifier)) }
    var allSelected: Bool { !models.isEmpty && selectedIDs.isSuperset(of: availableIDs) }
    var hasChanges: Bool { selectedIDs != initialIDs }
    var isDefaultSelection: Bool { selectedIDs == defaultIDs }

    func selectAll() { selectedIDs = availableIDs }

    func allSelected(in group: ForecastModelOptionGroup) -> Bool {
        !group.models.isEmpty && selectedIDs.isSuperset(of: group.models.map(\.identifier))
    }

    func toggleAll(in group: ForecastModelOptionGroup) {
        let ids = Set(group.models.map(\.identifier))
        if allSelected(in: group) { selectedIDs.subtract(ids) } else { selectedIDs.formUnion(ids) }
    }

    func deselectAll() { selectedIDs = [] }
    func resetToDefaults() { selectedIDs = defaultIDs }

    func loadModels(selectedModelIDs: Set<String>) {
        isLoading = false
        errorMessage = nil
        let provider = ForecastProviderRegistry.current
        groups = provider.visibleModelGroups.map { group in
            ForecastModelOptionGroup(name: group.name, models: group.models.map { ForecastModelOption(identifier: $0.id, name: $0.name, summary: $0.summary) })
        }
        models = groups.flatMap(\.models)
        let available = Set(models.map(\.identifier))
        defaultIDs = Set(provider.startingModelIDs).intersection(available)
        let validSelection = selectedIDs.intersection(available)
        selectedIDs = validSelection.isEmpty ? defaultIDs : validSelection
        initialIDs = selectedIDs
    }
}

struct ForecastModelOptionGroup: Identifiable {
    let name: String
    let models: [ForecastModelOption]
    var id: String { name }
}
#endif
