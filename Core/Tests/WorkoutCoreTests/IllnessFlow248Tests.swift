import XCTest
@testable import WorkoutCore

/* 2.48 audit fixes in the illness flow. */
final class IllnessFlow248Tests: XCTestCase {
    let set = RuleBookSettings()

    func testIllForWeeksAndNotYetWellKeepsTheRestCard() {
        // Ill since 1 Nov with fever, never said "I feel well again"; today is day 30.
        let h = RBHealthTaps(illSince: "2026-11-01", illness: .belowNeck)
        let stairs = ReturnLadder.stairs(health: h, settings: set, today: "2026-11-30")
        XCTAssertFalse(stairs.isEmpty, "the rest card must not vanish")
        XCTAssertEqual(ReturnLadder.status(stairs, illSince: h.illSince, today: "2026-11-30")?.resting, true)
    }

    func testRestDaysAreTheRestStepOnly() {
        let h = RBHealthTaps(illSince: "2026-11-01", illness: .belowNeck, symptomFreeSince: "2026-11-04")
        let rest = ReturnLadder.restDays(health: h, settings: set, today: "2026-11-20")
        XCTAssertTrue(rest.contains("2026-11-01") && rest.contains("2026-11-04"))
        let firstEasy = (0..<20).map { PlanView.addDays("2026-11-01", $0) }.first { ReturnLadder.ladder(h, set, $0) == .easyDays }!
        XCTAssertFalse(rest.contains(firstEasy))
        XCTAssertEqual(rest.max(), PlanView.addDays(firstEasy, -1))
        XCTAssertTrue(ReturnLadder.restDays(health: RBHealthTaps(), settings: set, today: "2026-11-20").isEmpty)
    }

    func testColdSaysHeHasACold() {
        let h = RBHealthTaps(illSince: "2026-11-01", illness: .aboveNeck)
        let stairs = ReturnLadder.stairs(health: h, settings: set, today: "2026-11-03")
        let s = ReturnLadder.status(stairs, illSince: h.illSince, today: "2026-11-03")
        XCTAssertEqual(s?.title.hasPrefix("You have a cold"), true, s?.title ?? "nil")
    }

    func testDaysAwayIgnoresASessionOnTheIllDay() {
        let h = RBHealthTaps(illSince: "2026-11-01", illness: .belowNeck, symptomFreeSince: "2026-11-04")
        var back = "2026-11-05"
        while ReturnLadder.ladder(h, set, back) != .none { back = PlanView.addDays(back, 1) }
        func s(_ d: String) -> RBSession {
            RBSession(id: d, day: d, sport: .run, title: "Run", plannedMin: 30, intensity: "easy", originalWeek: 1, status: .done)
        }
        let r = ReturnLadder.summary(health: h, settings: set, sessions: [s("2026-11-01"), s("2026-11-09")], today: back)!
        XCTAssertEqual(r.daysAway, 8)
    }

    func testCardWordsNeverClaimLighterOfAnUnchangedPlan() {
        let none = ReturnLadder.cardWords(step: .week1, illSince: "2026-11-01", entries: [], cardsHere: true)
        XCTAssertEqual(none?.hasPrefix("Your plan is not changed yet."), true)
        XCTAssertEqual(ReturnLadder.cardWords(step: .week1, illSince: "2026-11-01", entries: [], cardsHere: false)?.contains("on your iPhone"), true)
        XCTAssertNil(ReturnLadder.cardWords(step: .back, illSince: "2026-11-01", entries: [], cardsHere: true))
    }

    func testWeekOneCardEndsWithWeekOne() {
        // Ten days off, then back: on day 5 of week 1 the card reaches to the end of week 1 only (3 days), not 7.
        var f = Fixture.standard()
        f.health = RBHealthTaps(illSince: Fixture.day(2, 0), illness: .belowNeck, symptomFreeSince: Fixture.day(3, 0))
        let today = (0..<40).map { PlanView.addDays(Fixture.day(2, 0), $0) }
            .first { ReturnLadder.ladder(f.health, f.settings, $0) == .week1 && ReturnLadder.ladder(f.health, f.settings, PlanView.addDays($0, 3)) == .week2 }!
        let card = f.suggest(today)
        XCTAssertEqual(card?.trigger, .section5)
        XCTAssertEqual(card?.headline, "Next 3 days: half the minutes, all easy")
    }

    func testCoachNeverMakesItHarderOnTheWayBack() {
        var f = Fixture.standard()
        let today = Fixture.day(1, 0)
        let ride = f.id(1, "Long ride, even pace")
        XCTAssertNil(CoachChange.problem([.shorten(session: ride, minutes: 70)], input: f.input(today)))
        f.health = RBHealthTaps(illSince: PlanView.addDays(today, -1), illness: .aboveNeck)   // a cold
        let p = CoachChange.problem([.lengthen(session: ride, minutes: 150)], input: f.input(today))
        XCTAssertEqual(p, "nothing gets longer, harder or added while you are ill, paused or on the way back.")
        // The stop sign counts too.
        f.health = RBHealthTaps(stopSignSince: today)
        XCTAssertNotNil(CoachChange.problem([.lengthen(session: ride, minutes: 150)], input: f.input(today)))
    }

    func testAMistakenTapTakenBackOnAnotherDeviceLeavesTheListRight() {
        var keep = SuggestionKeep()
        let first = RBHealthTaps(illSince: "2026-11-01", illness: .belowNeck, symptomFreeSince: "2026-11-04")
        let mistake = RBHealthTaps(illSince: "2026-11-10", illness: .aboveNeck)
        keep.health = first
        XCTAssertTrue(keep.rememberIllness(first, replacedBy: mistake)); keep.health = mistake
        // The other device took the tap back: the first illness is in `health` again, and not also in the past.
        XCTAssertFalse(keep.rememberIllness(mistake, replacedBy: first)); keep.health = first
        XCTAssertEqual(keep.pastIllness, [])
    }

    func testAColdCardSpeaksForItsOwnWeekOnly() {
        // Week 1's card of the cold was taken; in week 2 (day 8) no card exists yet.
        let rec = SuggestionRecord(day: "2026-11-02", trigger: .section5, step: 0, key: "cold|2026-11-01|0", headline: "", why: "", choices: [[]], tried: [], sessions: [], closesOn: "2026-11-03", answer: .took(0))
        let e = [SuggestionEntry(record: rec)]
        XCTAssertEqual(ReturnLadder.cardWords(step: .cold, illSince: "2026-11-01", entries: e, cardsHere: true, today: "2026-11-03"),
                       "Your plan is made lighter for these days.")
        XCTAssertEqual(ReturnLadder.cardWords(step: .cold, illSince: "2026-11-01", entries: e, cardsHere: true, today: "2026-11-09")?
                        .hasPrefix("Your plan is not changed yet."), true)
    }
}
