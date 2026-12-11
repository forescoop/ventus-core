import XCTest
@testable import Ventus

final class VentusAppGroupTests: XCTestCase {
    func testUsesTheValueFromInfoPlist() {
        XCTAssertEqual(VentusAppGroup.identifier(from: "group.org.forescoop.ventusdev"), "group.org.forescoop.ventusdev")
    }

    func testFallsBackToTheStoreGroup() {
        XCTAssertEqual(VentusAppGroup.identifier(from: nil), VentusAppGroup.defaultIdentifier)
        XCTAssertEqual(VentusAppGroup.identifier(from: "  "), VentusAppGroup.defaultIdentifier)
        XCTAssertEqual(VentusAppGroup.identifier(from: "$(VENTUS_APP_GROUP)"), VentusAppGroup.defaultIdentifier)
        XCTAssertEqual(VentusAppGroup.identifier(from: 42), VentusAppGroup.defaultIdentifier)
    }
}
