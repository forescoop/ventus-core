import XCTest
@testable import Ventus

final class ForecastPlaceNameTests: XCTestCase {
    func testDropsStreetAndPostalCode() {
        XCTAssertEqual(ForecastPlaceName.compact("Mariano Moreno 1234, N3300 Posadas, Misiones"), "Posadas, Misiones")
        XCTAssertEqual(ForecastPlaceName.compact("1 Infinite Loop, Cupertino, CA 95014"), "Cupertino, CA")
        XCTAssertEqual(ForecastPlaceName.compact("Av. Corrientes 1500, C1042AAP CABA"), "CABA")
    }

    func testKeepsNamesWithoutAddress() {
        XCTAssertEqual(ForecastPlaceName.compact("Lago 9 de Julio"), "Lago 9 de Julio")
        XCTAssertEqual(ForecastPlaceName.compact("Bariloche, Río Negro"), "Bariloche, Río Negro")
        XCTAssertEqual(ForecastPlaceName.compact("1234, 5678"), "1234, 5678")
    }
}
