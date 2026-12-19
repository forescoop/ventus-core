//
//  ForecastGraphView.swift
//  Ventus package
//

#if !os(watchOS)
import VentusGraph
import SwiftUI

public struct ForecastGraphView: View {
    public let forecast: SpotForecast
    @Binding public var selectedHour: String?
    private let coordinateLocationName: String?
    @Binding private var windSpeedUnit: WindSpeedUnit
    @Binding private var waveHeightUnit: WaveHeightUnit
    @Binding private var temperatureUnit: TemperatureUnit
    @Binding private var pressureUnit: PressureUnit
    @Binding private var precipitationUnit: PrecipitationUnit
    @State private var shownPoints: [ForecastGraphPoint] = []
    @State private var previousPoints: [ForecastGraphPoint] = []
    @State private var transitionProgress = 1.0
    private let windColors: [CustomColor]
    private let hourStep: Int
    private let temperatureColors: [CustomColor]
    private let showsLocationHeader: Bool
    private let onSelectLocation: () -> Void
    private let onShowMap: () -> Void

    public init(
        forecast: SpotForecast,
        selectedHour: Binding<String?>,
        coordinateLocationName: String? = nil,
        windSpeedUnit: Binding<WindSpeedUnit>,
        waveHeightUnit: Binding<WaveHeightUnit> = .constant(.meters),
        temperatureUnit: Binding<TemperatureUnit> = .constant(.celsius),
        pressureUnit: Binding<PressureUnit> = .constant(.hectopascals),
        precipitationUnit: Binding<PrecipitationUnit> = .constant(.millimeters),
        windColors: [CustomColor] = [],
        temperatureColors: [CustomColor] = [],
        hourStep: Int = 1,
        showsLocationHeader: Bool = true,
        onSelectLocation: @escaping () -> Void = {},
        onShowMap: @escaping () -> Void = {}
    ) {
        self.forecast = forecast
        _selectedHour = selectedHour
        self.coordinateLocationName = coordinateLocationName
        _windSpeedUnit = windSpeedUnit
        _waveHeightUnit = waveHeightUnit
        _temperatureUnit = temperatureUnit
        _pressureUnit = pressureUnit
        _precipitationUnit = precipitationUnit
        self.windColors = windColors
        self.temperatureColors = temperatureColors
        self.hourStep = hourStep
        self.showsLocationHeader = showsLocationHeader
        self.onSelectLocation = onSelectLocation
        self.onShowMap = onShowMap
    }

    private var locationName: String {
        forecast.locationDisplayName(coordinateLocationName: coordinateLocationName)
    }

    private var points: [ForecastGraphPoint] {
        points(for: forecast)
    }

    private func points(for source: SpotForecast) -> [ForecastGraphPoint] {
        let realPoints = source.steppedForecastHours(anchorHour: source.currentForecastHour, step: hourStep).compactMap { hour -> ForecastGraphPoint? in
            guard let offset = Int(hour) else { return nil }
                let date = source.forecastDate(hour: hour)
                    ?? Calendar.current.date(byAdding: .hour, value: offset, to: Calendar.current.startOfDay(for: .now))
                    ?? .now
                let windKnots = source.forecast?.windSpeed(hh: hour)
                let gustKnots = source.forecast?.windGustsKnots(hh: hour) ?? windKnots
                let waveMeters = source.forecast?.waveHeight(hh: hour)
                let wave: Double? = waveMeters.map { WaveHeight(meters: $0).value(in: waveHeightUnit) }
                return ForecastGraphPoint(
                    id: hour,
                    date: date,
                    wind: windKnots.map { Knots($0).value(in: windSpeedUnit) ?? $0 },
                    gust: gustKnots.map { Knots($0).value(in: windSpeedUnit) ?? $0 },
                    direction: source.forecast?.windDirection(hh: hour),
                    cloudCover: source.forecast?.cloudCoverTotal(hh: hour).map(Double.init),
                    humidity: source.forecast?.relativeHumidity(hh: hour).map(Double.init),
                    pressure: source.forecast?.seaLevelPressure(hh: hour),
                    temperature: (source.forecast?.temperatureReal(hh: hour) ?? source.forecast?.temperature(hh: hour)).map { Temperature(celsius: $0).value(in: temperatureUnit) },
                    precipitation: source.forecast?.precipitation1(hh: hour) ?? source.forecast?.precipitation(hh: hour),
                    wave: wave,
                    cloudCoverLow: source.forecast?.cloudCoverLow(hh: hour).map(Double.init),
                    cloudCoverMid: source.forecast?.cloudCoverMid(hh: hour).map(Double.init),
                    cloudCoverHigh: source.forecast?.cloudCoverHigh(hh: hour).map(Double.init),
                    isNight: !source.isDaylight(at: date)
                )
            }
        let daylightPoints = source.insertingDaylightEvents(
            into: realPoints,
            date: { $0.date },
            make: { previous, next, eventDate, symbolName in
                ForecastGraphPoint(
                    id: "sun:\(symbolName):\(previous.id):\(next.id)",
                    date: eventDate,
                    wind: averageOptional(previous.wind, next.wind),
                    gust: averageOptional(previous.gust, next.gust),
                    direction: averageOptional(previous.direction, next.direction),
                    cloudCover: averageOptional(previous.cloudCover, next.cloudCover),
                    humidity: averageOptional(previous.humidity, next.humidity),
                    pressure: averageOptional(previous.pressure, next.pressure),
                    temperature: averageOptional(previous.temperature, next.temperature),
                    precipitation: averageOptional(previous.precipitation, next.precipitation),
                    wave: averageOptional(previous.wave, next.wave)
                )
            }
        )
        guard let firstDate = daylightPoints.first?.date, let lastDate = daylightPoints.last?.date else {
            return daylightPoints
        }

        let moonEvents = ForecastMoonCalendar.events(for: source, from: firstDate, until: lastDate.addingTimeInterval(1))
        let moonPoints = moonEvents.compactMap { event -> ForecastGraphPoint? in
            guard let nearest = daylightPoints.min(by: { abs($0.date.timeIntervalSince(event.date)) < abs($1.date.timeIntervalSince(event.date)) }) else { return nil }
            return ForecastGraphPoint(
                id: "moon:\(event.symbolName):\(nearest.id)",
                date: event.date,
                wind: nearest.wind,
                gust: nearest.gust,
                direction: nearest.direction,
                cloudCover: nearest.cloudCover,
                humidity: nearest.humidity,
                pressure: nearest.pressure,
                temperature: nearest.temperature,
                precipitation: nearest.precipitation,
                wave: nearest.wave
            )
        }
        return (daylightPoints + moonPoints).sorted { $0.date < $1.date }
    }

    private var windToKnots: Double {
        guard let converted = Knots(10).value(in: windSpeedUnit), converted > 0 else { return 1 }
        return 10 / converted
    }

    private var temperatureToCelsius: @Sendable (Double) -> Double {
        switch temperatureUnit {
        case .celsius: { $0 }
        case .fahrenheit: { ($0 - 32) * 5 / 9 }
        }
    }

    static func colorStops(from colors: [CustomColor], thresholdScale: Double) -> [ForecastGraphColorStop] {
        colors
            .compactMap { color -> ForecastGraphColorStop? in
                guard let threshold = Double(color.info ?? "") else { return nil }
                return ForecastGraphColorStop(
                    threshold * thresholdScale,
                    Double(color.red) / 255,
                    Double(color.green) / 255,
                    Double(color.blue) / 255
                )
            }
            .sorted { $0.value < $1.value }
    }

    private func averageOptional(_ a: Double?, _ b: Double?) -> Double? {
        switch (a, b) {
        case let (a?, b?): (a + b) / 2
        case let (a?, nil): a
        case let (nil, b?): b
        case (nil, nil): nil
        }
    }

    public var body: some View {
        let points = self.points
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if showsLocationHeader {
                    ForecastLocationHeader(
                        locationName: locationName,
                        onSelectLocation: onSelectLocation,
                        onShowMap: onShowMap
                    )
                    .padding(.horizontal)
                }
                if points.isEmpty {
                    ContentUnavailableView("Graph unavailable", systemImage: "chart.xyaxis.line")
                } else {
                    AnimatedGraphPoints(from: previousPoints, to: points, progress: transitionProgress) { points in
                    ForecastGraphCanvas(
                        points: points,
                        selectedID: $selectedHour,
                        windUnitLabel: windSpeedUnit.label,
                        windToKnots: windToKnots,
                        windColorStops: Self.colorStops(from: windColors, thresholdScale: 1 / 1.852),
                        temperatureColorStops: Self.colorStops(from: temperatureColors, thresholdScale: 1),
                        temperatureUnitLabel: temperatureUnit.label,
                        temperatureToCelsius: temperatureToCelsius,
                        waveUnitLabel: waveHeightUnit.label,
                        pressureUnitLabel: pressureUnit.label,
                        pressureFromHectopascals: { [pressureUnit] in AtmosphericPressure(hectopascals: $0).value(in: pressureUnit) },
                        pressureFractionDigits: pressureUnit == .inchesOfMercury ? 2 : 0,
                        precipitationUnitLabel: precipitationUnit.label,
                        precipitationFromMillimeters: { [precipitationUnit] in Precipitation(millimeters: $0).value(in: precipitationUnit) },
                        precipitationFractionDigits: precipitationUnit == .inches ? 2 : 1,
                        timeZone: forecast.timezone ?? .autoupdatingCurrent
                    )
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.vertical, 8)
            .containerRelativeFrame(.vertical, alignment: .top) { length, _ in
                max(length, 360)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .onAppear { shownPoints = points }
        .onChange(of: GraphPointsSignature(points)) { _, _ in
            previousPoints = shownPoints
            shownPoints = points
            transitionProgress = 0
            withAnimation(.easeInOut(duration: 0.6)) { transitionProgress = 1 }
        }
        .forecastAccessibilityContainer(
            "Forecast graph for \(locationName)",
            hint: "Explore forecast metrics and select a point to change the active forecast hour.",
            identifier: "forecast.graph"
        )
    }
}

private struct GraphPointsSignature: Equatable {
    let values: [Double]

    init(_ points: [ForecastGraphPoint]) {
        values = points.flatMap { point -> [Double] in
            let optionals: [Double?] = [point.wind, point.gust, point.temperature, point.precipitation, point.cloudCover, point.humidity, point.pressure, point.wave]
            return [point.date.timeIntervalSince1970] + optionals.map { $0 ?? -.greatestFiniteMagnitude }
        }
    }
}

private struct AnimatedGraphPoints<Content: View>: View, Animatable {
    let from: [ForecastGraphPoint]
    let to: [ForecastGraphPoint]
    var progress: Double
    let content: ([ForecastGraphPoint]) -> Content

    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        content(progress >= 1 || from.isEmpty ? to : blended)
    }

    private var blended: [ForecastGraphPoint] {
        let old = Dictionary(from.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let t = progress
        func mix(_ a: Double?, _ b: Double?) -> Double? {
            guard let a, let b else { return b }
            return a + (b - a) * t
        }
        return to.map { point in
            guard let start = old[point.id] else { return point }
            return ForecastGraphPoint(
                id: point.id,
                date: point.date,
                wind: mix(start.wind, point.wind),
                gust: mix(start.gust, point.gust),
                direction: point.direction,
                cloudCover: mix(start.cloudCover, point.cloudCover),
                humidity: mix(start.humidity, point.humidity),
                pressure: mix(start.pressure, point.pressure),
                temperature: mix(start.temperature, point.temperature),
                precipitation: mix(start.precipitation, point.precipitation),
                wave: mix(start.wave, point.wave),
                cloudCoverLow: mix(start.cloudCoverLow, point.cloudCoverLow),
                cloudCoverMid: mix(start.cloudCoverMid, point.cloudCoverMid),
                cloudCoverHigh: mix(start.cloudCoverHigh, point.cloudCoverHigh),
                isNight: point.isNight
            )
        }
    }
}

#if DEBUG
#Preview("Unavailable") {
    ForecastGraphView(
        forecast: .init(),
        selectedHour: .constant(nil),
        windSpeedUnit: .constant(.knots)
    )
}
#endif
#endif
