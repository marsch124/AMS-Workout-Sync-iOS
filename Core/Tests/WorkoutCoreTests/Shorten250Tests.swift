import XCTest
@testable import WorkoutCore

/* 2.50: a "shorten" suggestion never makes a session longer. */
final class Shorten250Tests: XCTestCase {
    func testShortenNeverLengthens() {
        // 59 planned, limit 58: the nearest five is 60 (longer!) — now 55.
        XCTAssertEqual(RuleBook.shortenTarget(planned: 59, limit: 58, floor: 40), 55)
        XCTAssertEqual(RuleBook.shortenTarget(planned: 90, limit: 75, floor: 65), 75)
        // The floor wins when the step lies below it, but never above the planned length.
        XCTAssertEqual(RuleBook.shortenTarget(planned: 90, limit: 50, floor: 65), 65)
        // Nothing shorter left: no card.
        XCTAssertNil(RuleBook.shortenTarget(planned: 44, limit: 43, floor: 45))
        for planned in 20...200 {
            for limit in 10..<planned {
                let floor = RuleBook.percent(planned, 70)
                if let t = RuleBook.shortenTarget(planned: planned, limit: limit, floor: floor) {
                    XCTAssertLessThan(t, planned, "planned \(planned), limit \(limit)")
                }
            }
        }
    }
}
