import XCTest
@testable import WorkoutCore

final class Coach241Tests: XCTestCase {
    func testWeekLineShowsTheWeekBeforeAndAfter() throws {
        let f = Fixture.standard()
        let input = f.input(Fixture.day(1, 0))
        let ride = f.id(1, "Long ride, even pace")
        let line = try XCTUnwrap(CoachChange.card(headline: "x", moves: [.shorten(session: ride, minutes: 70)], input: input).weekLine)
        let nums = line.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        XCTAssertTrue(line.hasPrefix("Week: ") && line.hasSuffix(" min"))
        XCTAssertEqual(nums[0] - nums[1], 22)
    }

    func testPastChoicesListAnsweredCardsOnly() {
        func card(_ h: String, _ s: CoachCard.State) -> CoachMessage {
            CoachMessage(role: .coach, text: "", card: CoachCard(headline: h, moves: [], rows: [], broken: nil, snapshot: [], state: s))
        }
        XCTAssertNil(CoachChange.pastChoices([card("Open", .open)]))
        let text = CoachChange.pastChoices([card("A", .applied), card("B", .cancelled), card("C", .undone), card("D", .open)]) ?? ""
        XCTAssertTrue(text.contains("\"A\": applied and kept") && text.contains("\"B\": cancelled") && text.contains("\"C\": applied, then undone"))
        XCTAssertFalse(text.contains("\"D\""))
        let bg = ClaudeCoach.backgroundText(CoachBackground(plan: ClaudeAskPlan(today: "2026-12-10", phase: "", days: [], zoneNames: []), done: [], mornings: []), choices: text)
        XCTAssertTrue(bg.contains("applied and kept"))
    }
}
