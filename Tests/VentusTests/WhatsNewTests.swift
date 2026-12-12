import XCTest
@testable import Ventus

final class WhatsNewTests: XCTestCase {
    func testLoadsSharedFile() throws {
        let whatsNew = try XCTUnwrap(WhatsNew.current)
        XCTAssertFalse(whatsNew.version.isEmpty)
        XCTAssertFalse(whatsNew.newItems(language: "en").isEmpty)
    }

    func testEveryItemHasEveryLanguage() throws {
        let whatsNew = try XCTUnwrap(WhatsNew.current)
        for item in whatsNew.new + whatsNew.soon {
            XCTAssertEqual(Set(item.keys), ["en", "es", "de", "fr", "pt"])
        }
    }

    func testFallsBackToEnglish() throws {
        let whatsNew = try XCTUnwrap(WhatsNew.current)
        XCTAssertEqual(whatsNew.newItems(language: "ja"), whatsNew.newItems(language: "en"))
    }
}
