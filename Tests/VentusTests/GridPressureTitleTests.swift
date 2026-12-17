import XCTest
@testable import Ventus

final class GridPressureTitleTests: XCTestCase {
    func testTheCompactGridExplainsShortPressure() {
        XCTAssertEqual(WindguruForecastGridView.pressureTitleUnit(.hectopascals, isCompact: true), "10__ hPa")
        XCTAssertEqual(WindguruForecastGridView.pressureTitleUnit(.millibars, isCompact: true), "10__ mbar")
        XCTAssertEqual(WindguruForecastGridView.pressureTitleUnit(.millimetersOfMercury, isCompact: true), "7__ mmHg")
        XCTAssertEqual(WindguruForecastGridView.pressureTitleUnit(.inchesOfMercury, isCompact: true), "inHg")
    }

    func testTheFullGridKeepsTheUnit() {
        for unit in PressureUnit.allCases {
            XCTAssertEqual(WindguruForecastGridView.pressureTitleUnit(unit, isCompact: false), unit.label)
        }
    }
}
