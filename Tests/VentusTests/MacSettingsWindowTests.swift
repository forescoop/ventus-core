#if os(macOS)
import XCTest
@testable import Ventus

@MainActor
final class MacSettingsWindowTests: XCTestCase {
    private func units(wind: WindSpeedUnit, pressure: PressureUnit) -> ForecastUnitPreferences {
        ForecastUnitPreferences(
            temperatureUnit: .celsius,
            windSpeedUnit: wind,
            waveHeightUnit: .meters,
            pressureUnit: pressure,
            precipitationUnit: .millimeters,
            freezingLevelUnit: .meters
        )
    }

    func testValuesFollowUnitsChangedInTheMainWindow() {
        let environment = AppEnvironment.preview
        for wind in WindSpeedUnit.allCases {
            let saved = units(wind: wind, pressure: .inchesOfMercury)
            environment.ventusForecastUnitStore.save(saved)
            XCTAssertEqual(VentusSettingsValues(environment: environment).units, saved)
        }
    }

    func testValuesFollowTheViewChosenInTheMainWindow() {
        let environment = AppEnvironment.preview
        for mode in ForecastViewMode.allCases {
            environment.forecastViewModeStore.save(mode)
            XCTAssertEqual(VentusSettingsValues(environment: environment).forecastViewMode, mode)
        }
    }
}
#endif
