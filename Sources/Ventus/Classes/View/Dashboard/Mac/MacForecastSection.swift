#if os(macOS)
import SwiftUI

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
