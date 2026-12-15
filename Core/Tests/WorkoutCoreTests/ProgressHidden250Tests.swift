import XCTest
@testable import WorkoutCore

/* 2.50, T12: the closing line of Progress that counts the parts left out because nothing is logged for them yet. */
final class ProgressHidden250Tests: XCTestCase {
    func testTheLineCountsTheWaitingParts() {
        XCTAssertNil(ProgressHidden.line(count: 0))
        XCTAssertNil(ProgressHidden.line(count: -1))
        XCTAssertEqual(ProgressHidden.line(count: 1), "1 part appears once more is logged")
        XCTAssertEqual(ProgressHidden.line(count: 2), "2 parts appear once more is logged")
        XCTAssertEqual(ProgressHidden.count([]), 0)
        XCTAssertEqual(ProgressHidden.count([true, false, true, true]), 3)
        XCTAssertEqual(ProgressHidden.line(count: ProgressHidden.count([false, false])), nil)
    }
}
