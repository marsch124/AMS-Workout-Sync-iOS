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

}
