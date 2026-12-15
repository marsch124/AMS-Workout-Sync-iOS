import XCTest
@testable import WorkoutCore

/* 2.49.5: the illness card reads as a question its buttons answer, and the band says the next step starts by itself. */
final class Clear2495Tests: XCTestCase {
    func testIllnessCardAsksAndItsButtonsAnswer() {
        XCTAssertEqual(RuleBookWords.illProposal("Next 1 day: easy, and half the minutes"), "Make the next day easy, with half the minutes?")
        XCTAssertEqual(RuleBookWords.illProposal("Next 7 days: half the minutes, all easy"), "Cut the next 7 days to half the minutes, all easy?")
        XCTAssertEqual(RuleBookWords.illProposal(RuleBookWords.rowInstead), RuleBookWords.rowInstead)
        XCTAssertEqual(RuleBookWords.takeWord(.section5), "Make it easier")
        XCTAssertEqual(RuleBookWords.keepWord(.section5), "Train as planned")
        XCTAssertEqual(RuleBookWords.takeWord(.t1), "Make it easier")
        // 2.49.6: a card that may move a session says Change my plan; every card's other answer is Train as planned.
        XCTAssertEqual(RuleBookWords.takeWord(.away), "Change my plan")
        XCTAssertEqual(RuleBookWords.takeWord(.backToBack), "Change my plan")
        XCTAssertEqual(RuleBookWords.keepWord(.away), "Train as planned")
        // A tired-mornings choice that swaps the hard session to a later day is not "easier".
        XCTAssertEqual(RuleBookWords.takeWord(.t1, moves: [.swapWithNextEasy(session: "a", easy: "b")]), "Change my plan")
        XCTAssertEqual(RuleBookWords.takeWord(.t1, moves: [.shorten(session: "a", minutes: 30)]), "Make it easier")
        XCTAssertTrue(TodayNext.card(closesOn: "2026-12-15", today: "2026-12-15", illness: true).hasSuffix("you then train as planned."))
    }

    /* Invented, like his own: fever from 5 Dec, well since 11 Dec. Step 2 is two days; step 3 comes by itself, no tap. */
    func testNextStepStartsByItselfOnItsDay() {
        let h = RBHealthTaps(illSince: "2026-12-05", illness: .belowNeck, symptomFreeSince: "2026-12-11")
        func status(_ day: String) -> ReturnLadder.Status {
            let s = ReturnLadder.stairs(health: h, settings: RuleBookSettings(), today: day)
            return ReturnLadder.status(s, illSince: h.illSince, today: day)!
        }
        let mon = status("2026-12-14"), tue = status("2026-12-15"), wed = status("2026-12-16")
        XCTAssertEqual(mon.number, 2); XCTAssertTrue(mon.line.hasSuffix("day 1 of 2"))
        XCTAssertEqual(mon.next, "Wed 16 Dec step 3 starts by itself: Half and all easy")
        XCTAssertEqual(tue.number, 2); XCTAssertTrue(tue.line.hasSuffix("day 2 of 2"))
        XCTAssertEqual(tue.next, "Tomorrow step 3 starts by itself: Half and all easy")
        XCTAssertEqual(wed.number, 3); XCTAssertTrue(wed.line.hasSuffix("day 1 of 7"))
    }
}
