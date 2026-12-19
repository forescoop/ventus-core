//
//  ForecastGraphCanvas.swift
//  VentusGraph package
//
//  Created by Javier on 08/02/26.
//  Copyright © 2026 Mobile Patagonia. All rights reserved.
//

import Observation
import SwiftUI

public struct ForecastGraphCanvas: View {
    public let points: [ForecastGraphPoint]
    @Binding public var selectedID: String?
    public let windUnitLabel: String
    public let windToKnots: Double
    public let windColorStops: [ForecastGraphColorStop]
    public let temperatureColorStops: [ForecastGraphColorStop]
    public let temperatureUnitLabel: String
    public let temperatureToCelsius: @Sendable (Double) -> Double
    public let waveUnitLabel: String
    public let pressureUnitLabel: String
    public let pressureFromHectopascals: @Sendable (Double) -> Double
    public let pressureFractionDigits: Int
    public let precipitationUnitLabel: String
    public let precipitationFromMillimeters: @Sendable (Double) -> Double
    public let precipitationFractionDigits: Int
    public let timeZone: TimeZone
    private let samples: [ForecastGraphPoint]
    private let events: [ForecastGraphPoint]
    private let startDate: Date
    private let endDate: Date
    private let typicalStep: Double
    private let labelAnchor: Int

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.locale) private var locale
#if os(iOS) || os(visionOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
#endif
    @State private var scrollPosition = ScrollPosition(edge: .leading)
    @State private var didScrollToSelection = false
    @State private var showsInspector = false
    @State private var scroll = ForecastGraphScrollState()
    @AppStorage("graph.hiddenLayers") private var hiddenLayersRaw = ""

    public init(
        points: [ForecastGraphPoint],
        selectedID: Binding<String?>,
        windUnitLabel: String,
        windToKnots: Double = 1,
        windColorStops: [ForecastGraphColorStop] = ForecastGraphScale.windKnots,
        temperatureColorStops: [ForecastGraphColorStop] = ForecastGraphScale.temperatureCelsius,
        temperatureUnitLabel: String = "°C",
        temperatureToCelsius: @escaping @Sendable (Double) -> Double = { $0 },
        waveUnitLabel: String = "m",
        pressureUnitLabel: String = "hPa",
        pressureFromHectopascals: @escaping @Sendable (Double) -> Double = { $0 },
        pressureFractionDigits: Int = 0,
        precipitationUnitLabel: String = "mm",
        precipitationFromMillimeters: @escaping @Sendable (Double) -> Double = { $0 },
        precipitationFractionDigits: Int = 1,
        timeZone: TimeZone = .autoupdatingCurrent
    ) {
        self.points = points
        let samples = points.filter { !$0.isAstronomyEvent }
        self.samples = samples
        self.events = points.filter(\.isAstronomyEvent)
        self.startDate = samples.first?.date ?? .now
        self.endDate = samples.last?.date ?? .now
        self.typicalStep = Self.typicalStep(of: samples)
        var calendar = Calendar.autoupdatingCurrent
        calendar.timeZone = timeZone
        self.labelAnchor = samples.firstIndex { calendar.component(.hour, from: $0.date) % 3 == 0 } ?? 0
        _selectedID = selectedID
        self.windUnitLabel = windUnitLabel
        self.windToKnots = windToKnots
        self.windColorStops = windColorStops.count > 1 ? windColorStops : ForecastGraphScale.windKnots
        self.temperatureColorStops = temperatureColorStops.count > 1 ? temperatureColorStops : ForecastGraphScale.temperatureCelsius
        self.temperatureUnitLabel = temperatureUnitLabel
        self.temperatureToCelsius = temperatureToCelsius
        self.waveUnitLabel = waveUnitLabel
        self.pressureUnitLabel = pressureUnitLabel
        self.pressureFromHectopascals = pressureFromHectopascals
        self.pressureFractionDigits = pressureFractionDigits
        self.precipitationUnitLabel = precipitationUnitLabel
        self.precipitationFromMillimeters = precipitationFromMillimeters
        self.precipitationFractionDigits = precipitationFractionDigits
        self.timeZone = timeZone
    }

    private var calendar: Calendar {
        var calendar = Calendar.autoupdatingCurrent
        calendar.timeZone = timeZone
        return calendar
    }

    private var visibility: ForecastGraphLayerVisibility {
        get { ForecastGraphLayerVisibility(rawValue: hiddenLayersRaw) }
        nonmutating set { hiddenLayersRaw = newValue.rawValue }
    }

    private func shows(_ layer: ForecastGraphLayer) -> Bool { visibility.shows(layer) }

    private var availableLayers: [ForecastGraphLayer] {
        ForecastGraphLayer.allCases.filter { $0 != .wave || hasWaveData }
    }

    private var selectedIndex: Int? { samples.firstIndex { $0.id == selectedID } }

    static let hourWidth: CGFloat = 16
    static let horizontalInset: CGFloat = 14

    private var hourSpan: Double { max(endDate.timeIntervalSince(startDate) / 3_600, 1) }
    private var width: CGFloat { Self.horizontalInset * 2 + CGFloat(hourSpan) * Self.hourWidth }
    private var hasWaveData: Bool {
        points.contains { $0.wave != nil }
    }
    private var minimumHeight: CGFloat { hasWaveData ? 340 : 260 }

    private func x(for date: Date) -> CGFloat {
        Self.horizontalInset + CGFloat(date.timeIntervalSince(startDate) / 3_600) * Self.hourWidth
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            legend
                .padding(.horizontal)
            ScrollView(.horizontal) {
                Canvas(opaque: false, colorMode: .linear, rendersAsynchronously: true) { context, size in
                    draw(in: &context, size: size)
                }
                .frame(width: width)
                .frame(minHeight: minimumHeight, maxHeight: .infinity)
                .contentShape(Rectangle())
#if !os(tvOS)
                .simultaneousGesture(SpatialTapGesture().onEnded { value in
                    handleTap(at: value.location.x)
                })
#endif
                .overlay(alignment: .topLeading) {
                    ForecastGraphScrollReader { inspector }
                }
            }
            .overlay(alignment: .topLeading) {
                Text(ForecastTimeFormat.zoneLabel(timeZone, at: startDate))
                    .font(.caption2.weight(.medium).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, 6)
                    .frame(height: 18)
                    .background(.background, in: Capsule())
                    .padding(.leading, 2)
                    .padding(.top, 18)
                    .allowsHitTesting(false)
            }
            .scrollPosition($scrollPosition)
            .scrollIndicators(.hidden)
            .frame(maxHeight: .infinity)
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.containerSize.width
            } action: { _, viewportWidth in
                scroll.viewportWidth = viewportWidth
                scrollToSelection(viewportWidth: viewportWidth)
            }
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentOffset.x
            } action: { _, offset in
                scroll.offset = offset
            }
        }
        .onChange(of: selectedID) { _, _ in
            if selectedIndex == nil { showsInspector = false }
        }
        .accessibilityLabel(hasWaveData
            ? "Wind, gust, cloud cover, humidity, pressure, temperature, precipitation and wave forecast graph"
            : "Wind, gust, cloud cover, humidity, pressure, temperature and precipitation forecast graph")
    }

    @ViewBuilder private var legend: some View {
        if usesWrappingLegend {
            ForecastGraphFlowLayout(spacing: 14, lineSpacing: 8) {
                legendItems
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        } else {
            ScrollView(.horizontal) {
                HStack(spacing: 14) {
                    legendItems
                }
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    private var usesWrappingLegend: Bool { !isCompactWidth }

    private var isCompactWidth: Bool {
#if os(iOS) || os(visionOS)
        horizontalSizeClass == .compact
#else
        false
#endif
    }

    @ViewBuilder private var legendItems: some View {
        ForEach(availableLayers) { layer in
            legendItem(layer)
        }
    }

    private func legendItem(_ layer: ForecastGraphLayer) -> some View {
        let swatch = swatch(for: layer)
        let isHidden = !shows(layer)
        return ForecastGraphLegendItem(label: legendTitle(for: layer), color: swatch.color, style: swatch.style, isHidden: isHidden)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.easeInOut(duration: 0.2)) { visibility.toggle(layer) }
            }
            .onLongPressGesture(minimumDuration: 0.4) {
                withAnimation(.easeInOut(duration: 0.2)) { visibility.isolate(layer, among: availableLayers) }
            }
            .help(layer.detail)
            .accessibilityAddTraits(.isButton)
            .accessibilityValue(isHidden ? Text("Hidden") : Text("Shown"))
            .accessibilityHint(Text("Shows or hides this layer"))
            .accessibilityAction(named: Text("Isolate")) {
                visibility.isolate(layer, among: availableLayers)
            }
    }

    private func legendTitle(for layer: ForecastGraphLayer) -> Text {
        switch layer {
        case .wind: Text("Wind (\(windUnitLabel))")
        case .temperature: Text("Temperature (\(temperatureUnitLabel))")
        default: Text(layer.title)
        }
    }

    private func swatch(for layer: ForecastGraphLayer) -> (color: Color, style: ForecastGraphSwatch.Style) {
        switch layer {
        case .wind: (.primary, .line)
        case .gusts: (.clear, .gradient(ForecastGraphScale.gradientStops(for: windColorStops, from: 0, to: 35)))
        case .cloud: (.gray.opacity(0.55), .area)
        case .humidity: (.green, .line)
        case .pressure: (.blue, .line)
        case .temperature: (.clear, .gradientDot(ForecastGraphScale.gradientStops(for: temperatureColorStops, from: 5, to: 30)))
        case .rain: (.blue.opacity(0.6), .bar)
        case .direction: (.primary, .arrow)
        case .wave: (.indigo, .area)
        }
    }

    @ViewBuilder private var inspector: some View {
        if showsInspector, let index = selectedIndex {
            let sample = samples[index]
            let cardWidth: CGFloat = 236
            let gap: CGFloat = 14
            let selectedX = x(for: sample.date)
            let scrollOffset = scroll.offset
            let visibleRight = scrollOffset + (scroll.viewportWidth > 0 ? scroll.viewportWidth : width)
            let fitsRight = selectedX + gap + cardWidth <= visibleRight
            let proposed = fitsRight ? selectedX + gap : selectedX - gap - cardWidth
            let cardX = min(max(proposed, scrollOffset + 4), max(visibleRight - cardWidth - 4, scrollOffset + 4))
            if selectedX < scrollOffset || selectedX > visibleRight {
                offscreenChip(for: sample, isLeading: selectedX < scrollOffset, visibleRight: visibleRight)
            } else {
            ForecastGraphInspector(
                point: sample,
                title: "\(sample.date.formatted(Date.FormatStyle(timeZone: timeZone).weekday(.wide).month(.wide).day())) · \(hourLabel(for: sample.date))",
                layers: availableLayers.filter(shows),
                swatch: swatch(for:),
                windUnitLabel: windUnitLabel,
                waveUnitLabel: waveUnitLabel,
                temperatureUnitLabel: temperatureUnitLabel,
                pressureUnitLabel: pressureUnitLabel,
                pressureFromHectopascals: pressureFromHectopascals,
                pressureFractionDigits: pressureFractionDigits,
                precipitationUnitLabel: precipitationUnitLabel,
                precipitationFromMillimeters: precipitationFromMillimeters,
                precipitationFractionDigits: precipitationFractionDigits
            )
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.easeOut(duration: 0.15)) { showsInspector = false }
            }
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(Text("Closes the details"))
            .offset(x: cardX, y: 44)
            .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: fitsRight ? .leading : .trailing)))
            .id(sample.id)
            }
        }
    }

    private func offscreenChip(for sample: ForecastGraphPoint, isLeading: Bool, visibleRight: CGFloat) -> some View {
        let wind = sample.wind.map { " · \(Int($0.rounded())) \(windUnitLabel)" } ?? ""
        let label = "\(sample.date.formatted(Date.FormatStyle(timeZone: timeZone).weekday(.abbreviated))) \(hourLabel(for: sample.date))\(wind)"
        let leadingEdge = scroll.offset + 4
        let trailingEdge = visibleRight - 4
        return Button {
            let target = x(for: sample.date) - (scroll.viewportWidth > 0 ? scroll.viewportWidth : width) / 3
            withAnimation(.snappy) { scrollPosition.scrollTo(x: min(max(target, 0), max(width - scroll.viewportWidth, 0))) }
        } label: {
            Label(label, systemImage: isLeading ? "chevron.left" : "chevron.right")
                .labelStyle(ForecastGraphChipLabelStyle(isLeading: isLeading))
                .font(.footnote.weight(.semibold).monospacedDigit())
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.regularMaterial, in: Capsule())
                .overlay { Capsule().stroke(Color.primary.opacity(0.12)) }
        }
        .buttonStyle(.plain)
        .foregroundStyle(.tint)
        .fixedSize()
        .alignmentGuide(.leading) { isLeading ? -leadingEdge : -trailingEdge + $0.width }
        .offset(y: 44)
        .transition(.opacity)
        .accessibilityHint("Scrolls back to the selected hour")
    }

    private func handleTap(at locationX: CGFloat) {
        if showsInspector {
            withAnimation(.easeOut(duration: 0.15)) { showsInspector = false }
            return
        }
        selectSample(at: locationX)
        withAnimation(.snappy(duration: 0.25)) { showsInspector = true }
    }

    private func selectSample(at locationX: CGFloat) {
        guard !samples.isEmpty else { return }
        let date = startDate.addingTimeInterval(Double((locationX - Self.horizontalInset) / Self.hourWidth) * 3_600)
        guard let nearest = samples.min(by: { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }) else { return }
        selectedID = nearest.id
    }

    private func scrollToSelection(viewportWidth: CGFloat) {
        guard !didScrollToSelection, viewportWidth > 0,
              let selected = samples.first(where: { $0.id == selectedID }) else { return }
        didScrollToSelection = true
        let target = x(for: selected.date) - viewportWidth / 3
        let maximum = max(width - viewportWidth, 0)
        let offset = min(max(target, 0), maximum)
        scrollPosition.scrollTo(x: offset)
        scroll.offset = offset
        showsInspector = !isCompactWidth
    }

    private struct Layout {
        let axis: CGRect
        let wind: CGRect
        let weather: CGRect
        let wave: CGRect?
        var top: CGFloat { wind.minY }
        var bottom: CGFloat { wave?.maxY ?? weather.maxY }
    }

    private func layout(for size: CGSize) -> Layout {
        let axis = CGRect(x: 0, y: 0, width: size.width, height: 36)
        let waveHeight: CGFloat = hasWaveData ? 90 : 0
        let available = max(size.height - axis.maxY - waveHeight - (hasWaveData ? 24 : 0) - 8, 180)
        let gap: CGFloat = 26
        let windHeight = (available - gap) * 0.5
        let wind = CGRect(x: 0, y: axis.maxY + 4, width: size.width, height: windHeight)
        let weather = CGRect(x: 0, y: wind.maxY + gap, width: size.width, height: available - gap - windHeight)
        let wave = hasWaveData ? CGRect(x: 0, y: weather.maxY + 24, width: size.width, height: waveHeight) : nil
        return Layout(axis: axis, wind: wind, weather: weather, wave: wave)
    }

    private static func typicalStep(of samples: [ForecastGraphPoint]) -> Double {
        guard samples.count > 1 else { return 1 }
        let steps = zip(samples, samples.dropFirst()).map { $1.date.timeIntervalSince($0.date) / 3_600 }.sorted()
        return max(steps[steps.count / 2], 0.25)
    }

    private var labelStride: Int {
        max(Int((3 / typicalStep).rounded()), 1)
    }

    private func labelIndices(offset: Int = 0, every multiplier: Int = 1) -> [Int] {
        let stride = labelStride * multiplier
        return samples.indices.filter { index in
            let distance = index - labelAnchor - offset * labelStride
            return distance >= 0 && distance % stride == 0
        }
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        guard !samples.isEmpty else { return }
        let layout = layout(for: size)
        drawNightShading(in: &context, layout: layout)
        drawTimeAxis(in: &context, layout: layout)
        drawAstronomyEvents(in: &context, layout: layout)
        drawWindPanel(in: &context, layout: layout)
        drawWeatherPanel(in: &context, layout: layout)
        if let wave = layout.wave {
            drawWavePanel(in: &context, rect: wave)
        }
        if let selected = samples.first(where: { $0.id == selectedID }) {
            let selectedX = x(for: selected.date)
            var selection = Path()
            selection.move(to: CGPoint(x: selectedX, y: layout.axis.maxY - 2))
            selection.addLine(to: CGPoint(x: selectedX, y: layout.bottom))
            context.stroke(selection, with: .color(.accentColor), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
            let label = context.resolve(
                Text(hourLabel(for: selected.date)).font(.caption2.weight(.bold).monospacedDigit()).foregroundStyle(.white)
            )
            let size = label.measure(in: CGSize(width: 120, height: 40))
            let pill = CGRect(x: selectedX - size.width / 2 - 8, y: 27 - size.height / 2 - 3, width: size.width + 16, height: size.height + 6)
            context.fill(Path(roundedRect: pill, cornerRadius: pill.height / 2), with: .color(.accentColor))
            context.draw(label, at: CGPoint(x: selectedX, y: 27))
        }
    }

    private func drawMarker(in context: inout GraphicsContext, at point: CGPoint, color: Color, radius: CGFloat = 4.5) {
        let outer = Path(ellipseIn: CGRect(x: point.x - radius - 1.5, y: point.y - radius - 1.5, width: (radius + 1.5) * 2, height: (radius + 1.5) * 2))
        let inner = Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2))
        context.fill(outer, with: .color(colorScheme == .dark ? .black : .white))
        context.fill(inner, with: .color(color))
        let core = Path(ellipseIn: CGRect(x: point.x - radius / 2.4, y: point.y - radius / 2.4, width: radius / 1.2, height: radius / 1.2))
        context.fill(core, with: .color(colorScheme == .dark ? .black : .white))
    }

    private func drawNightShading(in context: inout GraphicsContext, layout: Layout) {
        var intervals = [(start: Date, end: Date)]()
        for sample in samples where sample.isNight {
            if let last = intervals.last, sample.date.timeIntervalSince(last.end) <= 3 * 3_600 {
                intervals[intervals.count - 1].end = sample.date
            } else {
                intervals.append((sample.date, sample.date))
            }
        }
        for interval in intervals {
            let minX = max(x(for: interval.start.addingTimeInterval(-1_800)), Self.horizontalInset)
            let maxX = min(x(for: interval.end.addingTimeInterval(1_800)), x(for: endDate))
            let rect = CGRect(x: minX, y: layout.axis.minY, width: max(maxX - minX, 0), height: layout.bottom - layout.axis.minY)
            context.fill(Path(rect), with: .color(.secondary.opacity(0.09)))
        }
    }

    private func drawTimeAxis(in context: inout GraphicsContext, layout: Layout) {
        var day = calendar.startOfDay(for: startDate)
        while day <= endDate {
            let dayX = x(for: day)
            if day > startDate {
                var line = Path()
                line.move(to: CGPoint(x: dayX, y: layout.axis.minY))
                line.addLine(to: CGPoint(x: dayX, y: layout.bottom))
                context.stroke(line, with: .color(.secondary.opacity(0.45)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
            let labelX = max(dayX, Self.horizontalInset) + 4
            if labelX < x(for: endDate) - 30 {
                context.draw(
                    Text(dayLabel(for: day)).font(.caption.weight(.semibold)).foregroundStyle(.primary),
                    at: CGPoint(x: labelX, y: 9),
                    anchor: .leading
                )
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }

        let selectedX = samples.first { $0.id == selectedID }.map { x(for: $0.date) }
        var hour = calendar.dateInterval(of: .hour, for: startDate)?.start ?? startDate
        while hour <= endDate {
            let component = calendar.component(.hour, from: hour)
            let isUnderSelection = selectedX.map { abs(x(for: hour) - $0) < 32 } ?? false
            if hour >= startDate, component % 3 == 0, !isUnderSelection {
                context.draw(
                    Text(hourLabel(for: hour)).font(.caption2.monospacedDigit()).foregroundStyle(.secondary),
                    at: CGPoint(x: x(for: hour), y: 27)
                )
            }
            hour = hour.addingTimeInterval(3_600)
        }
    }

    private func drawAstronomyEvents(in context: inout GraphicsContext, layout: Layout) {
        for event in events {
            guard let symbolName = astronomySymbolName(for: event.id) else { continue }
            let eventX = x(for: event.date)
            guard eventX >= Self.horizontalInset, eventX <= x(for: endDate) else { continue }
            let color: Color = event.id.hasPrefix("moon:") ? .indigo : .orange
            context.draw(
                Text(Image(systemName: symbolName)).font(.caption2).foregroundStyle(color),
                at: CGPoint(x: eventX, y: layout.wind.minY + 6)
            )
        }
    }

    private func drawWindPanel(in context: inout GraphicsContext, layout: Layout) {
        let rect = layout.wind
        let maximum = max((samples.compactMap(\.gust).max() ?? 1) * 1.18, 10 / max(windToKnots, .ulpOfOne))
        let plotTop = rect.minY + 18
        let y: (Double) -> CGFloat = { rect.maxY - CGFloat(max($0, 0) / maximum) * (rect.maxY - plotTop) }
        let xs = samples.map { x(for: $0.date) }

        let gusts = samples.map(\.gust)
        var gustArea = Path()
        for run in ForecastGraphPoint.runs(gusts) {
            var area = smoothPath(run.compactMap { gusts[$0] }, xs: run.map { xs[$0] }, y: y)
            area.addLine(to: CGPoint(x: xs[run.upperBound - 1], y: rect.maxY))
            area.addLine(to: CGPoint(x: xs[run.lowerBound], y: rect.maxY))
            area.closeSubpath()
            gustArea.addPath(area)
        }
        let stops = ForecastGraphScale.gradientStops(
            for: windColorStops,
            from: 0,
            to: maximum * windToKnots,
            opacity: colorScheme == .dark ? 0.6 : 0.72,
            dimsBrightColors: colorScheme == .dark
        )
        if shows(.gusts) {
            context.fill(gustArea, with: .linearGradient(
                Gradient(stops: stops),
                startPoint: CGPoint(x: 0, y: rect.maxY),
                endPoint: CGPoint(x: 0, y: plotTop)
            ))
        }

        var baseline = Path()
        baseline.move(to: CGPoint(x: xs[0], y: rect.maxY))
        baseline.addLine(to: CGPoint(x: xs[xs.count - 1], y: rect.maxY))
        context.stroke(baseline, with: .color(.secondary.opacity(0.35)), lineWidth: 1)

        if shows(.wind) {
            for path in segments(samples.map(\.wind), xs: xs, y: y) {
                context.stroke(path, with: .color(.primary), lineWidth: 2)
            }
        }

        var labels = context
        labels.addFilter(.shadow(color: colorScheme == .dark ? .black.opacity(0.9) : .white.opacity(0.95), radius: 1.5))
        for index in labelIndices(every: 2) {
            let sample = samples[index]
            let gustPoint = sample.gust.map { CGPoint(x: xs[index], y: y($0)) }
            let windPoint = sample.wind.map { CGPoint(x: xs[index], y: y($0)) }
            if shows(.gusts), let gust = sample.gust, let gustPoint, windPoint.map({ $0.y - gustPoint.y >= 14 }) ?? true {
                context.draw(
                    Text(gust, format: .number.precision(.fractionLength(0)))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary),
                    at: CGPoint(x: gustPoint.x, y: gustPoint.y - 8)
                )
            }
            if shows(.wind), let wind = sample.wind, let windPoint {
                labels.draw(
                    Text(wind, format: .number.precision(.fractionLength(0)))
                        .font(.caption2.monospacedDigit().weight(.semibold)),
                    at: CGPoint(x: windPoint.x, y: windPoint.y - 9)
                )
            }
        }
        if shows(.direction) {
            for index in labelIndices() {
                let sample = samples[index]
                guard let direction = sample.direction else { continue }
                let windY = shows(.wind) ? sample.wind.map { y($0) + 14 } ?? rect.maxY - 10 : rect.maxY - 10
                var arrow = labels
                arrow.translateBy(x: xs[index], y: min(windY, rect.maxY + 14))
                arrow.rotate(by: .degrees(direction))
                arrow.draw(Text(Image(systemName: "arrow.down")).font(.caption2.weight(.bold)), at: .zero)
            }
        }
        if let index = selectedIndex {
            if shows(.gusts), let gust = samples[index].gust {
                drawMarker(in: &context, at: CGPoint(x: xs[index], y: y(gust)), color: .orange, radius: 3.5)
            }
            if shows(.wind), let wind = samples[index].wind {
                drawMarker(in: &context, at: CGPoint(x: xs[index], y: y(wind)), color: .accentColor)
            }
        }
    }

    private func drawWeatherPanel(in context: inout GraphicsContext, layout: Layout) {
        let rect = layout.weather
        let xs = samples.map { x(for: $0.date) }
        if shows(.cloud) {
            drawClouds(in: &context, rect: rect, xs: xs)
        }

        let barWidth = max(Self.hourWidth * CGFloat(typicalStep) - 3, 3)
        let rainLabelIndices = Set(labelIndices(every: 2))
        for (index, sample) in samples.enumerated() where shows(.rain) {
            guard let precipitation = sample.precipitation, precipitation > 0.05 else { continue }
            let barHeight = min(CGFloat(precipitation) * 14, rect.height * 0.4)
            context.fill(
                Path(roundedRect: CGRect(x: xs[index] - barWidth / 2, y: rect.maxY - barHeight, width: barWidth, height: barHeight), cornerRadius: 1),
                with: .color(.blue.opacity(0.55))
            )
            if precipitation >= 1, rainLabelIndices.contains(index) {
                context.draw(
                    Text(precipitationFromMillimeters(precipitation), format: .number.precision(.fractionLength(0...precipitationFractionDigits)))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.blue),
                    at: CGPoint(x: xs[index], y: rect.maxY - barHeight - 7)
                )
            }
        }

        let inner = rect.insetBy(dx: 0, dy: 14)
        let humidityY: (Double) -> CGFloat = { inner.maxY - CGFloat(min(max($0, 0), 100) / 100) * inner.height }
        if shows(.humidity) {
            for path in segments(samples.map(\.humidity), xs: xs, y: humidityY) {
                context.stroke(path, with: .color(.green), lineWidth: 1.5)
            }
        }
        for index in labelIndices(every: 4) where shows(.humidity) {
            guard let humidity = samples[index].humidity else { continue }
            context.draw(
                Text(humidity, format: .number.precision(.fractionLength(0)))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.green),
                at: CGPoint(x: xs[index], y: humidityY(humidity) + 9)
            )
        }

        let pressureValues = samples.map { $0.pressure.flatMap { $0 > 0 ? $0 : nil } }
        let pressures = pressureValues.compactMap { $0 }
        if shows(.pressure), let low = pressures.min(), let high = pressures.max() {
            let center = (low + high) / 2
            let halfSpan = max((high - low) / 2 + 2, 6)
            let pressureY: (Double) -> CGFloat = { value in
                let normalized = (value - (center - halfSpan)) / (halfSpan * 2)
                return inner.maxY - CGFloat(normalized) * inner.height
            }
            for path in segments(pressureValues, xs: xs, y: pressureY) {
                context.stroke(path, with: .color(.blue), lineWidth: 1.5)
            }
            for index in labelIndices(offset: 2, every: 4) {
                guard let pressure = pressureValues[index] else { continue }
                context.draw(
                    Text(pressureFromHectopascals(pressure), format: .number.precision(.fractionLength(pressureFractionDigits)).grouping(.never))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.blue),
                    at: CGPoint(x: xs[index], y: pressureY(pressure) - 8)
                )
            }
            if let index = selectedIndex, let pressure = pressureValues[index] {
                drawMarker(in: &context, at: CGPoint(x: xs[index], y: pressureY(pressure)), color: .blue, radius: 3.5)
            }
        }
        if shows(.humidity), let index = selectedIndex, let humidity = samples[index].humidity {
            drawMarker(in: &context, at: CGPoint(x: xs[index], y: humidityY(humidity)), color: .green, radius: 3.5)
        }

        let temperatureValues = samples.map(\.temperature)
        let temperatures = temperatureValues.compactMap { $0 }
        if shows(.temperature), let low = temperatures.min(), let high = temperatures.max() {
            let center = (low + high) / 2
            let halfSpan = max((high - low) / 2 + 1.5, 4)
            let band = inner.insetBy(dx: 0, dy: 10)
            let temperatureY: (Double) -> CGFloat = { value in
                let normalized = (value - (center - halfSpan)) / (halfSpan * 2)
                return band.maxY - CGFloat(normalized) * band.height
            }
            for path in segments(temperatureValues, xs: xs, y: temperatureY) {
                context.stroke(path, with: .color(.primary.opacity(0.7)), lineWidth: 1)
            }
            var bubbleIndices = labelIndices(every: 2)
            if let selected = selectedIndex {
                bubbleIndices.removeAll { abs($0 - selected) < labelStride }
                bubbleIndices.append(selected)
            }
            for index in bubbleIndices {
                guard let value = temperatureValues[index] else { continue }
                let center = CGPoint(x: xs[index], y: temperatureY(value))
                let isSelected = index == selectedIndex
                let radius: CGFloat = isSelected ? 12 : 10
                let circle = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                if isSelected {
                    let ring = Path(ellipseIn: CGRect(x: center.x - radius - 3, y: center.y - radius - 3, width: (radius + 3) * 2, height: (radius + 3) * 2))
                    context.fill(ring, with: .color(.accentColor))
                }
                context.fill(circle, with: .color(ForecastGraphScale.color(for: temperatureToCelsius(value), in: temperatureColorStops)))
                context.stroke(circle, with: .color(.black.opacity(0.55)), lineWidth: 0.75)
                context.draw(
                    Text(value, format: .number.precision(.fractionLength(0)))
                        .font(.caption2.weight(.bold).monospacedDigit())
                        .foregroundStyle(.black),
                    at: center
                )
            }
        }
    }

    private func drawClouds(in context: inout GraphicsContext, rect: CGRect, xs: [CGFloat]) {
        let hasLayers = samples.contains { $0.cloudCoverLow != nil || $0.cloudCoverMid != nil || $0.cloudCoverHigh != nil }
        let layerHeight = rect.height * 0.32
        func fraction(_ value: Double?) -> CGFloat { CGFloat(min(max(value ?? 0, 0), 100) / 100) }

        let presence: [Double?] = samples.map { $0.cloudCover != nil || $0.cloudCoverLow != nil || $0.cloudCoverMid != nil || $0.cloudCoverHigh != nil ? 0 : nil }
        for run in ForecastGraphPoint.runs(presence) {
            let part = run.map { samples[$0] }
            let partXs = run.map { xs[$0] }
            if hasLayers {
                let high = part.map { Double(fraction($0.cloudCoverHigh)) }
                var highArea = Path()
                highArea.move(to: CGPoint(x: partXs[0], y: rect.minY))
                appendCurve(to: &highArea, values: high, xs: partXs, y: { rect.minY + CGFloat($0) * layerHeight })
                highArea.addLine(to: CGPoint(x: partXs[partXs.count - 1], y: rect.minY))
                highArea.closeSubpath()
                context.fill(highArea, with: .color(.gray.opacity(0.22)))

                let mid = part.map { Double(fraction($0.cloudCoverMid)) }
                var midArea = Path()
                appendCurve(to: &midArea, values: mid, xs: partXs, y: { rect.midY - CGFloat($0) * layerHeight / 2 })
                appendCurve(to: &midArea, values: mid.reversed(), xs: partXs.reversed(), y: { rect.midY + CGFloat($0) * layerHeight / 2 })
                midArea.closeSubpath()
                context.fill(midArea, with: .color(.gray.opacity(0.32)))

                let low = part.map { Double(fraction($0.cloudCoverLow)) }
                var lowArea = Path()
                lowArea.move(to: CGPoint(x: partXs[0], y: rect.maxY))
                appendCurve(to: &lowArea, values: low, xs: partXs, y: { rect.maxY - CGFloat($0) * layerHeight })
                lowArea.addLine(to: CGPoint(x: partXs[partXs.count - 1], y: rect.maxY))
                lowArea.closeSubpath()
                context.fill(lowArea, with: .color(.gray.opacity(0.45)))
            } else {
                let total = part.map { Double(fraction($0.cloudCover)) }
                var area = Path()
                area.move(to: CGPoint(x: partXs[0], y: rect.minY))
                appendCurve(to: &area, values: total, xs: partXs, y: { rect.minY + CGFloat($0) * rect.height * 0.5 })
                area.addLine(to: CGPoint(x: partXs[partXs.count - 1], y: rect.minY))
                area.closeSubpath()
                context.fill(area, with: .color(.gray.opacity(0.35)))
            }
        }
    }

    private func drawWavePanel(in context: inout GraphicsContext, rect: CGRect) {
        guard shows(.wave) else { return }
        let xs = samples.map { x(for: $0.date) }
        let maxWave = max(samples.compactMap(\.wave).max() ?? 1, 1)
        let waveY: (Double) -> CGFloat = { rect.maxY - CGFloat($0 / maxWave) * (rect.height - 14) }
        let waveValues = samples.map(\.wave)
        for run in ForecastGraphPoint.runs(waveValues) {
            var waveArea = smoothPath(run.compactMap { waveValues[$0] }, xs: run.map { xs[$0] }, y: waveY)
            waveArea.addLine(to: CGPoint(x: xs[run.upperBound - 1], y: rect.maxY))
            waveArea.addLine(to: CGPoint(x: xs[run.lowerBound], y: rect.maxY))
            waveArea.closeSubpath()
            context.fill(waveArea, with: .color(.indigo.opacity(0.25)))
        }
        for path in segments(waveValues, xs: xs, y: waveY) {
            context.stroke(path, with: .color(.indigo), lineWidth: 1.5)
        }
        if let index = selectedIndex, let wave = samples[index].wave {
            drawMarker(in: &context, at: CGPoint(x: xs[index], y: waveY(wave)), color: .indigo, radius: 3.5)
        }
        for index in labelIndices(every: 2) where samples[index].wave != nil {
            let point = CGPoint(x: xs[index], y: waveY(samples[index].wave ?? 0))
            context.draw(
                Text(samples[index].wave ?? 0, format: .number.precision(.fractionLength(1))).font(.caption2.monospacedDigit()),
                at: CGPoint(x: point.x, y: point.y - 9)
            )
        }
    }

    private func segments(_ values: [Double?], xs: [CGFloat], y: (Double) -> CGFloat) -> [Path] {
        ForecastGraphPoint.runs(values).map { run in
            smoothPath(run.compactMap { values[$0] }, xs: run.map { xs[$0] }, y: y)
        }
    }

    private func smoothPath(_ values: [Double], xs: [CGFloat], y: (Double) -> CGFloat) -> Path {
        var path = Path()
        appendCurve(to: &path, values: values, xs: xs, y: y)
        return path
    }

    private func appendCurve(to path: inout Path, values: [Double], xs: [CGFloat], y: (Double) -> CGFloat) {
        guard !values.isEmpty, values.count == xs.count else { return }
        func point(_ index: Int) -> CGPoint { CGPoint(x: xs[index], y: y(values[index])) }
        if path.isEmpty {
            path.move(to: point(0))
        } else {
            path.addLine(to: point(0))
        }
        guard values.count > 1 else { return }
        for index in 0..<(values.count - 1) {
            let previous = point(max(index - 1, 0))
            let start = point(index)
            let end = point(index + 1)
            let next = point(min(index + 2, values.count - 1))
            let control1 = CGPoint(x: start.x + (end.x - previous.x) / 6, y: start.y + (end.y - previous.y) / 6)
            let control2 = CGPoint(x: end.x - (next.x - start.x) / 6, y: end.y - (next.y - start.y) / 6)
            path.addCurve(to: end, control1: control1, control2: control2)
        }
    }

    private func dayLabel(for date: Date) -> String {
        date.formatted(Date.FormatStyle(timeZone: timeZone).weekday(.abbreviated).day().month(.defaultDigits))
    }

    private func hourLabel(for date: Date) -> String {
        ForecastTimeFormat.string(from: date, style: .compactHour, timeZone: timeZone, locale: locale)
    }

    private func astronomySymbolName(for id: String) -> String? {
        guard id.hasPrefix("sun:") || id.hasPrefix("moon:") else { return nil }
        let parts = id.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        return parts.count >= 3 ? parts[1] : nil
    }
}

@MainActor
@Observable
final class ForecastGraphScrollState {
    var offset: CGFloat = 0
    var viewportWidth: CGFloat = 0
}

private struct ForecastGraphScrollReader<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View { content() }
}

private struct ForecastGraphChipLabelStyle: LabelStyle {
    let isLeading: Bool

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            if isLeading { configuration.icon }
            configuration.title
            if !isLeading { configuration.icon }
        }
    }
}
