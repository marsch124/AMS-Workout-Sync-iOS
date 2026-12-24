import XCTest
@testable import WorkoutCore

/* 2.53, fix round A after the second reviewer (findings 3, 4, 5, 8, 10, 12, e). Every date, name and number is invented. */
final class FixA253Tests: XCTestCase {
    private func d(_ w: Int, _ wd: Int) -> String { Fixture.day(w, wd) }

    // MARK: 3 — days away inside a way back: the days-away set comes first, never less careful than the step

    /*
     * Ill from day 1 (a Tuesday), "well" named as day 7 although he answered Not well that morning, a short
     * session on day 10 and one on day 12, then 8 days with nothing, back on day 21.
     */
    private func away(wellDay: String) -> (f: Fixture, today: String) {
        var f = Fixture.standard()
        let ill = d(2, 1)
        f.allDone(before: ill)
        f.health = RBHealthTaps(illSince: ill, illness: .belowNeck, symptomFreeSince: wellDay)
        f.done(f.id(3, "Steady easy run"))                // day 10
        f.done(f.id(3, "Long run"))                       // day 12
        let today = PlanView.addDays(ill, 20)             // day 21
        f.health.done = RBDoneDays(days: BackPlan253.doneDays(f.input(today)), asOf: today)
        return (f, today)
    }

    func testTheWellDayIsReadAgainByTheRuleForNewTaps() {
        let ill = d(2, 1), named = PlanView.addDays(ill, 6), tapped = PlanView.addDays(ill, 8), today = PlanView.addDays(ill, 20)
        let h = RBHealthTaps(illSince: ill, illness: .belowNeck, symptomFreeSince: named)
        // He answered Not well on the very day he later named: the day after is kept instead.
        XCTAssertEqual(RuleBook.repairedWellDay(h, notWellDays: [named], saidBy: tapped, today: today), PlanView.addDays(named, 1))
        // A Not well before the illness, or before the named day, changes nothing.
        XCTAssertNil(RuleBook.repairedWellDay(h, notWellDays: [PlanView.addDays(ill, -2), PlanView.addDays(named, -1)], saidBy: tapped, today: today))
        // A Not well answered AFTER he said he was well only records: it never moves the day, never sends him back to rest.
        XCTAssertNil(RuleBook.repairedWellDay(h, notWellDays: [PlanView.addDays(tapped, 5)], saidBy: tapped, today: today))
        // A later "Just not right yet" was tapped after the well day was said: mornings after it do not count either.
        var later = h; later.stillNotRight = [PlanView.addDays(named, 3)]
        XCTAssertNil(RuleBook.repairedWellDay(later, notWellDays: [PlanView.addDays(named, 4)], saidBy: today, today: today))
        // Not ill, or not well yet: nothing to read again.
        XCTAssertNil(RuleBook.repairedWellDay(RBHealthTaps(), notWellDays: [named], saidBy: tapped, today: today))
        // The steps then start a day later (here: the two rest days end a day later).
        var fixed = h; fixed.symptomFreeSince = PlanView.addDays(named, 1)
        let s = RuleBookSettings()
        XCTAssertEqual(RuleBook.wayBack(fixed, s).first?.to, PlanView.addDays(RuleBook.wayBack(h, s).first?.to ?? "", 1))
    }

    func testDaysAwayComeFirstOnAStepOfTheWayBack() throws {
        // With the well day put right (day 8): "Half and all easy" has waited since day 13 — nothing was done on it.
        let (f, today) = away(wellDay: PlanView.addDays(d(2, 1), 7))
        let input = f.input(today)
        XCTAssertEqual(RuleBook.ladderStep(input).step, .week1)
        XCTAssertEqual(BackPlan253.returned(input)?.gapDays, 8)
        let set = try XCTUnwrap(BackPlan253.due(input, facts: BackFacts253()))
        XCTAssertEqual(set.kind, .away)
        XCTAssertEqual(set.key, "away|" + f.session(f.id(3, "Long run")).day)
        XCTAssertEqual(set.title, "Lighter days after 8 days away")
        XCTAssertEqual(set.to, PlanView.addDays(today, 7))
        // Every day that lies on "Half and all easy" is at half length — also days 5 to 7 of the eight, which the
        // days-away rule alone would put at three quarters with a hard session.
        let step = try XCTUnwrap(RuleBook.wayBack(f.health, f.settings).first { $0.step == .week1 })
        XCTAssertEqual(step.to, PlanView.addDays(today, 6))
        for s in input.sessions where s.day >= today && s.day <= step.to && s.counts {
            let l = RuleBook.labels(s)
            if l.key || l.brick || l.test {
                XCTAssertTrue(set.moves.contains(.drop(session: s.id)), s.title)
            } else if !set.moves.contains(.drop(session: s.id)) {
                XCTAssertTrue(set.moves.contains(.shorten(session: s.id, minutes: RuleBook.percent(s.plannedMin, 50))), s.title)
            }
        }
        // The eighth day lies on "Three quarters": three quarters there.
        let swim = try XCTUnwrap(input.sessions.first { $0.day == PlanView.addDays(today, 7) && $0.sport == .swim })
        XCTAssertTrue(set.moves.contains(.shorten(session: swim.id, minutes: RuleBook.percent(swim.plannedMin, 75))))
        // One session a day at first: no day of the first two keeps more than one.
        let gone = Set(set.moves.compactMap { m -> String? in if case .drop(let s) = m { return s } else { return nil } })
        for day in [today, PlanView.addDays(today, 1)] {
            XCTAssertLessThanOrEqual(input.sessions.filter { $0.day == day && $0.counts && !gone.contains($0.id) }.count, 1, day)
        }

        // Once it is made, the step's own set follows — and cuts no session a second time.
        var facts = BackFacts253()
        facts.applied = [set.key]
        facts.lightened = Set(set.moves.compactMap(BackPlan253.sessionOf))
        let next = try XCTUnwrap(BackPlan253.due(input, facts: facts))
        XCTAssertEqual(next.kind, .illness)
        for m in next.moves {
            if case .drop = m { continue }
            XCTAssertFalse(facts.lightened.contains(BackPlan253.sessionOf(m) ?? ""), "\(m)")
        }

        // The well day as it was kept (day 7): by the calendar he stands on "Three quarters, one hard session".
        // The days away still come first: half length and all easy for the first four days.
        let (g, _) = away(wellDay: PlanView.addDays(d(2, 1), 6))
        let early = g.input(today)
        XCTAssertEqual(RuleBook.ladderStep(early).step, .week2)
        let first = try XCTUnwrap(BackPlan253.due(early, facts: BackFacts253()))
        XCTAssertEqual(first.kind, .away)
        for s in early.sessions where s.day >= today && s.day <= PlanView.addDays(today, 3) && s.counts {
            XCTAssertFalse(first.moves.contains(.shorten(session: s.id, minutes: RuleBook.percent(s.plannedMin, 75))), s.title)
            XCTAssertTrue(first.moves.contains { BackPlan253.sessionOf($0) == s.id }, s.title)
        }

        // An ordinary way back with nothing done before it at all: no "days away", the step's own set as before.
        var plain = Fixture.standard()
        plain.health = RBHealthTaps(illSince: d(3, 0), illness: .belowNeck, symptomFreeSince: d(4, 2))
        XCTAssertEqual(BackPlan253.due(plain.input(d(5, 0)), facts: BackFacts253())?.kind, .illness)
    }

    // MARK: e — a test that is also the race day does not stop the whole set

    func testAProtectedTestIsLeftOutAndTheSetIsStillMade() throws {
        var f = Fixture.standard()
        f.allDone(before: d(2, 0))
        let today = d(3, 2)
        // An invented session inside the lighter days: named a test, and marked as a race-day effort.
        let i = f.index(f.id(3, "Steady easy run"))
        f.sessions[i].title = "TEST — club time trial"
        f.sessions[i].intensity = "Race day"
        let input = f.input(today)
        XCTAssertTrue(RuleBook.labels(input.sessions.first { $0.id == f.sessions[i].id }!).race)
        let set = try XCTUnwrap(BackPlan253.due(input, facts: BackFacts253()), "the set must not stop without a word")
        XCTAssertFalse(set.moves.isEmpty)
        XCTAssertFalse(set.moves.contains { BackPlan253.sessionOf($0) == f.sessions[i].id })
    }

    // MARK: 5 — what counts as a session for coming back and for a step of the way back

    func testOnlyRealSessionsEndTheDaysAway() throws {
        var f = Fixture.standard()
        f.allDone(before: d(2, 0))
        let today = d(3, 2)
        let last = d(1, 6)
        // In the days away: a stretch ticked from the morning notes, a walk the watch saw, a walk he wrote in himself
        // without calling it training, a yoga hour he did call training.
        f.sessions.append(RBSession(id: "stretch", day: d(2, 3), sport: .other, title: "Morning mobility", plannedMin: 10,
                                    intensity: "", originalWeek: 2, status: .done))
        f.extras = [RBExtra(day: d(2, 4), activity: "hike", minutes: 35, countsAsTraining: false),
                    RBExtra(day: d(2, 5), activity: "walk", minutes: 50, countsAsTraining: false),
                    RBExtra(day: d(2, 6), activity: "yoga", minutes: 60, countsAsTraining: true)]
        XCTAssertEqual(BackPlan253.doneDays(f.input(today)).max(), last)
        let r = try XCTUnwrap(BackPlan253.returned(f.input(today)))
        XCTAssertEqual(r.lastBefore, last)
        XCTAssertEqual(r.gapDays, 9)
        XCTAssertNil(r.firstBack)
        // The load rules still read the watch's walk as before (a hiking week is not days off).
        XCTAssertTrue(f.input(today).countsExtra(f.extras[0]))

        // An extra he entered himself as training does count, and so does a strength session.
        f.extras.append(RBExtra(day: d(3, 0), activity: "rowing", minutes: 40, countsAsTraining: true))
        XCTAssertTrue(BackPlan253.doneDays(f.input(today)).contains(d(3, 0)))
        f.done(f.id(3, "Strength A"))
        XCTAssertEqual(BackPlan253.returned(f.input(today))?.firstBack, d(3, 0))

        // A step of the way back is not moved on by a stretch either: it still waits.
        var w = Fixture.standard()
        w.health = RBHealthTaps(illSince: d(1, 0), illness: .belowNeck, symptomFreeSince: d(1, 3))
        let easy = try XCTUnwrap(RuleBook.wayBack(w.health, w.settings).first { $0.step == .easyDays })
        w.sessions.append(RBSession(id: "stretch", day: easy.from, sport: .other, title: "Morning mobility", plannedMin: 10,
                                    intensity: "", originalWeek: 1, status: .done))
        w.extras = [RBExtra(day: easy.to, activity: "hike", minutes: 45, countsAsTraining: false)]
        let late = PlanView.addDays(easy.to, 2)
        w.health.done = RBDoneDays(days: BackPlan253.doneDays(w.input(late)), asOf: late)
        XCTAssertEqual(RuleBook.waitingStep(w.health, w.settings, today: late)?.step, .easyDays)
    }

    // MARK: 4, 12 — the running illness wins its name; an earlier one always has an end; the same list on every device

    func testTheRunningIllnessWinsItsNameAndAnEarlierOneEnds() throws {
        let s = RuleBookSettings()
        let today = "2031-03-28"
        // He was ill from 5 March and well again; on a way back he falls ill again on the 17th (fever).
        let first = RBHealthTaps(illSince: "2031-03-05", illness: .belowNeck, symptomFreeSince: "2031-03-11")
        let again = RuleBook.fallIll(first, kind: .belowNeck, today: "2031-03-17", settings: s)
        XCTAssertEqual(again.wayBackFrom, "2031-03-05")
        // This device kept the first one as "past"; another device never did. Both list ONE break that still runs.
        let here = Breaks253.list(health: again, past: [first], today: today)
        let there = Breaks253.list(health: again, today: today)
        XCTAssertEqual(here, there)
        XCTAssertEqual(here.map { $0.label(today: today) }, ["Ill \u{00B7} since 5 Mar"])
        XCTAssertTrue(Breaks253.breakDays(here, today: today).contains("2031-03-20"))
        // Nothing is kept apart for an illness the running one covers.
        XCTAssertTrue(Breaks253.records(past: [first], health: again).isEmpty)

        // An earlier illness that never got a well day, replaced by a separate one months later: it ends the day before that.
        let open = RBHealthTaps(illSince: "2031-01-10", illness: .aboveNeck)
        let now = RBHealthTaps(illSince: "2031-03-20", illness: .aboveNeck, symptomFreeSince: "2031-03-23")
        let list = Breaks253.list(health: now, past: [open], today: today)
        // (Two breaks of one kind that touch read as one: he never said he was well in between.)
        XCTAssertEqual(list.map { $0.label(today: today) }, ["Ill \u{00B7} 10 Jan\u{2013}22 Mar"])
        XCTAssertFalse(Breaks253.breakDays(list, today: today).contains("2031-03-25"), "no break without an end")
        XCTAssertFalse(list.contains { $0.isRunning(today: today) })

        // Kept in the shared note, every device lists it — also one that never knew the earlier illness.
        let stamp = Date(timeIntervalSince1970: 1_900_000_000)
        let records = Breaks253.records(past: [open], health: now, at: stamp)
        XCTAssertEqual(records.map(\.id), ["ill|2031-01-10"])
        XCTAssertEqual(records.first?.to, "2031-03-19")
        let shared = Breaks253.join([], Breaks253.missing(records, in: []))
        func labels(_ l: [TrainingBreak]) -> [String] { l.map { $0.label(today: today) } }
        XCTAssertEqual(labels(Breaks253.list(health: now, entered: shared, today: today)), labels(list))
        XCTAssertEqual(labels(Breaks253.list(health: now, past: [open], entered: shared, today: today)), labels(list), "listed once, not twice")
        XCTAssertEqual(Breaks253.breakDays(Breaks253.list(health: now, entered: shared, today: today), today: today), Breaks253.breakDays(list, today: today))
        // Held already (or held longer, or removed): nothing is written again, so two devices never write it back and forth.
        XCTAssertTrue(Breaks253.missing(records, in: shared).isEmpty)
        var longer = shared; longer[0].to = "2031-03-25"
        XCTAssertTrue(Breaks253.missing(records, in: longer).isEmpty)
        var removed = shared; removed[0].removed = true
        XCTAssertTrue(Breaks253.missing(records, in: removed).isEmpty)
        var shorter = shared; shorter[0].to = "2031-02-01"
        XCTAssertEqual(Breaks253.missing(records, in: shorter).count, 1)
        // His own entered break is never taken for one of these.
        XCTAssertTrue(Breaks253.isHisOwn(TrainingBreak(id: "t1", kind: .travel, from: "2031-02-01", to: "2031-02-05")))
        XCTAssertFalse(Breaks253.isHisOwn(records[0]))
    }

    // MARK: 8a — a break entered as "Still running" ends by itself

    func testARunningEnteredBreakEndsTheDayBeforeTheFirstSession() throws {
        let t0 = Date(timeIntervalSince1970: 1_900_000_000), t1 = Date(timeIntervalSince1970: 1_900_500_000)
        let trip = TrainingBreak(id: "t1", kind: .travel, from: "2031-02-03", to: nil, at: t0)
        let closed = TrainingBreak(id: "t2", kind: .other, from: "2031-01-02", to: "2031-01-06", at: t0)
        let today = "2031-02-20"
        // Nothing done since it began (a session on its first day or before does not end it): it runs on.
        XCTAssertTrue(Breaks253.endedBySession([trip, closed], done: ["2031-01-30", "2031-02-03"], today: today, now: t1).isEmpty)
        // His first session after it began, on the 12th: the break ends on the 11th, stamped later so every device takes it.
        let ended = Breaks253.endedBySession([trip, closed], done: ["2031-01-30", "2031-02-12", "2031-02-14"], today: today, now: t1)
        XCTAssertEqual(ended.map(\.id), ["t1"])
        XCTAssertEqual(ended.first?.to, "2031-02-11")
        XCTAssertGreaterThan(try XCTUnwrap(ended.first).at, trip.at)
        let joined = Breaks253.join([trip, closed], ended)
        let list = Breaks253.list(health: RBHealthTaps(), entered: joined, today: today)
        XCTAssertEqual(list.last?.label(today: today), "Travel \u{00B7} 3\u{2013}11 Feb")
        XCTAssertFalse(Breaks253.breakDays(list, today: today).contains("2031-02-15"))
        // Done once: nothing more to end. An illness from his Not well taps is never ended here.
        XCTAssertTrue(Breaks253.endedBySession(joined, done: ["2031-02-12"], today: today, now: t1).isEmpty)
        let ill = TrainingBreak(id: "ill|2031-02-01", kind: .ill, from: "2031-02-01", to: nil)
        XCTAssertTrue(Breaks253.endedBySession([ill], done: ["2031-02-12"], today: today, now: t1).isEmpty)
    }

    // MARK: 10 — the lighter days and what he then does (the real plan of the fixture)

    private func lighterPlan() throws -> (book: PlanBook, set: BackSet253, today: String) {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/plan", withExtension: "xlsx"))
        var book = try PlanImport.read(try Data(contentsOf: url), fileName: "plan.xlsx", today: "2026-09-16").book
        let first = try XCTUnwrap(RuleBook.input(book: book, today: "2026-09-16").sessions.filter { $0.counts }.min { $0.day < $1.day })
        var e = LogEntry(); e.actualDuration = "40"
        try book.apply(QueuedEntry(workout: try XCTUnwrap(book.session(first.id)), entry: e, now: Date(timeIntervalSince1970: 1_800_000_000)),
                       now: Date(timeIntervalSince1970: 1_800_000_000))
        let today = PlanView.addDays(first.day, 6)
        let input = RuleBook.input(book: book, today: today)
        let set = try XCTUnwrap(BackPlan253.due(input, facts: BackPlan253.facts(book)))
        try BackPlan253.apply(set, input: input, to: &book, now: Date(timeIntervalSince1970: 1_800_900_000))
        return (book, set, today)
    }

    func testUndoTakesBackOnlyTheDaysStillAhead() throws {
        let made = try lighterPlan()
        var book = made.book
        let rows = BackPlan253.rows(book, from: made.today)
        let days = Set(rows.map(\.day)).sorted()
        try XCTSkipIf(days.count < 2, "the fixture's lighter days lie on one day only")
        // Two days later: what lay on the days before stays as he lived it; the rest goes back.
        let later = days[days.count / 2]
        let passed = rows.filter { $0.day < later }, ahead = rows.filter { $0.day >= later }
        XCTAssertFalse(passed.isEmpty); XCTAssertFalse(ahead.isEmpty)
        let before = book
        let result = BackPlan253.undo([made.set.key], in: &book, from: later)
        XCTAssertEqual(result.undone, ahead.count)
        XCTAssertEqual(result.kept, 0)
        for row in passed {
            let c = try XCTUnwrap(book.changes.first { $0.id == row.id })
            XCTAssertFalse(c.undone, row.title)
            XCTAssertEqual(book.draft(of: c.key), before.draft(of: c.key), "a day that passed reads as he lived it")
        }
        for row in ahead { XCTAssertTrue(try XCTUnwrap(book.changes.first { $0.id == row.id }).undone, row.title) }
    }

    func testASessionTheLighterDaysRestedIsBroughtBackWhenHeDidIt() throws {
        // The lighter days (an invented set) turn tomorrow's run into rest: "one session a day at first".
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/plan", withExtension: "xlsx"))
        var book = try PlanImport.read(try Data(contentsOf: url), fileName: "plan.xlsx", today: "2026-09-16").book
        let start = "2026-09-15"
        let input = RuleBook.input(book: book, today: start)
        let run = try XCTUnwrap(input.sessions.first { $0.day > start && $0.sport == .run && $0.status == .open })
        let ride = try XCTUnwrap(input.sessions.first { $0.day > run.day && $0.sport == .bike && $0.status == .open })
        let set = BackSet253(kind: .away, key: "away|2026-09-09", moves: [.drop(session: run.id), .shorten(session: ride.id, minutes: 30)],
                             title: "Lighter days after 5 days away", why: "", from: start, to: ride.day, kept: [])
        try BackPlan253.apply(set, input: input, to: &book, now: Date(timeIntervalSince1970: 1_800_900_000))
        let made = (set: set, today: start)
        XCTAssertEqual(book.session(run.id)?.title, BackPlan253.restTitle)
        let rest = try XCTUnwrap(book.changes.first { BackPlan253.setKey(of: $0.id) == set.key && $0.key == run.id })
        // A session only made shorter is still open: it is not one of these.
        XCTAssertFalse(GarminMark.rested(in: book, today: ride.day, oldest: start).contains { $0.key == ride.id })
        let was = try XCTUnwrap(rest.undo)
        let day = try XCTUnwrap(book.session(rest.key)).dayKey
        // Before its day has come it is not offered; on its day it is, as the session it was.
        XCTAssertFalse(GarminMark.rested(in: book, today: PlanView.addDays(day, -1), oldest: made.today).contains { $0.key == rest.key })
        let offered = try XCTUnwrap(GarminMark.rested(in: book, today: day, oldest: made.today).first { $0.key == rest.key })
        XCTAssertEqual(offered.sport, was.discipline.id)
        XCTAssertEqual(offered.day, day)
        // The watch holds an activity of that day and sport (invented), a little shorter than planned.
        let type = ["run": "running", "bike": "cycling", "swim": "lap_swimming", "strength": "strength_training"][offered.sport] ?? "running"
        let seconds = max(900, ((offered.plannedSeconds ?? 2400) * 0.8 / 60).rounded() * 60)
        let act = GarminActivitySummary(id: 440_021, name: "Invented", typeKey: type, day: day, startGMT: nil, seconds: seconds, metres: 6_000, avgHr: 128)
        let mark = try XCTUnwrap(GarminMark.marks(open: [offered], activities: [act], today: day).first)
        XCTAssertEqual(mark.key, rest.key)
        // An activity another session already took marks nothing here.
        XCTAssertTrue(GarminMark.marks(open: [offered], activities: [act], used: [440_021], today: day).isEmpty)

        // The session is back as it was, at the watch's length; one change, named after the session.
        let id = try XCTUnwrap(GarminMark.bringBack(mark, in: &book, now: Date(timeIntervalSince1970: 1_801_000_000)))
        XCTAssertEqual(id, GarminMark.backID(rest.key))
        let back = try XCTUnwrap(book.session(rest.key))
        XCTAssertEqual(back.discipline.id, was.discipline.id)
        XCTAssertEqual(back.title, was.title)
        XCTAssertEqual(Plan.plannedSeconds(back, book.mapping), seconds)
        XCTAssertEqual(book.changes.filter { $0.id == id }.count, 1)
        XCTAssertEqual(book.changes.first { $0.id == id }?.why, GarminMark.backWhy)
        // Never a second time, and it is no longer offered.
        XCTAssertNil(try GarminMark.bringBack(mark, in: &book))
        XCTAssertFalse(GarminMark.rested(in: book, today: day, oldest: made.today).contains { $0.key == rest.key })
        // It takes the watch's mark like any session, and the lighter days' Undo leaves it alone.
        let entry = try XCTUnwrap(GarminMark.entry(for: mark, sport: back.discipline.id))
        XCTAssertEqual(entry.tickedFrom, "garmin:440021")
        try book.apply(QueuedEntry(workout: back, entry: entry, now: Date(timeIntervalSince1970: 1_801_000_100)), now: Date(timeIntervalSince1970: 1_801_000_100))
        XCTAssertEqual(book.session(rest.key)?.logged, true)
        _ = BackPlan253.undo([made.set.key], in: &book, from: made.today)
        XCTAssertEqual(book.session(rest.key)?.discipline.id, was.discipline.id)
        XCTAssertEqual(book.session(rest.key)?.logged, true)
        // The page still lists the line, with what it became.
        XCTAssertTrue(BackPlan253.rows(book, from: made.today).contains { $0.id == rest.id })
        // Words: plain, nothing owed.
        for word in ["behind", "missed", "owe", "catch up"] { XCTAssertFalse(GarminMark.backWhy.lowercased().contains(word)) }
        XCTAssertEqual(BackPlan253.garminSilent, "Garmin did not answer. The app cannot yet see what you trained while away.")
    }
}
