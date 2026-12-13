//
//  ForecastAccessibility.swift
//  Ventus package
//

import SwiftUI

enum ForecastAccessibility {
    static func summary(
        for forecast: SpotForecast,
        hour: String? = nil,
        temperatureUnit: TemperatureUnit = .celsius,
        windSpeedUnit: WindSpeedUnit = .knots,
        precipitationUnit: PrecipitationUnit = .millimeters
    ) -> String {
        let selectedHour = hour ?? forecast.currentForecastHour
        let weather = forecast.forecast
        let temperature = weather?.temperatureReal(hh: selectedHour) ?? weather?.temperature(hh: selectedHour)
        let wind = weather?.windSpeed(hh: selectedHour)
        let rain = weather?.precipitation1(hh: selectedHour) ?? weather?.precipitation(hh: selectedHour)

        var values = [forecast.locationDisplayName()]
        if let temperature {
            let value = Temperature(celsius: temperature).value(in: temperatureUnit)
            values.append("temperature \(Int(value.rounded()))\(temperatureUnit.label)")
        }
        if let wind {
            let value = Knots(wind).value(in: windSpeedUnit) ?? wind
            values.append("wind \(value.formatted(.number.precision(.fractionLength(0)))) \(windSpeedUnit.label)")
        }
        if let rain {
            let value = Precipitation(millimeters: rain).value(in: precipitationUnit)
            values.append("rain \(value.formatted(.number.precision(.fractionLength(precipitationUnit == .inches ? 2 : 0)))) \(precipitationUnit.label)")
        }
        return values.joined(separator: ", ")
    }
}

extension View {
    func forecastAccessibilityContainer(_ label: String, hint: String, identifier: String) -> some View {
        accessibilityElement(children: .contain)
            .accessibilityLabel(label)
            .accessibilityHint(hint)
            .accessibilityIdentifier(identifier)
    }
}
