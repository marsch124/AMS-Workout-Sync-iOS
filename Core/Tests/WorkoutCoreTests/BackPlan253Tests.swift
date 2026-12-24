import XCTest
@testable import WorkoutCore

/* 2.53, lane "back": the way back waits for him, no test on it, the lighter days made by the app itself. Every number invented. */
final class BackPlan253Tests: XCTestCase {
    private func d(_ w: Int, _ wd: Int) -> String { Fixture.day(w, wd) }
    private func step(_ h: RBHealthTaps, _ day: String) -> RBLadder {
        var f = Fixture(); f.health = h
        return RuleBook.ladderStep(f.input(day)).step
    }

    // MARK: A5 — a step moves on only after a session on it, or his own tap

    func testAStepWaitsForASessionOrHisTap() {
        let s = RuleBookSettings()
        var h = RBHealthTaps(illSince: "2030-01-01", illness: .belowNeck, symptomFreeSince: "2030-01-10")
        let easy = RuleBook.wayBack(h, s).first { $0.step == .easyDays }!
        let length = RuleBook.daysBetween(easy.from, easy.to) + 1
        let late = PlanView.addDays(easy.to, 3)
        XCTAssertNotEqual(step(h, late), .easyDays, "by the calendar alone the step had passed")

        // Nothing done on it: it waits.
        h.done = RBDoneDays(days: [], asOf: late)
        XCTAssertEqual(step(h, late), .easyDays)
        XCTAssertEqual(RuleBook.waitingStep(h, s, today: late)?.step, .easyDays)

        // His first session on it: the step lasts its own days from there, and no longer waits.
        h.done = RBDoneDays(days: [late], asOf: late)
        XCTAssertEqual(RuleBook.wayBack(h, s).first { $0.step == .easyDays }?.to, PlanView.addDays(late, length - 1))
        XCTAssertNil(RuleBook.waitingStep(h, s, today: late))

        // His own "Move on": the next step starts that day. A second tap changes nothing.
        h.done = RBDoneDays(days: [], asOf: late)
        let moved = RuleBook.moveOn(h, today: late, settings: s)
        XCTAssertEqual(moved.movedOn, [late])
        XCTAssertEqual(step(moved, late), .week1)
        XCTAssertEqual(RuleBook.moveOn(moved, today: late, settings: s).movedOn, [late])

        // A session inside the step's own days: by the calendar, as before.
        h.done = RBDoneDays(days: [easy.from], asOf: late)
        XCTAssertEqual(RuleBook.wayBack(h, s).first { $0.step == .easyDays }?.to, easy.to)
        // The days he trained are not a tap: two sets of taps stay equal.
        var plain = h; plain.done = nil
        XCTAssertEqual(plain, h)
    }

    // MARK: A5 — no test on a way back or in the first week after it

    func testEveryTestGoesOnTheWayBackAndInTheFirstWeekAfter() throws {
        // Week 1 back falls on the test week (week 5): swim, bike and run test all go.
        var f = Fixture.standard()
        f.health = RBHealthTaps(illSince: d(3, 0), illness: .belowNeck, symptomFreeSince: d(4, 2))
        XCTAssertEqual(RuleBook.ladderStep(f.input(d(5, 0))).step, .week1)
        let set = try XCTUnwrap(BackPlan253.due(f.input(d(5, 0)), facts: BackFacts253()))
        XCTAssertEqual(set.kind, .illness)
        XCTAssertEqual(set.key, "ill|week1|" + d(3, 0))
        for title in ["TEST — threshold run", "TEST — swim time trial", "TEST — bike threshold"] {
            XCTAssertTrue(set.moves.contains(.drop(session: f.id(5, title))), title)
        }

        // "Back on your plan" falls on the test week: the tests still go (before: a 30-minute all-out run test stood there).
        var b = Fixture.standard()
        b.health = RBHealthTaps(illSince: d(1, 0), illness: .belowNeck, symptomFreeSince: d(2, 2))
        XCTAssertEqual(RuleBook.ladderStep(b.input(d(5, 0))).step, .back)
        XCTAssertEqual(RuleBook.testFree(b.health, b.settings)?.to, d(5, 6))
        let tests = try XCTUnwrap(BackPlan253.due(b.input(d(5, 0)), facts: BackFacts253()))
        XCTAssertEqual(tests.kind, .tests)
        XCTAssertEqual(Set(tests.moves.compactMap(BackPlan253.sessionOf)),
                       Set(["TEST — threshold run", "TEST — swim time trial", "TEST — bike threshold"].map { b.id(5, $0) }))
        XCTAssertTrue(tests.moves.allSatisfy { if case .drop = $0 { return true } else { return false } })
        // A set every device already knows of is not made again.
        XCTAssertNil(BackPlan253.due(b.input(d(5, 0)), facts: BackFacts253(), seen: [tests.key]))
        // The Monday-swim limit no longer stands in the way of a way back.
        XCTAssertNil(RuleBook.l9MondaySwim(LimitCase(input: b.input(d(5, 0)), trigger: .section5, moves: [], before: [], after: [])))
        // With the app making the days lighter, the two way-back cards are not offered any more.
        var input = f.input(d(5, 0)); input.backByItself = true
        XCTAssertNotEqual(RuleBook.evaluate(input).fired, .section5)
    }

    // MARK: A1b — "ill since" may be earlier; "well since" never on or before a Not well day

    func testIllSinceAndWellSince() {
        let s = RuleBookSettings()
        let h = RuleBook.fallIll(RBHealthTaps(), kind: .aboveNeck, since: "2030-01-03", today: "2030-01-06", settings: s)
        XCTAssertEqual(h.illSince, "2030-01-03")
        // Never after today, never further back than the range.
        XCTAssertEqual(RuleBook.fallIll(RBHealthTaps(), kind: .aboveNeck, since: "2030-02-01", today: "2030-01-06", settings: s).illSince, "2030-01-06")
        XCTAssertEqual(RuleBook.earliestWellDay(h, notWellDays: [], today: "2030-01-10"), "2030-01-03")
        XCTAssertEqual(RuleBook.earliestWellDay(h, notWellDays: ["2030-01-05", "2030-01-08"], today: "2030-01-10"), "2030-01-09")
        XCTAssertEqual(RuleBook.wellDay("2030-01-04", h, notWellDays: ["2030-01-08"], today: "2030-01-10"), "2030-01-09")
        XCTAssertNil(RuleBook.wellDay("2030-01-10", h, notWellDays: ["2030-01-10"], today: "2030-01-10"))
    }

    // MARK: A1 — breaks, answers and "Move on" are the same on every device

    func testBreaksAndAnswersJoinAndAnOlderAppCannotTakeThemAway() throws {
        let at = Date(timeIntervalSince1970: 1_900_000_000)
        let trip = Breaks253.entered(TrainingBreak(id: "", kind: .travel, from: "2030-02-01", to: "2030-02-09", at: at, removed: false),
                                     today: "2030-02-12", now: at)
        var mine = PauseShare(breaks: [trip], said: ["away|2030-01-31": at])
        mine.health = RBHealthTaps(illSince: "2030-03-01", illness: .aboveNeck, movedOn: ["2030-03-09"])
        mine.ill = PauseStamp(at: at, lifts: nil)
        // The other device runs 2.52: it knows the illness (same stamp) but none of the new parts.
        var old = PauseShare()
        old.health = RBHealthTaps(illSince: "2030-03-01", illness: .aboveNeck)
        old.ill = PauseStamp(at: at, lifts: nil)
        for joined in [PauseShare.join(mine, old), PauseShare.join(old, mine)] {
            XCTAssertEqual(joined.breaks.map(\.id), [trip.id])
            XCTAssertEqual(joined.said["away|2030-01-31"], at)
            XCTAssertEqual(joined.health.movedOn, ["2030-03-09"])
        }
        let back = try JSONDecoder().decode(PauseShare.self, from: try JSONEncoder().encode(mine))
        XCTAssertEqual(back.breaks, mine.breaks)
        XCTAssertEqual(back.said.keys.sorted(), mine.said.keys.sorted())
        XCTAssertEqual(back.health.movedOn, ["2030-03-09"])
        // A file written before 2.53 still reads.
        let before = try JSONDecoder().decode(PauseShare.self, from: try JSONEncoder().encode(PauseShare()))
        XCTAssertTrue(before.breaks.isEmpty && before.said.isEmpty)
    }

    // MARK: A2, A3 — Welcome back, and the words

    func testWelcomeBackCountsFromTheGap() throws {
        // Last session Wed 16 Jan, nothing for 7 days, today Thu 24 Jan.
        let away = try XCTUnwrap(BackPlan253.returned(done: ["2030-01-10", "2030-01-16"], today: "2030-01-24"))
        XCTAssertEqual(away, Return253(lastBefore: "2030-01-16", firstBack: nil, gapDays: 7, gapTo: "2030-01-23"))
        XCTAssertEqual(BackPlan253.welcome(away, today: "2030-01-24"), "Welcome back. Last session: Wed 16 Jan. Today is day 1.")
        // The first session back, that day and after.
        let back = try XCTUnwrap(BackPlan253.returned(done: ["2030-01-16", "2030-01-24"], today: "2030-01-24"))
        XCTAssertEqual(BackPlan253.welcome(back, today: "2030-01-24"), "Day 1 done. First session in 8 days.")
        let later = try XCTUnwrap(BackPlan253.returned(done: ["2030-01-16", "2030-01-24"], today: "2030-01-26"))
        XCTAssertEqual(later.day(today: "2030-01-26"), 3)
        // Three days off is not a break; a week after the first session back the card is gone; nothing ever done: nothing.
        XCTAssertNil(BackPlan253.returned(done: ["2030-01-16"], today: "2030-01-20"))
        XCTAssertNil(BackPlan253.returned(done: ["2030-01-16", "2030-01-24", "2030-01-26", "2030-01-28", "2030-01-30", "2030-01-31"], today: "2030-01-31"))
        XCTAssertNil(BackPlan253.returned(done: [], today: "2030-01-24"))
        // The week line counts forward; the quiet line owes nothing.
        XCTAssertEqual(BackPlan253.weekLine(sessions: 6, seconds: 14_580), "From today: 6 sessions \u{00B7} 4h 03m")
        XCTAssertEqual(BackPlan253.passedLine(count: 14, away: true), "14 sessions passed while you were away. Nothing to do.")
        XCTAssertNil(BackPlan253.passedLine(count: 0, away: true))
        for line in [BackPlan253.passedLine(count: 2, away: false) ?? "", BackPlan253.goneLine, BackPlan253.welcome(away, today: "2030-01-24")] {
            for word in ["behind", "missed", "owe ", "catch up", "make up for"] { XCTAssertFalse(line.lowercased().contains(word), line) }
        }
    }

    // MARK: A4 — the lighter days after days away

    func testTheLighterDaysAfterDaysAway() throws {
        // Week 1 done, then nothing for 9 days; today is Wednesday of week 3.
        var f = Fixture.standard()
        f.allDone(before: d(2, 0))
        let today = d(3, 2)
        let input = f.input(today)
        let r = try XCTUnwrap(BackPlan253.returned(input))
        XCTAssertEqual(r.gapDays, 9)
        XCTAssertEqual(BackPlan253.passed(r, input).count, 11)
        XCTAssertTrue(BackPlan253.window(away: 9) == (9, 2))
        let set = try XCTUnwrap(BackPlan253.due(input, facts: BackFacts253()))
        XCTAssertEqual(set.key, "away|" + d(1, 6))
        XCTAssertEqual(set.title, "Lighter days after 9 days away")
        XCTAssertEqual(set.to, PlanView.addDays(today, 8))
        // First half: main sessions rest, the others half and easy. One session a day at first: Thursday's strength rests.
        XCTAssertTrue(set.moves.contains(.drop(session: f.id(3, "Long run"))))
        XCTAssertTrue(set.moves.contains(.drop(session: f.id(3, "Strength B"))))
        XCTAssertTrue(set.moves.contains(.shorten(session: f.id(3, "Steady easy run"), minutes: 20)))
        // Nothing before today, nothing done, is touched.
        let named = Set(set.moves.compactMap(BackPlan253.sessionOf))
        XCTAssertTrue(named.allSatisfy { f.session($0).day >= today && f.session($0).status == .open })
        // A session he changed himself stays, and the set says so.
        var facts = BackFacts253(); facts.own = [f.id(3, "Steady easy run")]
        let careful = try XCTUnwrap(BackPlan253.due(input, facts: facts))
        XCTAssertEqual(careful.kept, [f.id(3, "Steady easy run")])
        XCTAssertFalse(careful.moves.compactMap(BackPlan253.sessionOf).contains(f.id(3, "Steady easy run")))
        // Once made, never again; and not while he rests after an illness.
        facts.applied = [set.key]
        XCTAssertNil(BackPlan253.due(input, facts: facts))
        var ill = f; ill.health = RBHealthTaps(illSince: d(2, 0), illness: .belowNeck)
        XCTAssertNil(BackPlan253.due(ill.input(today), facts: BackFacts253()))
    }

    // MARK: A5b — tests offered again, once, two weeks after the lighter days

    func testTestsAreOfferedAgainAfterTwoNormalWeeks() throws {
        // The three tests of week 5 were dropped; the lighter days ended on its Sunday.
        var f = Fixture.standard()
        f.allDone(before: d(5, 0))
        let dropped = ["TEST — threshold run", "TEST — swim time trial", "TEST — bike threshold"].map { title -> DroppedTest253 in
            let s = f.session(f.id(5, title))
            return DroppedTest253(key: s.id, title: s.title, sport: s.sport, day: s.day)
        }
        for id in dropped.map(\.key) { let i = f.index(id); f.sessions[i].dropped = true; f.sessions[i].status = .changed }
        f.allDone(before: d(8, 0))
        // Week 8 is an easy week, so the tests are offered for week 9, and asked about in the week before it.
        XCTAssertNil(BackPlan253.testsAgain(f.input(d(7, 3)), dropped: dropped, lighterUntil: d(5, 6)), "too early")
        let offer = try XCTUnwrap(BackPlan253.testsAgain(f.input(d(8, 2)), dropped: dropped, lighterUntil: d(5, 6)))
        XCTAssertEqual(offer.monday, d(9, 0))
        XCTAssertEqual(offer.question, "Your tests were dropped by the break. Do them in the week of \(CoachChange.shortDay(d(9, 0)))?")
        XCTAssertEqual(offer.places.count, 3)
        // Each test takes the place of a session of its own sport in that week: nothing is added on top.
        for p in offer.places {
            let test = f.session(p.test), instead = f.session(p.instead)
            XCTAssertEqual(test.sport, instead.sport)
            XCTAssertEqual(f.input(d(8, 2)).week(of: instead.day), 9)
        }
        XCTAssertEqual(Set(offer.places.map(\.instead)).count, 3)
        // "Not now" is remembered; and once the week has begun the question is gone.
        XCTAssertNil(BackPlan253.testsAgain(f.input(d(8, 2)), dropped: dropped, lighterUntil: d(5, 6), seen: [offer.key]))
        XCTAssertNil(BackPlan253.testsAgain(f.input(d(9, 0)), dropped: dropped, lighterUntil: d(5, 6)))
    }

    // MARK: A4 — into the real plan: once, the same on two devices, one Undo

    private func book() throws -> PlanBook {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/plan", withExtension: "xlsx"))
        return try PlanImport.read(try Data(contentsOf: url), fileName: "plan.xlsx", today: "2026-09-16").book
    }

    func testTheSetIsWrittenOnceAndOneUndoTakesItBack() throws {
        var book = try book()
        // The small plan of the fixture: its first session done, then nothing for five days.
        let first = try XCTUnwrap(RuleBook.input(book: book, today: "2026-09-16").sessions.filter { $0.counts }.min { $0.day < $1.day })
        var e = LogEntry(); e.actualDuration = "40"
        try book.apply(QueuedEntry(workout: try XCTUnwrap(book.session(first.id)), entry: e, now: Date(timeIntervalSince1970: 1_800_000_000)),
                       now: Date(timeIntervalSince1970: 1_800_000_000))
        let today = PlanView.addDays(first.day, 6)
        XCTAssertEqual(BackPlan253.doneDays(RuleBook.input(book: book, today: today)), [first.day])
        let input = RuleBook.input(book: book, today: today)
        let set = try XCTUnwrap(BackPlan253.due(input, facts: BackPlan253.facts(book)))
        XCTAssertFalse(set.moves.isEmpty)
        let before = book

        // Two devices make the same set the same morning: the same lines, and the merge joins them into one.
        var phone = book, mac = book
        let ids = try BackPlan253.apply(set, input: input, to: &phone, now: Date(timeIntervalSince1970: 1_800_900_000))
        let macIDs = try BackPlan253.apply(set, input: input, to: &mac, now: Date(timeIntervalSince1970: 1_800_900_060))
        XCTAssertEqual(ids, macIDs)
        XCTAssertTrue(ids.allSatisfy { BackPlan253.setKey(of: $0) == set.key })
        let joined = try BookMerge.merged(phone, mac)
        XCTAssertEqual(joined.changes.filter { BackPlan253.setKey(of: $0.id) == set.key }.count, ids.count)

        // Never twice: the plan itself says the set was made.
        XCTAssertNil(BackPlan253.due(RuleBook.input(book: phone, today: today), facts: BackPlan253.facts(phone)))
        XCTAssertEqual(try BackPlan253.apply(set, input: input, to: &phone), [])
        // The page lists every line; a session turned to rest is the app's rest, never "your choice".
        XCTAssertEqual(BackPlan253.rows(phone, from: today).count, ids.count)
        XCTAssertEqual(BackPlan253.standing(phone, today: today), [set.key])
        XCTAssertFalse(phone.sessions.contains { $0.dayKey >= today && $0.title == SuggestionApply.restTitle })

        // ONE Undo: every session reads as before.
        let result = BackPlan253.undo([set.key], in: &phone)
        XCTAssertEqual(result.undone, ids.count)
        XCTAssertEqual(result.kept, 0)
        for s in before.sessions { XCTAssertEqual(phone.draft(of: s.key), before.draft(of: s.key), s.key) }
        // Taken back is still "made": it is never made by itself again. Fix round 2: for the same return it is only
        // OFFERED, under a name of its own, for his tap on "Make the days lighter now" (FixE253Tests).
        let again = BackPlan253.due(RuleBook.input(book: phone, today: today), facts: BackPlan253.facts(phone))
        XCTAssertEqual(again?.offered, true)
        XCTAssertNotEqual(again?.key, set.key)

        // A session he changed after the set keeps his change when the rest goes back.
        var edited = mac
        let key = try XCTUnwrap(edited.changes.first { BackPlan253.setKey(of: $0.id) == set.key }?.key)
        var draft = try XCTUnwrap(edited.draft(of: key)); draft.title = "My own session"; draft.sport = "run"; draft.minutes = 25
        try edited.change(key, to: draft, why: "", now: Date(timeIntervalSince1970: 1_800_950_000))
        let partly = BackPlan253.undo([set.key], in: &edited)
        XCTAssertEqual(partly.kept, 1)
        XCTAssertEqual(edited.session(key)?.title, "My own session")
        XCTAssertTrue(BackPlan253.facts(edited).own.contains(key))
    }
}
