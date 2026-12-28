//
//  WindDirectionDisplayMode.swift
//  Ventus package
//
//  Created by Javier Fuchs on 08/23/26.
//  Copyright © 2026 Mobile Patagonia. All rights reserved.
//

import SwiftUI
import VentusGraph

public enum WindDirectionDisplayMode: String, CaseIterable, Identifiable, Equatable, Sendable {
    case arrow
    case strength
    case letters
    case degrees

    public static let storageKey = "ventus.windDirectionStyle"

    public var id: String { rawValue }

    public var next: WindDirectionDisplayMode {
        let cases = Self.allCases
        let index = cases.firstIndex(of: self) ?? cases.startIndex
        return cases[cases.index(after: index) == cases.endIndex ? cases.startIndex : cases.index(after: index)]
    }

    public var indicator: String {
        switch self {
        case .arrow: "→"
        case .strength: "➔"
        case .letters: "N"
        case .degrees: "°"
        }
    }

    public var title: String {
        switch self {
        case .arrow: "Arrow".localized
        case .strength: "Arrow with strength".localized
        case .letters: "Letters".localized
        case .degrees: "Degrees".localized
        }
    }

    public func text(forWindFrom direction: Double, locale: Locale = AppLanguageStore.currentLocale) -> String {
        switch self {
        case .arrow, .strength:
            return Self.arrow(forTravelToward: direction + 180)
        case .letters:
            return WindCompass.letters(for: direction, locale: locale)
        case .degrees:
            return "\(Int(direction.rounded()))°"
        }
    }

    public static func arrow(forTravelToward direction: Double) -> String {
        let arrows = ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"]
        let normalized = direction.truncatingRemainder(dividingBy: 360)
        let positive = normalized < 0 ? normalized + 360 : normalized
        return arrows[Int((positive + 22.5) / 45) % arrows.count]
    }
}

public enum WindStrength: Int, CaseIterable, Sendable {
    case light
    case moderate
    case strong
    case veryStrong

    public init(knots: Double) {
        switch knots {
        case 25...: self = .veryStrong
        case 17..<25: self = .strong
        case 9..<17: self = .moderate
        default: self = .light
        }
    }
}

extension EnvironmentValues {
    @Entry var windDirectionStyle = WindDirectionDisplayMode.arrow
}
