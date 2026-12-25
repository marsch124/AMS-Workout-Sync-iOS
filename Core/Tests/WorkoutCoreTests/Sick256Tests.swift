import XCTest
@testable import WorkoutCore

/*
 * 2.56: Not well asks only which days he is sick and when he is back; then the plan goes on in full.
 * Every day and value here is invented.
 */
final class Sick256Tests: XCTestCase {
    private let today = "2031-03-12"
    private func t(_ s: Double) -> Date { Date(timeIntervalSince1970: 2_000_000_000 + s) }
    private func join(_ a: [TrainingBreak], _ b: [TrainingBreak]) -> [TrainingBreak] { Breaks253.join(a, b) }

    func testSaveTodayOnly() {
        let kept = join([], Sick256.saved(first: today, last: today, in: [], today: today, now: t(0)))
        XCTAssertEqual(kept.map(\.id), ["sick|2031-03-12"])
        XCTAssertEqual(kept[0].kind, .ill)
        XCTAssertEqual(kept[0].to, today)
        XCTAssertEqual(Sick256.now(kept, today: today)?.from, today)
        XCTAssertNil(Sick256.now(kept, today: "2031-03-13"), "the day after his last sick day he is not sick")
        XCTAssertTrue(Sick256.welcomesBack(kept, said: [], today: "2031-03-13"))
        XCTAssertFalse(Sick256.welcomesBack(kept, said: [], today: "2031-03-14"), "said on one day only")
        XCTAssertEqual(Sick256.saveWords(first: today, last: today, today: today), "Save: sick today")
        XCTAssertEqual(Sick256.saveWords(first: "2031-03-10", last: "2031-03-14", today: today), "Save: sick 10\u{2013}14 Mar")
        XCTAssertTrue(Breaks253.breakDays(Breaks253.list(health: RBHealthTaps(), entered: kept, today: today), today: today).contains(today))
    }

    func testOpenEndRunsUntilHeIsBack() {
        let kept = join([], Sick256.saved(first: "2031-03-11", last: nil, in: [], today: today, now: t(0)))
        XCTAssertEqual(Sick256.saveWords(first: "2031-03-11", last: nil, today: today), "Save: sick from yesterday")
        XCTAssertEqual(Sick256.saveWords(first: today, last: nil, today: today), "Save: sick from today")
        let now = Sick256.now(kept, today: "2031-03-20")
        XCTAssertEqual(now?.from, "2031-03-11")
        XCTAssertNil(now?.to)
        XCTAssertEqual(Sick256.cardTitle(now!), "Sick since Tue 11 Mar")
        XCTAssertEqual(Sick256.cardLine(now!, today: "2031-03-13"), "Day 3. Training is paused. Nothing counts as missed.")
        // The rule book is told "sick": no suggestion to train.
        let h = Sick256.health(kept, today: today)
        XCTAssertEqual(RuleBook.ladderStep(RuleBookInput(sessions: [], weeks: [], planStart: today, today: today, health: h)).step, .rest)
        // A first day in the future is never kept; a last day before the first is the first.
        let odd = Sick256.saved(first: "2031-03-20", last: "2031-03-01", in: [], today: today, now: t(0))
        XCTAssertEqual(odd.last?.from, today)
        XCTAssertEqual(odd.last?.to, today)
        // The last day may lie ahead.
        let ahead = join([], Sick256.saved(first: today, last: "2031-03-15", in: [], today: today, now: t(0)))
        XCTAssertEqual(ahead[0].to, "2031-03-15")
        XCTAssertEqual(Sick256.cardLine(Sick256.now(ahead, today: today)!, today: today), "Day 1. Last sick day: Sat 15 Mar. Training is paused. Nothing counts as missed.")
    }

    func testIAmBackOnDayOneAndOnDayThree() {
        // Day 1: the break goes; today is a training day again.
        var kept = join([], Sick256.saved(first: today, last: nil, in: [], today: today, now: t(0)))
        kept = join(kept, Sick256.back(kept, today: today, now: t(10)))
        XCTAssertNil(Sick256.now(kept, today: today))
        XCTAssertTrue(Breaks253.list(health: RBHealthTaps(), entered: kept, today: today).isEmpty)
        XCTAssertTrue(Sick256.welcomesBack(kept, said: [Sick256.backKey(today)], today: today))
        // Saved again the same day: the removed one comes back, stamped later.
        kept = join(kept, Sick256.saved(first: today, last: nil, in: kept, today: today, now: t(5)))
        XCTAssertNotNil(Sick256.now(kept, today: today), "also with this clock behind")

        // Day 3: it ends yesterday.
        let day3 = "2031-03-14"
        kept = join(kept, Sick256.back(kept, today: day3, now: t(20)))
        XCTAssertNil(Sick256.now(kept, today: day3))
        let list = Breaks253.list(health: RBHealthTaps(), entered: kept, today: day3)
        XCTAssertEqual(list.map { $0.label(today: day3) }, ["Sick \u{00B7} 12\u{2013}13 Mar"])
        XCTAssertFalse(Breaks253.breakDays(list, today: day3).contains(day3))
        XCTAssertEqual(Sick256.health(kept, today: day3), RBHealthTaps())
    }

    func testTwoDevicesSavingTheSameDayMakeOneBreak() {
        let phone = Sick256.saved(first: today, last: nil, in: [], today: today, now: t(0))
        let pad = Sick256.saved(first: today, last: today, in: [], today: today, now: t(30))
        let a = join(phone, pad), b = join(pad, phone)
        XCTAssertEqual(a, b)
        XCTAssertEqual(a.count, 1)
        XCTAssertEqual(a[0].to, today, "the later save stands")
        // Different first days: two kept, shown and ended as ONE.
        let both = join(phone, Sick256.saved(first: "2031-03-10", last: nil, in: [], today: today, now: t(40)))
        XCTAssertEqual(Sick256.now(both, today: today)?.from, "2031-03-10")
        XCTAssertEqual(Breaks253.list(health: RBHealthTaps(), entered: both, today: today).count, 1)
        // "Change days" on that one: the others are removed, one stands.
        let changed = join(both, Sick256.saved(first: "2031-03-11", last: nil, replacing: Sick256.covering(both, today: today), in: both, today: today, now: t(50)))
        XCTAssertEqual(changed.filter { !$0.removed }.map(\.id), ["sick|2031-03-11"])
        XCTAssertNil(Sick256.now(join(changed, Sick256.back(changed, today: today, now: t(60))), today: today))
    }

    func testAnOldIllnessStillInItsRestBecomesARunningSickBreak() {
        // 2.55: "I am ill" (fever) four days ago, not yet well; the Stop sign was on too.
        let old = RBHealthTaps(stopSignSince: "2031-03-09", illSince: "2031-03-08", illness: .belowNeck)
        let took = Sick256.takeOver(old, stamp: t(-100), today: today)
        XCTAssertEqual(took.add, [TrainingBreak(id: "sick|2031-03-08", kind: .ill, from: "2031-03-08", to: nil, at: t(-100))])
        XCTAssertFalse(Sick256.hasOldTaps(took.health))
        XCTAssertTrue(Sick256.hasOldTaps(old))
        // A cold not yet gone, on top of an earlier illness: the same, from the first ill day.
        let cold = RBHealthTaps(illSince: "2031-03-10", illness: .aboveNeck, wayBackFrom: "2031-03-02", illBack: ["2031-03-11"])
        XCTAssertEqual(Sick256.takeOver(cold, stamp: t(0), today: today).add.map(\.from), ["2031-03-02"])
        // Two devices read the same taps: the same break. His own "I am back" afterwards stands over a late copy.
        var kept = join([], took.add)
        kept = join(kept, Sick256.back(kept, today: today, now: t(10)))
        kept = join(kept, Sick256.takeOver(old, stamp: t(-100), today: today).add)
        XCTAssertNil(Sick256.now(kept, today: today))
        // The file an older version wrote still reads.
        let json = #"{"illSince":"2031-03-08","illness":"belowNeck","stillNotRight":["2031-03-09"],"illBack":["2031-03-10"],"movedOn":["2031-03-11"],"wayBackFrom":"2031-03-01"}"#
        XCTAssertEqual(try JSONDecoder().decode(RBHealthTaps.self, from: Data(json.utf8)).illSince, "2031-03-08")
    }

    func testARunningWayBackSimplyEnds() {
        // 2.55: ill 20 Feb, well since 1 March, on "Three quarters" today.
        let old = RBHealthTaps(illSince: "2031-02-20", illness: .belowNeck, symptomFreeSince: "2031-03-01", stillNotRight: ["2031-03-08"])
        let before = Breaks253.list(health: old, today: today)
        let took = Sick256.takeOver(old, stamp: t(0), today: today)
        XCTAssertEqual(took.health, RBHealthTaps())
        // The break in history is the one the list showed before: old figures do not change.
        XCTAssertEqual(Breaks253.list(health: took.health, entered: took.add, today: today).map { $0.label(today: today) }, before.map { $0.label(today: today) })
        XCTAssertEqual(took.add.first?.id, "ill|2031-02-20")
        XCTAssertEqual(took.add.first?.to, "2031-03-03")
        // Nothing is lighter: he is not sick, no step, and the old sets of lighter days are taken back from today.
        XCTAssertNil(Sick256.now(took.add, today: today))
        let h = Sick256.health(took.add, today: today)
        XCTAssertEqual(RuleBook.ladderStep(RuleBookInput(sessions: [], weeks: [], planStart: today, today: today, health: h)).step, .none)
        let sick = Sick256.sickDays(took.add, today: today)
        XCTAssertEqual(Sick256.setsToTakeBack(standing: ["ill|week2|2031-02-20", "tests|2031-02-20|2031-03-30", "away|2031-02-19", "away|2031-01-02", "testsagain|x"],
                                              madeOn: ["away|2031-02-19": "2031-03-05", "away|2031-01-02": "2031-01-09"], sickDays: sick, today: today),
                       ["ill|week2|2031-02-20", "tests|2031-02-20|2031-03-30", "away|2031-02-19"])
        // Well said, but the old rest days would reach today: the break ends yesterday, the plan goes on today.
        let fresh = RBHealthTaps(illSince: "2031-03-09", illness: .belowNeck, symptomFreeSince: "2031-03-11")
        XCTAssertEqual(Sick256.takeOver(fresh, stamp: t(0), today: today).add.first?.to, "2031-03-11")
        XCTAssertTrue(Sick256.takeOver(RBHealthTaps(illSince: today, illness: .aboveNeck, symptomFreeSince: today), stamp: t(0), today: today).add.isEmpty)
    }

    func testNoWelcomeBackAndNoLighterDaysAfterASickBreak() throws {
        // Week 1 done, then nothing for 9 days; today is Wednesday of week 3 (as BackPlan253Tests' days away).
        var f = Fixture.standard()
        f.allDone(before: Fixture.day(2, 0))
        let today = Fixture.day(3, 2)
        var input = f.input(today)
        XCTAssertNotNil(BackPlan253.due(input, facts: BackFacts253()), "days away with no sick day: lighter days as before")
        // He was sick on some of those days and is back (by I am back, or by a last day he set).
        for sickBreak in [TrainingBreak(id: "sick|" + Fixture.day(2, 1), kind: .ill, from: Fixture.day(2, 1), to: Fixture.day(3, 1)),
                          TrainingBreak(id: "sick|" + Fixture.day(2, 5), kind: .ill, from: Fixture.day(2, 5), to: Fixture.day(2, 6))] {
            input.sickDays = Sick256.sickDays([sickBreak], today: today)
            input.health = Sick256.health([sickBreak], today: today)
            XCTAssertNil(BackPlan253.returned(input))
            XCTAssertNil(BackPlan253.due(input, facts: BackFacts253()))
        }
        // Fix round (5): sick only at the START of the days away (four days or more of them follow): a gap like any other.
        let early = [TrainingBreak(id: "sick|" + Fixture.day(2, 0), kind: .ill, from: Fixture.day(2, 0), to: Fixture.day(2, 1))]
        input.sickDays = Sick256.sickDays(early, today: today)
        input.health = Sick256.health(early, today: today)
        XCTAssertNotNil(BackPlan253.returned(input), "sick at the start of a long gap switched Welcome back off")
        XCTAssertNotNil(BackPlan253.due(input, facts: BackFacts253()))
        // (D) Sick days add nothing to the days away: they begin the day after the last sick day.
        let whole = try XCTUnwrap(BackPlan253.returned(done: BackPlan253.doneDays(input), today: today))
        let after = try XCTUnwrap(BackPlan253.returned(input))
        let lastSick = try XCTUnwrap(input.sickDays.max())
        XCTAssertEqual(after.gapFrom, PlanView.addDays(lastSick, 1))
        XCTAssertEqual(after.gapDays, RuleBook.daysBetween(lastSick, after.gapTo))
        XCTAssertLessThan(after.gapDays, whole.gapDays)
        XCTAssertEqual(after.lastBefore, whole.lastBefore, "the set keeps its name")
        XCTAssertTrue(BackPlan253.due(input, facts: BackFacts253())?.title.contains("after \(after.gapDays) days away") ?? false)
        XCTAssertTrue(Sick256.endsInSickDays(from: "2031-01-01", to: "2031-01-10", sickDays: ["2031-01-09"]))
        XCTAssertTrue(Sick256.endsInSickDays(from: "2031-01-01", to: "2031-01-10", sickDays: ["2031-01-07"]))
        XCTAssertFalse(Sick256.endsInSickDays(from: "2031-01-01", to: "2031-01-25", sickDays: ["2031-01-01", "2031-01-02"]))
        XCTAssertFalse(Sick256.endsInSickDays(from: "2031-01-01", to: "2031-01-10", sickDays: ["2030-12-31"]))
        // Travel in those days changes nothing.
        input.sickDays = Sick256.sickDays([TrainingBreak(kind: .travel, from: Fixture.day(2, 1), to: Fixture.day(3, 1))], today: today)
        XCTAssertNotNil(BackPlan253.due(input, facts: BackFacts253()))
        // While he is sick: nothing either.
        let running = [TrainingBreak(id: "sick|" + Fixture.day(2, 1), kind: .ill, from: Fixture.day(2, 1), to: nil)]
        input.sickDays = Sick256.sickDays(running, today: today)
        input.health = Sick256.health(running, today: today)
        XCTAssertNil(BackPlan253.due(input, facts: BackFacts253()))
        // The Coach is told he is sick, and that the plan goes on in full once he is back.
        XCTAssertTrue(CoachBreak253.lines(breaks: running, entered: running, today: today).contains(CoachBreak253.restCardRule))
        let over = [TrainingBreak(id: "sick|x", kind: .ill, from: Fixture.day(2, 1), to: Fixture.day(3, 1))]
        XCTAssertTrue(CoachBreak253.lines(breaks: over, entered: over, today: today).contains(CoachBreak253.backRule))
        XCTAssertFalse(CoachBreak253.needsDoctorLine(entered: over, today: today))
    }

    // MARK: fix round after the review

    /* (1) A sick break is never ended or shortened by the app, whatever he trained. */
    func testTheAppNeverEndsASickBreak() {
        // Trained this morning, then Save with first day yesterday and no last day: the card shows.
        var kept = join([], Sick256.saved(first: "2031-03-11", last: nil, in: [], today: today, now: t(0)))
        XCTAssertTrue(Breaks253.settled(kept, done: [today], today: today).isEmpty)
        XCTAssertEqual(Sick256.now(kept, today: today)?.from, "2031-03-11")
        // Garmin marks a session done in the middle of it: still running, three days later too.
        XCTAssertTrue(Breaks253.settled(kept, done: ["2031-03-10", today, "2031-03-13"], today: "2031-03-14").isEmpty)
        XCTAssertNil(Sick256.now(kept, today: "2031-03-14")?.to)
        // A break of his own of another kind still ends by itself, as before.
        kept = [TrainingBreak(id: "x1", kind: .travel, from: "2031-03-11", to: nil)]
        XCTAssertEqual(Breaks253.settled(kept, done: [today], today: today).first?.to, "2031-03-11")
    }

    /* (2) Taps never make a second running break over days a break already names. */
    func testNoRunningBreakFromTapsWhereABreakAlreadyStands() {
        let old = RBHealthTaps(illSince: "2031-03-08", illness: .belowNeck)
        // He was sick 7–9 March by his own entry (made on another device) and is back.
        let own = [TrainingBreak(id: "sick|2031-03-07", kind: .ill, from: "2031-03-07", to: "2031-03-09", at: t(50))]
        XCTAssertTrue(Sick256.takeOver(old, stamp: t(0), entered: own, today: today).add.isEmpty)
        XCTAssertFalse(Sick256.hasOldTaps(Sick256.takeOver(old, stamp: t(0), entered: own, today: today).health))
        // A break of the same name he removed: not made again.
        let gone = [TrainingBreak(id: "sick|2031-03-08", kind: .ill, from: "2031-03-08", to: nil, at: t(50), removed: true)]
        XCTAssertTrue(Sick256.takeOver(old, stamp: t(0), entered: gone, today: today).add.isEmpty)
        // Nothing names those days: the running break is made.
        let far = [TrainingBreak(id: "x1", kind: .travel, from: "2031-02-01", to: "2031-02-05")]
        XCTAssertEqual(Sick256.takeOver(old, stamp: t(0), entered: far, today: today).add.map(\.id), ["sick|2031-03-08"])
    }

    /* (3) "Well" tapped on an old device after the first take-over: the running break of that illness goes. */
    func testALaterWellTapClosesTheBreakTheFirstTakeOverLeftOpen() {
        let ill = RBHealthTaps(illSince: "2031-03-04", illness: .belowNeck)
        var kept = join([], Sick256.takeOver(ill, stamp: t(0), today: today).add)
        XCTAssertNotNil(Sick256.now(kept, today: today))
        let well = RBHealthTaps(illSince: "2031-03-04", illness: .belowNeck, symptomFreeSince: "2031-03-06")
        kept = join(kept, Sick256.takeOver(well, stamp: t(100), entered: kept, today: today).add)
        XCTAssertNil(Sick256.now(kept, today: today), "he said well on the old device and is still shown as sick")
        XCTAssertEqual(kept.filter { !$0.removed }.map(\.id), ["ill|2031-03-04"])
        // He changed that break himself AFTER the well tap: his hand stands.
        var own = join([], Sick256.takeOver(ill, stamp: t(0), today: today).add)
        own = join(own, Sick256.saved(first: "2031-03-04", last: nil, in: own, today: today, now: t(200)))
        own = join(own, Sick256.takeOver(well, stamp: t(100), entered: own, today: today).add)
        XCTAssertNotNil(Sick256.now(own, today: today))
    }

    /* (4) Lighter days he asked for himself are never taken back. */
    func testASetHeAskedForStands() {
        let sick: Set<String> = ["2031-03-08", "2031-03-09"]
        let made = ["away|2031-03-05": "2031-03-10"]
        XCTAssertEqual(Sick256.setsToTakeBack(standing: ["away|2031-03-05"], madeOn: made, sickDays: sick, today: today), ["away|2031-03-05"])
        XCTAssertTrue(Sick256.setsToTakeBack(standing: ["away|2031-03-05"], madeOn: made, asked: [Sick256.askedKey("away|2031-03-05")],
                                             sickDays: sick, today: today).isEmpty)
        // Days away that only BEGAN with sick days: that set stands too.
        XCTAssertTrue(Sick256.setsToTakeBack(standing: ["away|2031-02-01"], madeOn: ["away|2031-02-01": "2031-03-01"],
                                             sickDays: ["2031-02-02"], today: today).isEmpty)
        XCTAssertFalse(Sick256.takenBackWords.isEmpty)
    }

    /* (A) Old "still ill" taps that wait for iCloud read as sick at once; his own tap takes them over. */
    func testWaitingOldTapsReadAsSick() {
        let ill = RBHealthTaps(illSince: "2031-03-09", illness: .aboveNeck)
        let w = Sick256.waiting(ill, stamp: t(0), entered: [], today: today)
        XCTAssertEqual(w?.id, "sick|2031-03-09")
        XCTAssertEqual(Sick256.now([w].compactMap { $0 }, today: today)?.from, "2031-03-09")
        // Well said, or nothing tapped: nothing waits. A sick break that names the day already: nothing added.
        XCTAssertNil(Sick256.waiting(RBHealthTaps(illSince: "2031-03-09", illness: .aboveNeck, symptomFreeSince: "2031-03-11"), stamp: t(0), entered: [], today: today))
        XCTAssertNil(Sick256.waiting(RBHealthTaps(), stamp: t(0), entered: [], today: today))
        // I am back: the taps are taken over on the spot, then the break ends yesterday — nothing waits afterwards.
        let took = Sick256.takeOver(ill, stamp: t(0), entered: [], today: today)
        let kept = join(took.add, Sick256.back(took.add, today: today, now: t(5)))
        XCTAssertNil(Sick256.now(kept, today: today))
        XCTAssertNil(Sick256.waiting(took.health, stamp: t(5), entered: kept, today: today))
        XCTAssertNil(Sick256.waiting(ill, stamp: t(0), entered: kept, today: today), "a stale file brought the sickness back")
    }

    /* (B) An end a device on 2.55 made by itself on a sick break is undone; his own I am back stands. */
    func testAnEndMadeByAnOlderVersionIsUndone() {
        let mine = join([], Sick256.saved(first: "2031-03-08", last: nil, in: [], today: today, now: t(0)))
        // 2.55's rule: he trained on the 10th → ends the 9th, endedBy, auto + 1, `at` untouched.
        var old = mine[0]; old.to = "2031-03-09"; old.endedBy = "2031-03-10"; old.auto += 1
        let met = join(mine, [old])
        XCTAssertNil(Sick256.now(met, today: today), "as 2.55 wrote it")
        let mended = join(met, Sick256.unended(met))
        XCTAssertNotNil(Sick256.now(mended, today: today))
        XCTAssertNil(Sick256.now(mended, today: today)?.to, "running again")
        XCTAssertEqual(join([old], mended), mended, "wins on every device")
        XCTAssertTrue(Sick256.unended(mended).isEmpty)
        XCTAssertEqual(mended[0].endedBy, "2031-03-10", "kept, so 2.55 does not end it again")
        // His own I am back, or a last day he set: untouched.
        let back = join(mended, Sick256.back(mended, today: today, now: t(9)))
        XCTAssertNil(Sick256.now(back, today: today))
        XCTAssertTrue(Sick256.unended(back).isEmpty)
        XCTAssertTrue(Sick256.unended(Sick256.saved(first: "2031-03-08", last: "2031-03-09", in: [], today: today, now: t(0))).isEmpty)
    }

    /* (C) Only a break of kind Sick names the first ill day: Travel over it does not make him well. */
    func testTravelOverTheFirstIllDayDoesNotHideTheSickness() {
        let ill = RBHealthTaps(illSince: "2031-03-08", illness: .aboveNeck)
        let travel = [TrainingBreak(id: "trip", kind: .travel, from: "2031-03-01", to: "2031-03-11")]
        XCTAssertEqual(Sick256.takeOver(ill, stamp: t(0), entered: travel, today: today).add.map(\.id), ["sick|2031-03-08"])
        let sickAlready = [TrainingBreak(id: "own", kind: .ill, from: "2031-03-01", to: nil)]
        XCTAssertTrue(Sick256.takeOver(ill, stamp: t(0), entered: sickAlready, today: today).add.isEmpty)
    }

    /* (6) Two devices: I am back on one holds over a Change days made BEFORE it on the other; one made after it stands. */
    func testIAmBackHoldsOverAnOlderChangeOnAnotherDevice() {
        let start = join([], Sick256.saved(first: "2031-03-10", last: nil, in: [], today: today, now: t(0)))
        // B: Change days to another first day (t 10). A: I am back (t 20), not knowing of it.
        let b = join(start, Sick256.saved(first: "2031-03-11", last: nil, replacing: start, in: start, today: today, now: t(10)))
        let a = join(start, Sick256.back(start, today: today, now: t(20)))
        let mark = [Sick256.backKey(today): t(21)]
        for both in [join(a, b), join(b, a)] {
            XCTAssertNotNil(Sick256.now(both, today: today), "before the mark is read, the changed break is still open")
            let held = join(both, Sick256.heldBack(both, said: mark))
            XCTAssertNil(Sick256.now(held, today: today), "I am back did not hold")
            XCTAssertEqual(held.first { $0.id == "sick|2031-03-11" }?.to, "2031-03-11")
            XCTAssertTrue(Sick256.heldBack(held, said: mark).isEmpty, "settled once, on both devices the same")
        }
        // The other order: I am back first (t 20), then a new Save on B (t 30): he is sick again, and stays so.
        let later = join(a, Sick256.saved(first: today, last: nil, in: a, today: today, now: t(30)))
        XCTAssertTrue(Sick256.heldBack(later, said: mark).isEmpty)
        XCTAssertNotNil(Sick256.now(later, today: today))
        // A break that began on the day of the mark and is older than it: removed.
        let sameDay = [TrainingBreak(id: "sick|" + today, kind: .ill, from: today, to: nil, at: t(5))]
        XCTAssertEqual(Sick256.heldBack(sameDay, said: mark).first?.removed, true)
    }

    /* (8) A last sick day he set ahead: the days up to it are drawn as paused; nothing counted reads them. */
    func testDaysAheadUpToTheLastSickDayHeSet() {
        let kept = join([], Sick256.saved(first: today, last: "2031-03-14", in: [], today: today, now: t(0)))
        XCTAssertEqual(Sick256.daysAhead(kept, today: today), ["2031-03-13", "2031-03-14"])
        XCTAssertEqual(Sick256.sickDays(kept, today: today), [today], "counted: only up to today")
        XCTAssertTrue(Sick256.daysAhead(join([], Sick256.saved(first: today, last: nil, in: [], today: today, now: t(0))), today: today).isEmpty)
        XCTAssertTrue(Sick256.daysAhead(kept, today: "2031-03-14").isEmpty)
    }
}

/* 2.56: a session's card says its sport once; time and effort are plain facts. */
final class CardWords256Tests: XCTestCase {
    func testTheSportIsSaidOnce() {
        XCTAssertEqual(CardWords256.title("Mobility: hips and back", sport: "Mobility"), "Hips and back")
        XCTAssertEqual(CardWords256.title("MOBILITY:flow", sport: "Mobility"), "Flow")
        XCTAssertEqual(CardWords256.title("Mobility flow", sport: "Mobility"), "Mobility flow")
        XCTAssertEqual(CardWords256.title("Run: easy", sport: "Mobility"), "Run: easy")
        XCTAssertEqual(CardWords256.title("Mobility:", sport: "Mobility"), "Mobility:")
        XCTAssertEqual(CardWords256.why("Mobility \u{2014} keeps you moving.", sport: "Mobility"), "Keeps you moving.")
        XCTAssertEqual(CardWords256.why("Mobility-based work.", sport: "Mobility"), "Mobility-based work.")
        XCTAssertEqual(CardWords256.why("Why: mobility \u{2014} keeps your joints moving.", sport: "Mobility"), "Why: keeps your joints moving.")
        XCTAssertEqual(CardWords256.why("Why: easy aerobic \u{2014} builds your base.", sport: "Run"), "Why: easy aerobic \u{2014} builds your base.")
        XCTAssertEqual(CardWords256.why("Builds your base.", sport: "Run"), "Builds your base.")
        XCTAssertEqual(CardWords256.facts(seconds: 1800, intensity: "Easy"), "30m \u{00B7} Easy")
        XCTAssertEqual(CardWords256.minutes(4500), formatDuration(4500), "one card, one form: as the Mark done button says it")
        XCTAssertEqual(CardWords256.facts(day: "Mon 2 Nov", seconds: 4500, intensity: "\u{2014}"), "Mon 2 Nov \u{00B7} " + formatDuration(4500))
        XCTAssertNil(CardWords256.facts(seconds: 0, intensity: " "))
    }
}
