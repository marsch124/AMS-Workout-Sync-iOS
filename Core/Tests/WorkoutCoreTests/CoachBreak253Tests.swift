import XCTest
@testable import WorkoutCore

/* 2.53 (A7): what the Coach is told about illness, rest and breaks; and which cards pass while he rests. Invented dates. */
final class CoachBreak253Tests: XCTestCase {

    func testNothingIsToldWithoutABreak() {
        XCTAssertEqual(CoachBreak253.lines(health: RBHealthTaps(), today: "2030-02-08"), [])
        // A break that ended more than 30 days ago is no longer told.
        let old = TrainingBreak(id: "t1", kind: .travel, from: "2029-12-20", to: "2029-12-28")
        XCTAssertEqual(CoachBreak253.lines(health: RBHealthTaps(), entered: [old], today: "2030-02-08"), [])
    }

    func testRestingIsToldWithTheOnlyCardThatPasses() {
        let ill = RBHealthTaps(illSince: "2030-01-08", illness: .belowNeck)
        let lines = CoachBreak253.lines(health: ill, today: "2030-01-12")
        let text = lines.joined(separator: "\n")
        XCTAssertTrue(lines[0].hasPrefix("Resting after illness since Tue 8 Jan (step 1 of "), lines[0])
        XCTAssertTrue(lines[0].contains("no training until he has felt completely well for 2 full days"))
        XCTAssertTrue(lines[0].hasSuffix("He has not yet said that he feels well."))
        XCTAssertTrue(text.contains("Ill \u{00B7} since 8 Jan (still running, 5 days so far)"), text)
        XCTAssertTrue(lines.contains(CoachBreak253.goneRule))
        XCTAssertTrue(lines.contains(CoachBreak253.restCardRule))
        XCTAssertFalse(lines.contains(CoachBreak253.lighterCardRule))
        // Once he said he feels well: since when, and the day easy training starts again.
        var well = ill; well.symptomFreeSince = "2030-01-12"
        let after = CoachBreak253.lines(health: well, today: "2030-01-13")
        XCTAssertTrue(after[0].hasSuffix("He feels well since Sat 12 Jan; easy training starts again Tue 15 Jan."), after[0])
    }

    func testTheStepOnTheWayBackInTheAppsOwnWords() {
        // Ill 2 Jan, well 20 Jan: rest to 22 Jan, two easy days, then 12 days half, 12 days three quarters, 7 days back.
        let h = RBHealthTaps(illSince: "2030-01-02", illness: .belowNeck, symptomFreeSince: "2030-01-20")
        let lines = CoachBreak253.lines(health: h, today: "2030-02-08")
        XCTAssertTrue(lines[0].hasPrefix("On the way back after illness: step 4 of 5, Three quarters, until Sun 17 Feb."), lines[0])
        XCTAssertTrue(lines[0].contains(ReturnLadder.plain(.week2)))
        XCTAssertTrue(lines[0].hasSuffix("Then step 5: Back on your plan."))
        XCTAssertEqual(lines[1], "His illness breaks of the last 30 days: Ill \u{00B7} 2\u{2013}22 Jan (21 days).")
        XCTAssertEqual(Array(lines.suffix(3)), [CoachBreak253.goneRule, CoachBreak253.lighterCardRule, CoachBreak253.noTestRule])
        // On "Back on your plan" the app lets a card do more again; tests stay out.
        let back = CoachBreak253.lines(health: h, today: "2030-02-19")
        XCTAssertTrue(back[0].contains("step 5 of 5, Back on your plan"), back[0])
        XCTAssertFalse(back.contains(CoachBreak253.lighterCardRule))
        XCTAssertTrue(back.contains(CoachBreak253.noTestRule))
    }

    func testABreakHeEnteredAndTheStopSign() {
        let trip = TrainingBreak(id: "t2", kind: .travel, from: "2030-01-28", to: "2030-02-03")
        // Travel and Other are never sent, well or ill.
        XCTAssertEqual(CoachBreak253.lines(health: RBHealthTaps(), entered: [trip], today: "2030-02-08"), [])
        let cold = CoachBreak253.lines(health: RBHealthTaps(illSince: "2030-02-07", illness: .aboveNeck), entered: [trip], today: "2030-02-08")
        XCTAssertTrue(cold[0].hasPrefix("He has a cold since Thu 7 Feb"), cold[0])
        XCTAssertFalse(cold.joined().contains("Travel"))
        let flu = TrainingBreak(id: "t3", kind: .ill, from: "2030-01-28", to: "2030-02-03")
        // Fix round 2: for 7 days after its last day he is "coming back" (FixE253Tests); from the 8th day it is only listed.
        XCTAssertEqual(CoachBreak253.lines(health: RBHealthTaps(), entered: [flu], today: "2030-02-11"),
                       ["His illness breaks of the last 30 days: Ill \u{00B7} 28 Jan\u{2013}3 Feb (7 days).", CoachBreak253.goneRule])
        let lines = CoachBreak253.lines(health: RBHealthTaps(), entered: [flu], today: "2030-02-08")
        XCTAssertEqual(lines, ["He was ill until Sun 3 Feb (he entered it himself) and is coming back: treat the days until Sun 10 Feb as the first week back, easy and no longer than planned.",
                               "His illness breaks of the last 30 days: Ill \u{00B7} 28 Jan\u{2013}3 Feb (7 days).",
                               CoachBreak253.goneRule, CoachBreak253.lighterCardRule, CoachBreak253.noTestRule])
        let stop = CoachBreak253.lines(health: RBHealthTaps(stopSignSince: "2030-02-06"), today: "2030-02-08")
        XCTAssertTrue(stop[0].hasPrefix("The Stop sign is on since Wed 6 Feb"), stop[0])
        XCTAssertTrue(stop.contains(CoachBreak253.restCardRule))
        // The lines reach Claude under their own heading; without any, the heading is not there.
        let plan = ClaudeAskPlan(today: "2030-02-08", phase: "", days: [], zoneNames: [])
        let told = ClaudeCoach.backgroundText(CoachBackground(plan: plan, done: [], mornings: []), health: lines)
        XCTAssertTrue(told.contains(CoachBreak253.heading + "\n" + lines[0]))
        XCTAssertFalse(ClaudeCoach.backgroundText(CoachBackground(plan: plan, done: [], mornings: [])).contains(CoachBreak253.heading))
    }

    // MARK: cards while he rests

    func testWhileRestingOnlyACardIntoRestPasses() {
        var f = Fixture.standard()
        let today = Fixture.day(1, 1)
        let run = f.id(1, "Steady easy run with pickups"), ride = f.id(1, "Long ride, even pace")
        f.health = RBHealthTaps(illSince: Fixture.day(1, 0), illness: .belowNeck)
        let input = f.input(today)
        XCTAssertEqual(RuleBook.ladderStep(input).step, .rest)
        // The limit itself still stands for every other card …
        XCTAssertTrue(RuleBook.limitFailures([.drop(session: run)], trigger: .t1, input: input).contains { $0.limit == .l10 })
        // … but rest instead, and a rest day, pass.
        XCTAssertNil(CoachChange.problem([.drop(session: run)], input: input))
        XCTAssertNil(CoachChange.problem([.extraRestDay(day: Fixture.day(1, 2))], input: input))
        XCTAssertNil(CoachChange.problem([.drop(session: run), .drop(session: ride)], input: input))
        let card = CoachChange.card(headline: "Rest instead of Thursday's run", moves: [.drop(session: run)], input: input)
        XCTAssertTrue(card.canApply)
        XCTAssertTrue(CoachChange.stillFits(card, input: input))
        // Anything else stays refused, with a reason that says what is allowed.
        XCTAssertEqual(CoachChange.problem([.shorten(session: run, minutes: 20)], input: input), CoachChange.restingWords)
        XCTAssertEqual(CoachChange.problem([.drop(session: run), .makeEasier(session: ride, instead: nil)], input: input), CoachChange.restingWords)
        XCTAssertEqual(CoachChange.card(headline: "x", moves: [.shorten(session: run, minutes: 20)], input: input).broken,
                       "Not allowed: while you rest, a card can only turn sessions into rest.")
        // The Stop sign: the same, in its own words.
        f.health = RBHealthTaps(stopSignSince: Fixture.day(1, 0))
        let paused = f.input(today)
        XCTAssertNil(CoachChange.problem([.drop(session: run)], input: paused))
        XCTAssertEqual(CoachChange.problem([.shorten(session: run, minutes: 20)], input: paused), CoachChange.pausedWords)
        // Not resting: nothing changed — a past session still cannot be touched, and the same drop passes as before.
        f.health = RBHealthTaps()
        XCTAssertNil(CoachChange.problem([.drop(session: run)], input: f.input(today)))
        XCTAssertNotNil(CoachChange.problem([.drop(session: f.id(1, "Drill swim with pull sets"))], input: f.input(today)))
    }

    func testAnEnteredIllnessStillRunningCountsAsResting() {
        let f = Fixture.standard()
        let today = Fixture.day(1, 1)
        let run = f.id(1, "Steady easy run with pickups")
        let own = TrainingBreak(id: "own", kind: .ill, from: Fixture.day(1, 0), to: nil)
        let trip = TrainingBreak(id: "trip", kind: .travel, from: Fixture.day(1, 0), to: nil)
        let lines = CoachBreak253.lines(health: RBHealthTaps(), entered: [own], today: today)
        XCTAssertTrue(lines[0].contains("still running") && lines[0].hasSuffix("Propose no training."), lines[0])
        XCTAssertTrue(lines.contains(CoachBreak253.restCardRule))

        let found = CoachBreak253.enteredIll(entered: [own, trip], breaks: [own, trip], today: today)
        XCTAssertEqual(found, own)
        let input = CoachBreak253.judged(f.input(today), illBreak: found)
        XCTAssertNil(CoachChange.problem([.drop(session: run)], input: input))
        XCTAssertEqual(CoachChange.problem([.shorten(session: run, minutes: 20)], input: input), CoachChange.restingWords)
        for m in [Move.lengthen(session: run, minutes: 300), .setIntensity(session: run, intensity: "Z4"),
                  .addSession(sport: .run, day: Fixture.day(1, 2), minutes: 30, intensity: "Z2")] {
            XCTAssertEqual(CoachChange.problem([m], input: input), "nothing gets longer, harder or added while you are ill, paused or on the way back.")
        }
        // Travel, an illness that ended, and one the app's list no longer holds as running: no rest step.
        var ended = own; ended.to = Fixture.day(1, 0)
        XCTAssertNil(CoachBreak253.enteredIll(entered: [trip], breaks: [trip], today: today))
        XCTAssertNil(CoachBreak253.enteredIll(entered: [ended], breaks: [ended], today: today))
        XCTAssertNil(CoachBreak253.enteredIll(entered: [own], breaks: [ended], today: today))
    }

    func testTheDoctorLineFollowsTheAppsStateNotHisSentence() {
        let today = "2030-02-08"
        XCTAssertFalse(CoachBreak253.needsDoctorLine(health: RBHealthTaps(), today: today))
        XCTAssertTrue(CoachBreak253.needsDoctorLine(health: RBHealthTaps(stopSignSince: "2030-02-06"), today: today))
        XCTAssertTrue(CoachBreak253.needsDoctorLine(health: RBHealthTaps(illSince: "2030-02-06", illness: .belowNeck), today: today))
        XCTAssertTrue(CoachBreak253.needsDoctorLine(health: RBHealthTaps(illSince: "2030-01-02", illness: .belowNeck, symptomFreeSince: "2030-01-20"), today: today))
        let own = TrainingBreak(id: "own", kind: .ill, from: "2030-02-06", to: nil)
        XCTAssertTrue(CoachBreak253.needsDoctorLine(health: RBHealthTaps(), breaks: [own], entered: [own], today: today))
        let trip = TrainingBreak(id: "trip", kind: .travel, from: "2030-02-06", to: nil)
        XCTAssertFalse(CoachBreak253.needsDoctorLine(health: RBHealthTaps(), breaks: [trip], entered: [trip], today: today))
    }

    func testClaudeIsToldTheButtonsAndNeverToSendHimToOne() {
        let words = CoachChange.instructions
        XCTAssertTrue(words.contains("with the buttons \(RuleBookWords.keepMyPlan) and \(RuleBookWords.takeIt)"))
        XCTAssertTrue(words.contains("if the app refuses a card it shows the reason"))
        XCTAssertTrue(words.contains("never tell him to tap a button"))
        XCTAssertTrue(words.contains("the only card the app accepts turns sessions into rest"))
        // A card the app refused is told to the Coach as refused, not as "he kept his plan".
        var refused = CoachCard(headline: "Shorter Thursday", moves: [], rows: [], broken: "Not allowed: " + CoachChange.restingWords, snapshot: [])
        let open = CoachChange.pastChoices([CoachMessage(role: .coach, text: "", card: refused)]) ?? ""
        XCTAssertTrue(open.contains("\"Shorter Thursday\": refused by the app (while you rest, a card can only turn sessions into rest)"), open)
        refused.state = .cancelled
        let closed = CoachChange.pastChoices([CoachMessage(role: .coach, text: "", card: refused)]) ?? ""
        XCTAssertTrue(closed.contains("refused by the app") && !closed.contains("he kept his plan\n"))
    }
}
