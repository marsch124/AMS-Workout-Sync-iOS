import XCTest
@testable import WorkoutCore

/* 2.50 (T10): one name for the door, "Not well"; only words change, never what is stored. Invented words only. */
final class NotWell250Tests: XCTestCase {
    func testTheIllnessGateReadsTheOldAndTheNewWord() {
        XCTAssertTrue(ClaudeAsk.isAboutIllness("Felt unwell after the swim"))
        XCTAssertTrue(ClaudeAsk.isAboutIllness("Not well today, can I still ride?"))
        XCTAssertTrue(ClaudeAsk.isAboutIllness("I\u{2019}m ill"))
        XCTAssertFalse(ClaudeAsk.isAboutIllness("Went well, legs fresh"))
        XCTAssertTrue(CoachCheckin.lighterOnly(unwellToday: false, recentNotes: ["not well since Tuesday"]))
        XCTAssertFalse(CoachCheckin.lighterOnly(unwellToday: false, recentNotes: ["swim went well"]))
    }
}
