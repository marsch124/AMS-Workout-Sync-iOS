import XCTest
@testable import WorkoutCore

/* 2.43: the way back says each step in plain words, where he is, and what it means for today. */
final class WayBack243Tests: XCTestCase {
    func testPlainWordsIntroAndTodayLine() {
        // Invented: ill on 1 Nov, symptom-free since 4 Nov, today 7 Nov = step 2, the two easy days.
        let h = RBHealthTaps(illSince: "2026-11-01", illness: .belowNeck, symptomFreeSince: "2026-11-04")
        let s = ReturnLadder.stairs(health: h, settings: RuleBookSettings(), today: "2026-11-07")
        XCTAssertFalse(s.isEmpty)
        XCTAssertEqual(s.first?.words, ReturnLadder.plain(.rest))
        XCTAssertFalse(s.contains { $0.words.contains("Your guide") })
        let now = s.first { $0.state == .current }!
        XCTAssertEqual(ReturnLadder.intro(s), "After an illness you come back in \(s.count) steps, so you don't fall ill again. You are on step \(now.number) of \(s.count).")
        XCTAssertTrue(ReturnLadder.todayLine(.rest).contains("no training"))
        XCTAssertTrue(ReturnLadder.todayLine(now.step).contains("Take it"))
    }
}
