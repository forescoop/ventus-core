import XCTest
@testable import Ventus

final class SearchQueryEmojiTests: XCTestCase {
    func testEmojiAreRemovedAndTextIsKept() {
        XCTAssertEqual("😁😁 Bariloche 👍🏽".withoutEmoji, " Bariloche ")
        XCTAssertEqual("São Paulo, 1234 #42".withoutEmoji, "São Paulo, 1234 #42")
        XCTAssertEqual("東京 Zürich".withoutEmoji, "東京 Zürich")
        XCTAssertEqual("👨‍👩‍👧1️⃣🇦🇷".withoutEmoji, "1")
    }
}
