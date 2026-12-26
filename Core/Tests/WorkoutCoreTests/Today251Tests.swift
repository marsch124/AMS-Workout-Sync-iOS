import XCTest
@testable import WorkoutCore

/* 2.51: the Tomorrow line's words and the week card's Next: line from 30 minutes behind. */
final class Today251Tests: XCTestCase {
    func testTomorrowLineSaysEachSportAndItsLength() {
        XCTAssertEqual(TomorrowWords251.summary([(sport: "Strength", seconds: 1800), (sport: "Run", seconds: 2700)], restTitle: ""),
                       "Strength 30m \u{00B7} Run 45m")
        XCTAssertEqual(TomorrowWords251.summary([], restTitle: "REST DAY - full day off"), "REST DAY - full day off")
        XCTAssertEqual(TomorrowWords251.summary([(sport: "Mobility", seconds: nil)], restTitle: ""), "Mobility")
    }
}
