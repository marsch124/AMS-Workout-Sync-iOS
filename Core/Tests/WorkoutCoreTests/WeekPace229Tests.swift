import XCTest
@testable import WorkoutCore

final class WeekPace229Tests: XCTestCase {
    func testWords() {
        XCTAssertEqual(WeekPace.share(done: 11400, planned: 23400), "49 %")
        XCTAssertEqual(WeekPace.words(done: 11400, dueByToday: 13200), "30m less than planned")
        XCTAssertEqual(WeekPace.words(done: 13300, dueByToday: 13200), "on track")
        XCTAssertEqual(WeekPace.words(done: 16800, dueByToday: 13200), "1h more than planned")
        XCTAssertEqual(WeekPace.duration(4500), "1h 15m")
    }
}
