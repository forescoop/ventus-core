import XCTest
import VentusGraph

final class ForecastGraphMissingValueTests: XCTestCase {
    func testRunsSplitAtMissingValues() {
        XCTAssertEqual(ForecastGraphPoint.runs([1, 2, nil, 4]), [0..<2, 3..<4])
        XCTAssertEqual(ForecastGraphPoint.runs([nil, nil]), [])
        XCTAssertEqual(ForecastGraphPoint.runs([0, 0, 0]), [0..<3])
    }

    func testMissingValuesStayMissing() {
        let point = ForecastGraphPoint(id: "0", date: .now, wind: 0, gust: nil, direction: nil, cloudCover: nil, humidity: nil, pressure: nil, temperature: nil, precipitation: 0)
        XCTAssertEqual(point.wind, 0)
        XCTAssertNil(point.humidity)
        XCTAssertNil(point.cloudCover)
        XCTAssertEqual(point.precipitation, 0)
    }
}
