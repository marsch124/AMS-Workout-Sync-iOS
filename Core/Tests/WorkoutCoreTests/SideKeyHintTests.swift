import XCTest
@testable import WorkoutCore

/* 2.26: the side list's ⌘ hint matches the row's keyboard shortcut. */
final class SideKeyHintTests: XCTestCase {
    func testHintIsTheRowsPlace() {
        XCTAssertEqual(SideKeyHint.label(row: 0), "\u{2318}1")
        XCTAssertEqual(SideKeyHint.label(row: 6), "\u{2318}7")
        XCTAssertNil(SideKeyHint.label(row: 9))
        XCTAssertNil(SideKeyHint.label(row: -1))
    }
}
