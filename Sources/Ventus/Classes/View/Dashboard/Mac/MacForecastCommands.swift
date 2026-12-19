//
//  MacForecastCommands.swift
//  Ventus package
//
//  View, Forecast and Location menus for the Mac app (#578). The front
//  window's dashboard publishes its actions as a focused scene value, so the
//  menu items always act on the window the person is using.
//

#if os(macOS)
import SwiftUI

struct MacForecastActions {
    var section: MacForecastSection
    var isInspectorPresented: Bool
    var isModelComparisonEnabled: Bool
    var canCompareModels: Bool
    var hasForecast: Bool
    var show: @MainActor (MacForecastSection) -> Void
    var toggleInspector: @MainActor () -> Void
    var toggleModelComparison: @MainActor () -> Void
    var refresh: @MainActor () -> Void
    var showModels: @MainActor () -> Void
    var moveHour: @MainActor (Int) -> Void
    var goToNow: @MainActor () -> Void
    var searchPlaces: @MainActor () -> Void
    var openSettings: @MainActor () -> Void
    var showGuide: @MainActor () -> Void
    var showTutorial: @MainActor () -> Void
    var showHelp: @MainActor () -> Void
    var showAbout: @MainActor () -> Void
}

private struct MacForecastActionsKey: FocusedValueKey {
    typealias Value = MacForecastActions
}

extension FocusedValues {
    var macForecastActions: MacForecastActions? {
        get { self[MacForecastActionsKey.self] }
        set { self[MacForecastActionsKey.self] = newValue }
    }
}

/// Add to the Mac app's `WindowGroup` with `.commands { VentusMacCommands() }`.
public struct VentusMacCommands: Commands {
    @FocusedValue(\.macForecastActions) private var actions

    public init() {}

    public var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About Ventus".localized) { actions?.showAbout() }
                .disabled(actions == nil)
        }

        CommandGroup(replacing: .appSettings) {
            Button("Settings…".localized) { actions?.openSettings() }
                .keyboardShortcut(",", modifiers: .command)
                .disabled(actions == nil)
        }

        CommandGroup(before: .sidebar) {
            ForEach(MacForecastSection.available) { section in
                Toggle(section.title.localized, isOn: Binding(
                    get: { actions?.section == section },
                    set: { _ in actions?.show(section) }
                ))
                .keyboardShortcut(section.keyEquivalent, modifiers: .command)
            }
            .disabled(actions == nil)
            Divider()
        }

        CommandGroup(after: .sidebar) {
            Button(actions?.isInspectorPresented == true ? "Hide Inspector".localized : "Show Inspector".localized) {
                actions?.toggleInspector()
            }
            .keyboardShortcut("i", modifiers: [.command, .option])
            .disabled(actions == nil)

            Toggle("Compare models".localized, isOn: Binding(
                get: { actions?.isModelComparisonEnabled == true },
                set: { _ in actions?.toggleModelComparison() }
            ))
            .keyboardShortcut("c", modifiers: [.command, .option])
            .disabled(actions?.canCompareModels != true)
        }

        CommandMenu("Forecast".localized) {
            Button("Refresh".localized) { actions?.refresh() }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(actions == nil)
            Button("Forecast models…".localized) { actions?.showModels() }
                .keyboardShortcut("m", modifiers: [.command, .shift])
                .disabled(actions?.hasForecast != true)

            Divider()

            Button("Previous hour".localized) { actions?.moveHour(-1) }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(actions?.hasForecast != true)
            Button("Next hour".localized) { actions?.moveHour(1) }
                .keyboardShortcut("]", modifiers: .command)
                .disabled(actions?.hasForecast != true)
            Button("Go to now".localized) { actions?.goToNow() }
                .keyboardShortcut("t", modifiers: .command)
                .disabled(actions?.hasForecast != true)
        }

        CommandGroup(replacing: .help) {
            Button("Ventus Help".localized) { actions?.showHelp() }
                .keyboardShortcut("?", modifiers: .command)
                .disabled(actions == nil)
            Button("Guide".localized) { actions?.showGuide() }
                .disabled(actions == nil)
            Button("Tutorial".localized) { actions?.showTutorial() }
                .disabled(actions == nil)
        }

        CommandMenu("Location".localized) {
            Button("Search places…".localized) { actions?.searchPlaces() }
                .keyboardShortcut("f", modifiers: .command)
                .disabled(actions == nil)
            Button("Show on map".localized) { actions?.show(.map) }
                .disabled(actions == nil)
        }
    }
}
#endif
