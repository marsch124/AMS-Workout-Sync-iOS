import XCTest
@testable import WorkoutCore

/* 2.50 (T10): one name for the door, "Not well"; only words change, never what is stored. Invented words only. */
final class NotWell250Tests: XCTestCase {
    func testEveryDoorSaysNotWellAndStopSignComesFirst() {
        XCTAssertEqual(NotWellWords.door, "Not well")
        XCTAssertEqual(Feel.unwell.word, "Not well")
        XCTAssertEqual(ReturnLadder.notWellButton, "Not well")
        XCTAssertEqual(NotWellWords.pageTitle, "Not well")
        XCTAssertEqual(NotWellWords.stopSignChoice, "Stop sign")
        XCTAssertEqual(NotWellWords.illnessChoice, "Illness")
        // Stored as before: the face is still 0, read back as the same answer.
        XCTAssertEqual(Feel.unwell.rawValue, 0)
        XCTAssertEqual(FeelLog(days: ["2026-03-04": 0]).answer(on: "2026-03-04"), .unwell)
    }

    func testClaudeIsToldNotWell() {
        XCTAssertTrue(ClaudeAsk.doctorLine.contains("under Not well"))
        XCTAssertTrue(ClaudeAsk.system.contains("under Not well"))
        XCTAssertTrue(ClaudeCoach.system.contains("under Not well"))
        for text in [ClaudeAsk.doctorLine, ClaudeAsk.system, ClaudeCoach.system, EasyMeans.stopLine] {
            XCTAssertFalse(text.contains("Unwell"), text)
        }
    }

    func testTheIllnessGateReadsTheOldAndTheNewWord() {
        XCTAssertTrue(ClaudeAsk.isAboutIllness("Felt unwell after the swim"))
        XCTAssertTrue(ClaudeAsk.isAboutIllness("Not well today, can I still ride?"))
        XCTAssertTrue(ClaudeAsk.isAboutIllness("I\u{2019}m ill"))
        XCTAssertFalse(ClaudeAsk.isAboutIllness("Went well, legs fresh"))
        XCTAssertTrue(CoachCheckin.lighterOnly(unwellToday: false, recentNotes: ["not well since Tuesday"]))
        XCTAssertFalse(CoachCheckin.lighterOnly(unwellToday: false, recentNotes: ["swim went well"]))
    }
}
