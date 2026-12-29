import XCTest
import VentusGraph
@testable import Ventus

final class WindDirectionStyleTests: XCTestCase {
    func testLettersUseTheNearestOfSixteenPoints() {
        let expected: [(Double, String)] = [
            (0, "N"), (11, "N"), (12, "NNE"), (45, "NE"), (90, "E"), (180, "S"),
            (270, "W"), (302, "WNW"), (304, "NW"), (348, "NNW"), (349, "N"), (360, "N"), (-90, "W"), (450, "E")
        ]
        for (degrees, letters) in expected {
            XCTAssertEqual(WindCompass.letters(for: degrees), letters, "\(degrees)")
        }
    }

    func testLettersFollowTheLanguage() {
        let expected = ["en_US": "WNW", "es_AR": "ONO", "fr_FR": "ONO", "pt_BR": "ONO", "de_DE": "WNW"]
        for (identifier, letters) in expected {
            XCTAssertEqual(WindCompass.letters(for: 292, locale: Locale(identifier: identifier)), letters, identifier)
        }
        XCTAssertEqual(WindCompass.letters(for: 90, locale: Locale(identifier: "de_DE")), "O")
        XCTAssertEqual(WindCompass.letters(for: 270, locale: Locale(identifier: "es_AR")), "O")
    }

    func testTheNameInForecastDataIsNotShiftedByOnePoint() {
        XCTAssertEqual(WindDirection(value: 0).name, "N")
        XCTAssertEqual(WindDirection(value: 270).name, "W")
        XCTAssertEqual(WindDirection(value: 360).name, "N")
    }

    func testTappingGoesThroughTheFourStyles() {
        var style = WindDirectionDisplayMode.arrow
        var visited: [WindDirectionDisplayMode] = []
        for _ in 0..<4 {
            visited.append(style)
            style = style.next
        }
        XCTAssertEqual(visited, [.arrow, .strength, .letters, .degrees])
        XCTAssertEqual(style, .arrow)
    }

    func testArrowsPointWhereTheWindGoesAndLettersSayWhereItComesFrom() {
        XCTAssertEqual(WindDirectionDisplayMode.arrow.text(forWindFrom: 315), "↘")
        XCTAssertEqual(WindDirectionDisplayMode.letters.text(forWindFrom: 315, locale: Locale(identifier: "en")), "NW")
        XCTAssertEqual(WindDirectionDisplayMode.degrees.text(forWindFrom: 315), "315°")
    }

    func testStrengthGrowsInFourSteps() {
        XCTAssertEqual([0, 8.9, 9, 16.9, 17, 24.9, 25, 60].map { WindStrength(knots: $0) },
                       [.light, .light, .moderate, .moderate, .strong, .strong, .veryStrong, .veryStrong])
    }
}
