import XCTest
@testable import Ventus

final class ForecastContextHeaderTests: XCTestCase {
    func testShortElapsedUsesOneLetterUnits() {
        XCTAssertEqual(ForecastContextHeader.shortElapsed(30), "30s")
        XCTAssertEqual(ForecastContextHeader.shortElapsed(125), "2m")
        XCTAssertEqual(ForecastContextHeader.shortElapsed(7_300), "2h")
        XCTAssertEqual(ForecastContextHeader.shortElapsed(200_000), "2d")
    }
}
