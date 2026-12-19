//
//  MapLocationPicker.swift
//  Ventus
//
//  Created by Javier on 23/07/2026.
//  Copyright © 2026 Ventus. All rights reserved.

#if !os(watchOS) && !os(tvOS)
import CoreLocation
import MapKit
import SwiftUI

public struct MapLocationPicker: View {
    private enum MapDisplayStyle: String, CaseIterable, Identifiable {
        case outdoors
        case satellite
        case hybrid

        var id: Self { self }

        var label: String {
            switch self {
            case .outdoors: "Outdoors"
            case .satellite: "Satellite"
            case .hybrid: "Hybrid"
            }
        }

        var symbolName: String {
            switch self {
            case .outdoors: "mountain.2"
            case .satellite: "globe.americas.fill"
            case .hybrid: "map.fill"
            }
        }
    }

    let initialCoordinate: CLLocationCoordinate2D?
    let isSelectionEnabled: Bool
    let onSelection: (CLLocationCoordinate2D) -> Void
    let savedLocations: [SavedMapLocation]
    let favoriteLocations: [SavedMapLocation]
    let forecast: SpotForecast?
    let selectedForecastHour: String?
    /// True when the map is a view in the Mac window rather than a sheet:
    /// no navigation stack of its own and no Cancel button (#578).
    let isEmbedded: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var selectedCoordinate: CLLocationCoordinate2D?
    @State private var position: MapCameraPosition = .automatic
    /// Remembered across launches (#471); an unknown stored value falls back to Outdoors.
    @AppStorage("map.style") private var displayStyle: MapDisplayStyle = .outdoors

    public init(
        initialCoordinate: CLLocationCoordinate2D? = nil,
        isSelectionEnabled: Bool = true,
        savedLocations: [SavedMapLocation]? = nil,
        favoriteLocations: [SavedMapLocation] = [],
        forecast: SpotForecast? = nil,
        selectedForecastHour: String? = nil,
        isEmbedded: Bool = false,
        environment: AppEnvironment,
        onSelection: @escaping (CLLocationCoordinate2D) -> Void
    ) {
        self.initialCoordinate = initialCoordinate
        self.isSelectionEnabled = isSelectionEnabled
        self.savedLocations = savedLocations ?? environment.savedMapLocationStore.load()
        self.favoriteLocations = favoriteLocations.filter { favorite in
            !(savedLocations ?? environment.savedMapLocationStore.load()).contains {
                SavedMapLocationStore.isSameLocation($0, favorite)
            }
        }
        self.forecast = forecast
        self.selectedForecastHour = selectedForecastHour
        self.isEmbedded = isEmbedded
        self.onSelection = onSelection
        _selectedCoordinate = State(initialValue: initialCoordinate)
        let startCoordinate = initialCoordinate
            ?? forecast?.location?.coordinate
            ?? self.savedLocations.first?.coordinate
            ?? self.favoriteLocations.first?.coordinate
        if let startCoordinate {
            _position = State(initialValue: .region(MKCoordinateRegion(
                center: startCoordinate,
                latitudinalMeters: 3000,
                longitudinalMeters: 3000
            )))
        }
    }

    public var body: some View {
        if isEmbedded {
            pickerContent
        } else {
            NavigationStack {
                pickerContent
            }
        }
    }

    private var pickerContent: some View {
        MapReader { proxy in
            map
            .onTapGesture { point in
                guard isSelectionEnabled else { return }
                selectedCoordinate = proxy.convert(point, from: .local)
            }
        }
        .navigationTitle(isSelectionEnabled ? "Pick location".localized : "")
        .toolbar {
            if !isEmbedded {
                ToolbarItem(placement: .cancellationAction) {
#if os(macOS)
                    Button("Cancel") { dismiss() }
#else
                    Button("Close", systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
#endif
                }
            }
            if isSelectionEnabled {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Use Location") {
                        if let selectedCoordinate {
                            onSelection(selectedCoordinate)
                        }
                    }
                    .disabled(selectedCoordinate == nil)
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Picker("Map style", selection: $displayStyle) {
                        ForEach(MapDisplayStyle.allCases) { style in
                            Label(style.label, systemImage: style.symbolName).tag(style)
                        }
                    }
                } label: {
                    Label("Map style", systemImage: displayStyle.symbolName)
                        .labelStyle(.iconOnly)
                }
            }
        }
        .trackScreenView("Map Location Picker")
    }

    private var map: some View {
        mapContent.mapStyle(mapStyle)
    }

    private var mapStyle: MapStyle {
        switch displayStyle {
        case .outdoors:
            .standard(elevation: .realistic, pointsOfInterest: .including(outdoorPlaces))
        case .satellite:
            .imagery(elevation: .realistic)
        case .hybrid:
            .hybrid(elevation: .realistic, pointsOfInterest: .including(outdoorPlaces))
        }
    }

    private var mapContent: some View {
        Map(position: $position) {
            ForecastLocationAnnotations(
                savedLocations: savedLocations,
                favoriteLocations: favoriteLocations,
                forecast: forecast,
                selectedHour: selectedForecastHour
            )
            if let selectedCoordinate {
                if !(savedLocations + favoriteLocations).contains(where: { isSameCoordinate($0.coordinate, selectedCoordinate) }) {
                    Marker("Selected location", coordinate: selectedCoordinate)
                }
            }
        }
        .mapControls {
            MapCompass()
            MapPitchToggle()
            MapScaleView()
        }
    }

    private var outdoorPlaces: [MKPointOfInterestCategory] {
        [.beach, .campground, .marina, .nationalPark, .park]
    }

    private func isSameCoordinate(_ lhs: CLLocationCoordinate2D, _ rhs: CLLocationCoordinate2D) -> Bool {
        abs(lhs.latitude - rhs.latitude) < 0.0001 && abs(lhs.longitude - rhs.longitude) < 0.0001
    }
}

#Preview("Map location picker") {
    MapLocationPicker(initialCoordinate: CLLocationCoordinate2D(latitude: -41.13, longitude: -71.31), environment: .preview, onSelection: { _ in })
}
#endif
