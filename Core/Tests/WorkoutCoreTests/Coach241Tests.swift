import XCTest
@testable import WorkoutCore

final class Coach241Tests: XCTestCase {
    func testWeekLineShowsTheWeekBeforeAndAfter() throws {
        let f = Fixture.standard()
        let input = f.input(Fixture.day(1, 0))
        let ride = f.id(1, "Long ride, even pace")
        let line = try XCTUnwrap(CoachChange.card(headline: "x", moves: [.shorten(session: ride, minutes: 70)], input: input).weekLine)
        // 2.49: in the week card's own style ("6h 57m"), not bare minutes.
        func minutes(_ s: Substring) -> Int {
            s.split(separator: " ").reduce(0) { $0 + (Int($1.dropLast()) ?? 0) * ($1.hasSuffix("h") ? 60 : 1) }
        }
        XCTAssertTrue(line.hasPrefix("Week: ") && !line.contains("min"))
        let sides = line.dropFirst("Week: ".count).components(separatedBy: " \u{2192} ")
        XCTAssertEqual(sides.count, 2)
        XCTAssertEqual(minutes(Substring(sides[0])) - minutes(Substring(sides[1])), 22)
    }

    func testPastChoicesListAnsweredCardsOnly() {
        func card(_ h: String, _ s: CoachCard.State) -> CoachMessage {
            CoachMessage(role: .coach, text: "", card: CoachCard(headline: h, moves: [], rows: [], broken: nil, snapshot: [], state: s))
        }
        XCTAssertNil(CoachChange.pastChoices([card("Open", .open)]))
        let text = CoachChange.pastChoices([card("A", .applied), card("B", .cancelled), card("C", .undone), card("D", .open)]) ?? ""
        XCTAssertTrue(text.contains("\"A\": taken and kept") && text.contains("\"B\": not taken: he kept his plan") && text.contains("\"C\": taken, then undone"))
        XCTAssertFalse(text.contains("\"D\""))
        let bg = ClaudeCoach.backgroundText(CoachBackground(plan: ClaudeAskPlan(today: "2026-12-10", phase: "", days: [], zoneNames: []), done: [], mornings: []), choices: text)
        XCTAssertTrue(bg.contains("taken and kept"))
    }
}
