//
//  MacForecastSection.swift
//  Ventus package
//
//  The sections listed in the Mac window's sidebar (#578).
//

#if os(macOS)
import SwiftUI

/// What the Mac window's detail area shows. The four forecast views map to
/// `ForecastViewMode`, which is shared with every platform and the widgets;
/// the map is a Mac-only section, so it is not a `ForecastViewMode` case.
enum MacForecastSection: String, CaseIterable, Identifiable, Hashable {
    case dashboard
    case grid
    case graph
    case overview
    case map

    var id: String { rawValue }

    init(_ mode: ForecastViewMode) {
        switch mode {
        case .dashboard: self = .dashboard
        case .grid: self = .grid
        case .graph: self = .graph
        case .overview: self = .overview
        }
    }

    var viewMode: ForecastViewMode? {
        switch self {
        case .dashboard: .dashboard
        case .grid: .grid
        case .graph: .graph
        case .overview: .overview
        case .map: nil
        }
    }

    var title: String {
        switch self {
        case .map: "Map"
        default: viewMode?.title ?? ""
        }
    }

    var systemImage: String {
        switch self {
        case .map: "map"
        default: viewMode?.systemImage ?? "questionmark"
        }
    }

    /// ⌘1 to ⌘5 in the View menu.
    var keyEquivalent: KeyEquivalent {
        switch self {
        case .dashboard: "1"
        case .grid: "2"
        case .graph: "3"
        case .overview: "4"
        case .map: "5"
        }
    }

    var isAvailable: Bool {
        viewMode?.isAvailable ?? true
    }

    static var available: [MacForecastSection] {
        allCases.filter(\.isAvailable)
    }
}
#endif
