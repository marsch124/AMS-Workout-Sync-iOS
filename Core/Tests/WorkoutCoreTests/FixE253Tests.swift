import XCTest
@testable import WorkoutCore

/*
 * 2.53, fix round 2 (helper E) after the second reviewer's second look: the break that ends by itself,
 * the brought-back session and "not done", the lighter days after an Undo. Every date, name and number is invented.
 */
final class FixE253Tests: XCTestCase {

    private func noon(_ day: String) -> Date { (parseDayKey(day) ?? Date(timeIntervalSince1970: 0)).addingTimeInterval(12 * 3600) }

    // MARK: a break that ends by itself (finding 4)

    func testABreakEndsByItselfFollowsTheSessionsAndSaysSo() throws {
        let t0 = Date(timeIntervalSince1970: 1_900_000_000)
        let trip = TrainingBreak(id: "t1", kind: .travel, from: "2031-02-03", to: nil, at: t0)
        let byHand = TrainingBreak(id: "t2", kind: .other, from: "2031-01-02", to: "2031-01-06", at: t0)
        let ill = TrainingBreak(id: "ill|2031-02-01", kind: .ill, from: "2031-02-01", to: nil)
        let today = "2031-02-14"
        // Nothing done since it began (a session on its first day or before does not end it): it runs on.
        XCTAssertTrue(Breaks253.settled([trip, byHand, ill], done: ["2031-01-30", "2031-02-03"], today: today).isEmpty)
        // His first session after it began, on the 12th: it ends on the 11th. The moment he saved it is left alone.
        let ended = try XCTUnwrap(Breaks253.settled([trip, byHand, ill], done: ["2031-01-30", "2031-02-12"], today: today).first)
        XCTAssertEqual([ended.id, ended.to ?? "", ended.endedBy ?? ""], ["t1", "2031-02-11", "2031-02-12"])
        XCTAssertEqual(ended.at, trip.at)
        XCTAssertEqual(ended.auto, 1)
        XCTAssertEqual(Breaks253.join([trip], [ended]), [ended])
        XCTAssertEqual(Breaks253.join([ended], [trip]), [ended])
        XCTAssertEqual(Breaks253.list(health: RBHealthTaps(), entered: [ended], today: today).last?.label(today: today), "Travel \u{00B7} 3\u{2013}11 Feb")
        // Done once: nothing more to write. A break he ended himself and an illness from Not well are never touched.
        XCTAssertTrue(Breaks253.settled([ended, byHand, ill], done: ["2031-02-12"], today: today).isEmpty)

        // It says so, once: the words, and the name the answer is kept under (one per session that ended it).
        XCTAssertEqual(Breaks253.endedWords(ended), "Your break ended on Tue 11 Feb, the day before your first session.")
        XCTAssertEqual(Breaks253.endedKey(ended), "breakend|t1|2031-02-12")
        XCTAssertEqual(Breaks253.endedByWords(ended), "It ended by itself: you trained on Wed 12 Feb. Change it if that is not right.")
        XCTAssertNil(Breaks253.endedWords(trip)); XCTAssertNil(Breaks253.endedWords(byHand)); XCTAssertNil(Breaks253.endedByWords(byHand))

        // "Not done after all" on that very session: the break runs again …
        let open = try XCTUnwrap(Breaks253.settled([ended], done: ["2031-01-30"], today: today).first)
        XCTAssertNil(open.to); XCTAssertNil(open.endedBy)
        XCTAssertEqual(open.auto, 2)
        XCTAssertEqual(Breaks253.join([ended], [open]), [open])
        XCTAssertEqual(open.label(today: today), "Travel \u{00B7} since 3 Feb")
        // … or ends before the next session he did.
        XCTAssertEqual(Breaks253.settled([ended], done: ["2031-02-14"], today: today).first?.to, "2031-02-13")
        // Not on a device that has not heard from the others (it may simply not know the session yet), and not weeks later.
        XCTAssertTrue(Breaks253.settled([ended], done: ["2031-01-30"], today: today, caughtUp: false).isEmpty)
        XCTAssertTrue(Breaks253.settled([ended], done: ["2031-01-30"], today: "2031-02-25").isEmpty)
        // An earlier session that turns up moves the end earlier, on any device.
        XCTAssertEqual(Breaks253.settled([ended], done: ["2031-02-10", "2031-02-12"], today: today, caughtUp: false).first?.to, "2031-02-09")

        // "Still running" saved with a session after the first day: the sheet says why it will not stay.
        XCTAssertEqual(Breaks253.firstSession(after: "2031-02-03", done: ["2031-02-03", "2031-02-12", "2031-02-20"], today: today), "2031-02-12")
        XCTAssertNil(Breaks253.firstSession(after: "2031-02-12", done: ["2031-02-12", "2031-02-20"], today: today))
        XCTAssertEqual(Breaks253.cannotRunWords(session: "2031-02-12"), "You trained on Wed 12 Feb, so this break ends on Tue 11 Feb, the day before.")
        for words in [Breaks253.endedWords(ended) ?? "", Breaks253.endedByWords(ended) ?? "", Breaks253.cannotRunWords(session: "2031-02-12")] {
            for bad in ["delete", "missed", "behind", "owe", "catch up", "should"] { XCTAssertFalse(words.lowercased().contains(bad), words) }
        }

        // The file: a break as he entered it reads as before; the app's own end travels and comes back the same.
        let plain = String(decoding: try JSONEncoder().encode(trip), as: UTF8.self)
        XCTAssertFalse(plain.contains("auto") || plain.contains("endedBy"), plain)
        XCTAssertEqual(try JSONDecoder().decode(TrainingBreak.self, from: JSONEncoder().encode(ended)), ended)
    }

    func testHisOwnHandAlwaysStandsOverTheAutomaticEnd() throws {
        let t0 = Date(timeIntervalSince1970: 1_900_000_000)
        let trip = TrainingBreak(id: "t1", kind: .ill, from: "2031-02-03", to: nil, at: t0)
        let today = "2031-02-14"
        // The Mac sees his session and ends the break.
        let ended = try XCTUnwrap(Breaks253.settled([trip], done: ["2031-02-12"], today: today).first)
        func both(_ a: TrainingBreak, _ b: TrainingBreak, _ line: UInt = #line) -> TrainingBreak? {
            let x = Breaks253.join([a], [b]), y = Breaks253.join([b], [a])
            XCTAssertEqual(x, y, "the same whichever device is read first", line: line)
            return x.first
        }
        // He removed it on the phone BEFORE the Mac ended it (the Mac had not heard): removed it stays.
        let removedBefore = Breaks253.removed(trip, now: t0.addingTimeInterval(600))
        XCTAssertEqual(both(removedBefore, ended)?.removed, true)
        // He removes it AFTER, having seen the end.
        let removedAfter = Breaks253.removed(ended, now: t0.addingTimeInterval(900))
        XCTAssertEqual(both(removedAfter, ended)?.removed, true)
        XCTAssertNil(removedAfter.endedBy)
        // The same with his own Change (new last day), before and after.
        var mine = trip; mine.to = "2031-02-08"
        let changedBefore = Breaks253.entered(mine, replacing: trip, today: today, now: t0.addingTimeInterval(600))
        XCTAssertEqual(both(changedBefore, ended)?.to, "2031-02-08")
        let changedAfter = Breaks253.entered(mine, replacing: ended, today: today, now: t0.addingTimeInterval(900))
        XCTAssertEqual(both(changedAfter, ended)?.to, "2031-02-08")
        XCTAssertNil(both(changedAfter, ended)?.endedBy)
        // Also with the phone's clock an hour behind, and after the app has rewritten the break three times.
        var often = ended; often.auto = 3; often.to = "2031-02-09"; often.endedBy = "2031-02-10"
        let slowRemove = Breaks253.removed(trip, now: t0.addingTimeInterval(-3600))
        let slowChange = Breaks253.entered(mine, replacing: trip, today: today, now: t0.addingTimeInterval(-3600))
        XCTAssertEqual(both(slowRemove, often)?.removed, true)
        XCTAssertEqual(both(slowChange, often)?.to, "2031-02-08")
        // He says "Still running" again after the end: his word stands over the old end …
        var again = ended; again.to = nil
        let running = Breaks253.entered(again, replacing: ended, today: today, now: t0.addingTimeInterval(900))
        XCTAssertNil(both(running, ended)?.to)
        // … and what he set by hand is never ended or opened by the app.
        XCTAssertTrue(Breaks253.settled([changedAfter], done: ["2031-02-05", "2031-02-12"], today: today).isEmpty)
        // The whole shared note joins the same way.
        let a = PauseShare(breaks: [removedBefore]), b = PauseShare(breaks: [ended])
        XCTAssertEqual(PauseShare.join(a, b).breaks, PauseShare.join(b, a).breaks)
        XCTAssertEqual(PauseShare.join(a, b).breaks.first?.removed, true)
    }

    func testTheCoachTreatsAnIllnessThatEndedAsComingBackForSevenDays() {
        let f = Fixture.standard()
        let today = Fixture.day(1, 1)
        let run = f.id(1, "Steady easy run with pickups")
        // Ill, entered by himself, ended two days ago (by itself on his first session, or by hand: the same).
        let byItself = TrainingBreak(id: "own", kind: .ill, from: PlanView.addDays(today, -8), to: PlanView.addDays(today, -2),
                                     endedBy: PlanView.addDays(today, -1), auto: 1)
        var byHand = byItself; byHand.endedBy = nil; byHand.auto = 0
        for own in [byItself, byHand] {
            let found = CoachBreak253.comingBack(entered: [own], breaks: [own], today: today)
            XCTAssertEqual(found, own)
            // A card may only make things lighter (or leave them): the way-back handling the app already has.
            let input = CoachBreak253.judged(f.input(today), illBreak: nil, back: found)
            XCTAssertNil(CoachChange.problem([.drop(session: run)], input: input))
            for m in [Move.lengthen(session: run, minutes: 300), .setIntensity(session: run, intensity: "Z4"),
                      .addSession(sport: .run, day: Fixture.day(1, 2), minutes: 30, intensity: "Z2")] {
                XCTAssertEqual(CoachChange.problem([m], input: input), "nothing gets longer, harder or added while you are ill, paused or on the way back.")
            }
            // What Claude is told: coming back, lighter only, no test. And the doctor line goes under the answer.
            let lines = CoachBreak253.lines(health: RBHealthTaps(), entered: [own], today: today)
            XCTAssertTrue(lines[0].hasPrefix("He was ill until ") && lines[0].contains("coming back"), lines[0])
            XCTAssertTrue(lines.contains(CoachBreak253.lighterCardRule))
            XCTAssertTrue(lines.contains(CoachBreak253.noTestRule))
            XCTAssertFalse(lines.contains(CoachBreak253.restCardRule))
            XCTAssertTrue(CoachBreak253.needsDoctorLine(health: RBHealthTaps(), breaks: [own], entered: [own], today: today))
        }
        // Without such a break the judge is as it was: not on any step.
        XCTAssertEqual(RuleBook.ladderStep(CoachBreak253.judged(f.input(today), illBreak: nil, back: nil)).step, .none)
        // Seven days after its last day, and no longer.
        let last = PlanView.addDays(byHand.to ?? today, CoachBreak253.comingBackDays)
        XCTAssertNotNil(CoachBreak253.comingBack(entered: [byHand], breaks: [byHand], today: last))
        XCTAssertNil(CoachBreak253.comingBack(entered: [byHand], breaks: [byHand], today: PlanView.addDays(last, 1)))
        XCTAssertFalse(CoachBreak253.needsDoctorLine(health: RBHealthTaps(), breaks: [byHand], entered: [byHand], today: PlanView.addDays(last, 1)))
        // Travel is never an illness; a removed break is gone; and while an illness still runs it is "resting", not this.
        var trip = byHand; trip.kind = .travel
        var gone = byHand; gone.removed = true
        let running = TrainingBreak(id: "now", kind: .ill, from: PlanView.addDays(today, -1), to: nil)
        XCTAssertNil(CoachBreak253.comingBack(entered: [trip], breaks: [trip], today: today))
        XCTAssertNil(CoachBreak253.comingBack(entered: [gone], breaks: [], today: today))
        XCTAssertNil(CoachBreak253.comingBack(entered: [byHand, running], breaks: [byHand, running], today: today))
        // His own taps already hold him on the rest step: that stands.
        var resting = f; resting.health = RBHealthTaps(illSince: PlanView.addDays(today, -1), illness: .belowNeck)
        XCTAssertEqual(RuleBook.ladderStep(CoachBreak253.judged(resting.input(today), illBreak: nil, back: byHand)).step, .rest)
    }

    // MARK: a brought-back session he did not do after all (finding 5)

    /* The lighter days turned a run into rest; `book` is the plan on the morning of that run's day. */
    private func restedRun() throws -> (book: PlanBook, key: String, day: String, set: BackSet253, mark: GarminMark.Mark, was: Workout) {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/plan", withExtension: "xlsx"))
        var book = try PlanImport.read(try Data(contentsOf: url), fileName: "plan.xlsx", today: "2026-09-16").book
        let start = "2026-09-15"
        let input = RuleBook.input(book: book, today: start)
        let run = try XCTUnwrap(input.sessions.first { $0.day > start && $0.sport == .run && $0.status == .open })
        let set = BackSet253(kind: .away, key: "away|2026-09-09", moves: [.drop(session: run.id)],
                             title: "Lighter days after 5 days away", why: "", from: start, to: run.day, kept: [])
        try BackPlan253.apply(set, input: input, to: &book, now: noon(start))
        let rest = try XCTUnwrap(book.changes.first { BackPlan253.setKey(of: $0.id) == set.key && $0.key == run.id })
        let offered = try XCTUnwrap(GarminMark.rested(in: book, today: run.day, oldest: start).first { $0.key == run.id })
        let act = GarminActivitySummary(id: 551_207, name: "Invented", typeKey: "running", day: run.day, startGMT: nil, seconds: 45 * 60, metres: 7_100, avgHr: 131)
        let mark = try XCTUnwrap(GarminMark.marks(open: [offered], activities: [act], today: run.day).first)
        return (book, run.id, run.day, set, mark, try XCTUnwrap(rest.undo))
    }

    /* One device: the watch brings the session back and marks it, at `at`. */
    private func broughtBack(_ base: PlanBook, _ mark: GarminMark.Mark, at: Date) throws -> PlanBook {
        var book = base
        XCTAssertNotNil(try GarminMark.bringBack(mark, in: &book, now: at))
        let w = try XCTUnwrap(book.session(mark.key))
        let entry = try XCTUnwrap(GarminMark.entry(for: mark, sport: w.discipline.id))
        try book.apply(QueuedEntry(workout: w, entry: entry, now: at.addingTimeInterval(1)), now: at.addingTimeInterval(1))
        XCTAssertEqual(book.session(mark.key)?.logged, true)
        return book
    }

    /* "Not done after all" as the app writes it: the log taken out and the session at rest again, in one go. */
    private func notDone(_ book: PlanBook, _ key: String, at: Date) throws -> PlanBook {
        var out = book
        var e = LogEntry(); e.notDone = true
        try out.apply(QueuedEntry(workout: try XCTUnwrap(out.session(key)), entry: e, now: at), now: at)
        GarminMark.restAgain(key, in: &out, now: at)
        return out
    }

    func testNotDoneLaysABroughtBackSessionAtRestAgain() throws {
        let made = try restedRun()
        let t = noon(made.day)
        let back = try broughtBack(made.book, made.mark, at: t)
        XCTAssertEqual(back.session(made.key)?.discipline.id, "run")
        // Whatever door he takes, "not done" is this one step: not done, and the rest day it was.
        let after = try notDone(back, made.key, at: t.addingTimeInterval(60))
        let now = try XCTUnwrap(after.session(made.key))
        XCTAssertEqual(now.title, BackPlan253.restTitle)
        XCTAssertEqual(now.discipline.id, "rest")
        XCTAssertFalse(now.logged)
        XCTAssertEqual(after.changes.first { $0.id == GarminMark.backID(made.key) }?.undone, true)
        // The lighter days stand as before, with their own Undo; the watch never brings it back a second time.
        XCTAssertEqual(BackPlan253.standing(after, today: made.day), [made.set.key])
        XCTAssertTrue(GarminMark.rested(in: after, today: made.day, oldest: "2026-09-15").isEmpty)
        // Nothing else is ever touched: a session never brought back, one still done, and a second call.
        var same = after
        XCTAssertFalse(GarminMark.restAgain(made.key, in: &same))
        XCTAssertEqual(same, after)
        var done = back
        XCTAssertFalse(GarminMark.restAgain(made.key, in: &done))
        XCTAssertEqual(done, back)
        var plain = made.book
        XCTAssertFalse(GarminMark.restAgain(made.key, in: &plain))
        XCTAssertTrue(GarminMark.standingOpenAfterTakenBack(in: after).isEmpty)

        // Today's line: on a day that is a rest day again there is no session to open.
        let line = TodayAction(day: made.day, kind: .notDone, subject: made.key, name: "Wed run", detail: TodayActions.restAgainDetail)
        XCTAssertEqual(TodayActions.sentence(line, canUndo: false), "Marked not done: Wed run \u{00B7} it is rest again \u{00B7} to bring it back: Settings \u{203A} Changes to the plan")
        let usual = TodayAction(day: made.day, kind: .notDone, subject: made.key, name: "Wed run")
        XCTAssertEqual(TodayActions.sentence(usual, canUndo: false), "Marked not done: Wed run \u{00B7} to mark it done again, open the session")
    }

    func testTwoDevicesBroughtItBackTheSameComesOutWhicheverUndoes() throws {
        let made = try restedRun()
        let t = noon(made.day)
        // The phone brings it back at 12:00, the Mac — which has not met iCloud — at 12:05.
        let phone = try broughtBack(made.book, made.mark, at: t)
        let mac = try broughtBack(made.book, made.mark, at: t.addingTimeInterval(300))

        /* The two plans meet; whichever device looks then lays an open one at rest (the app does this by itself). */
        func met(_ a: PlanBook, _ b: PlanBook) throws -> PlanBook {
            var joined = try BookMerge.merged(a, b)
            XCTAssertEqual(try BookMerge.merged(b, a), joined)
            for key in GarminMark.standingOpenAfterTakenBack(in: joined) { GarminMark.restAgain(key, in: &joined, now: t.addingTimeInterval(3600)) }
            XCTAssertTrue(GarminMark.standingOpenAfterTakenBack(in: joined).isEmpty)
            return joined
        }
        // The join alone would leave it open when he undid on the phone: the Mac's later copy of the session wins the
        // plan side, his "no" wins the log, and the change reads "taken back" — the case the second reviewer found.
        let raw = try BookMerge.merged(try notDone(phone, made.key, at: t.addingTimeInterval(60)), mac)
        XCTAssertEqual(GarminMark.standingOpenAfterTakenBack(in: raw), [made.key])
        XCTAssertEqual(raw.session(made.key)?.discipline.id, "run")
        XCTAssertEqual(raw.session(made.key)?.logged, false)
        // He taps Undo on the PHONE at 12:01, before the Mac's later copy arrives …
        let viaPhone = try met(try notDone(phone, made.key, at: t.addingTimeInterval(60)), mac)
        // … or on the MAC at 12:06.
        let viaMac = try met(phone, try notDone(mac, made.key, at: t.addingTimeInterval(360)))
        // … or after the two have met, on either.
        let viaBoth = try notDone(try met(phone, mac), made.key, at: t.addingTimeInterval(900))

        for (name, book) in [("phone", viaPhone), ("mac", viaMac), ("after meeting", viaBoth)] {
            let now = try XCTUnwrap(book.session(made.key), name)
            XCTAssertEqual(now.discipline.id, "rest", name)
            XCTAssertEqual(now.title, BackPlan253.restTitle, name)
            XCTAssertFalse(now.logged, name)
            XCTAssertFalse(now.missed, name)
            XCTAssertEqual(book.draft(of: made.key), viaPhone.draft(of: made.key), name)
            XCTAssertEqual(book.changes.first { $0.id == GarminMark.backID(made.key) }?.undone, true, name)
            XCTAssertTrue(GarminMark.rested(in: book, today: made.day, oldest: "2026-09-15").isEmpty, name)
        }
        // And when he does NOT undo, both devices keep the one session, done once.
        let kept = try met(phone, mac)
        XCTAssertEqual(kept.session(made.key)?.logged, true)
        XCTAssertEqual(kept.session(made.key)?.discipline.id, "run")
        XCTAssertEqual(kept.changes.filter { $0.id == GarminMark.backID(made.key) }.count, 1)
    }

    // MARK: the lighter days after his Undo (finding 6)

    /* The fixture's plan: one session done, then six days with nothing; the lighter days made on day 7 and taken back the day after. */
    private func undoneLighterDays() throws -> (book: PlanBook, first: BackSet253, madeOn: String) {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/plan", withExtension: "xlsx"))
        var book = try PlanImport.read(try Data(contentsOf: url), fileName: "plan.xlsx", today: "2026-09-16").book
        let first = try XCTUnwrap(RuleBook.input(book: book, today: "2026-09-16").sessions.filter { $0.counts }.min { $0.day < $1.day })
        var e = LogEntry(); e.actualDuration = "40"
        try book.apply(QueuedEntry(workout: try XCTUnwrap(book.session(first.id)), entry: e, now: noon(first.day)), now: noon(first.day))
        let today = PlanView.addDays(first.day, 6)
        let input = RuleBook.input(book: book, today: today)
        let set = try XCTUnwrap(BackPlan253.due(input, facts: BackPlan253.facts(book)))
        XCTAssertEqual(set.key, "away|" + first.day)
        XCTAssertFalse(set.offered)
        try BackPlan253.apply(set, input: input, to: &book, now: noon(today))
        // While it stands nothing more is due, today or tomorrow.
        XCTAssertNil(BackPlan253.due(RuleBook.input(book: book, today: PlanView.addDays(today, 1)), facts: BackPlan253.facts(book)))
        // The day after he takes the lighter days back (the day that passed stays as he lived it).
        let undone = BackPlan253.undo([set.key], in: &book, from: PlanView.addDays(today, 1), now: noon(PlanView.addDays(today, 1)))
        XCTAssertGreaterThan(undone.undone, 0)
        XCTAssertTrue(BackPlan253.facts(book).takenBack(set.key, today: PlanView.addDays(today, 1)))
        return (book, set, today)
    }

    func testAfterHisUndoTheSameReturnIsOfferedNotMade() throws {
        let made = try undoneLighterDays()
        var book = made.book
        let day = PlanView.addDays(made.madeOn, 1)
        // Still away, the lighter days taken back: never by themselves again, but offered under a name of its own.
        let offer = try XCTUnwrap(BackPlan253.due(RuleBook.input(book: book, today: day), facts: BackPlan253.facts(book)))
        XCTAssertEqual(offer.kind, .away)
        XCTAssertTrue(offer.offered)
        XCTAssertEqual(offer.key, made.first.key + "|again1")
        XCTAssertFalse(offer.moves.isEmpty)
        // His tap on "Make the days lighter now" makes it; then it stands and nothing is offered.
        XCTAssertFalse(try BackPlan253.apply(offer, input: RuleBook.input(book: book, today: day), to: &book, now: noon(day)).isEmpty)
        XCTAssertEqual(BackPlan253.standing(book, today: day), [offer.key])
        XCTAssertNil(BackPlan253.due(RuleBook.input(book: book, today: day), facts: BackPlan253.facts(book)))
        // Taken back once more: offered once more, again under a new name.
        _ = BackPlan253.undo([offer.key], in: &book, from: day, now: noon(day))
        let second = try XCTUnwrap(BackPlan253.due(RuleBook.input(book: book, today: day), facts: BackPlan253.facts(book)))
        XCTAssertTrue(second.offered)
        XCTAssertEqual(second.key, made.first.key + "|again2")
        XCTAssertEqual(BackPlan253.offeredLine, "The coming days are as planned. One tap makes them lighter.")
    }

    /* Fix round 3 (finding 1): his Undo holds also when he trains afterwards — offered, never made by itself. */
    func testAfterHisUndoASessionLaterStillOnlyOffers() throws {
        let made = try undoneLighterDays()
        var book = made.book
        // Four days later he really trains again: the first open session of that day, done.
        let from = PlanView.addDays(made.madeOn, 4)
        let s = try XCTUnwrap(RuleBook.input(book: book, today: from).sessions
            .filter { $0.day >= from && $0.counts && $0.status == .open && BackPlan253.sessionSports.contains($0.sport) }.min { $0.day < $1.day })
        var e = LogEntry(); e.actualDuration = "35"
        try book.apply(QueuedEntry(workout: try XCTUnwrap(book.session(s.id)), entry: e, now: noon(s.day)), now: noon(s.day))
        let input = RuleBook.input(book: book, today: s.day)
        XCTAssertEqual(try XCTUnwrap(BackPlan253.returned(input)).firstBack, s.day)
        let set = try XCTUnwrap(BackPlan253.due(input, facts: BackPlan253.facts(book)))
        XCTAssertEqual(set.kind, .away)
        XCTAssertTrue(set.offered, "the lighter days he took back came again by themselves")
        XCTAssertEqual(set.key, made.first.key + "|again1")
        XCTAssertFalse(set.moves.isEmpty)
    }

    /* Fix round 3 (finding 1, the reviewer's case): made while away, first session the day after, Undo that day → only offered. */
    func testUndoOnTheDayOfHisFirstSessionHolds() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/plan", withExtension: "xlsx"))
        var book = try PlanImport.read(try Data(contentsOf: url), fileName: "plan.xlsx", today: "2026-09-16").book
        let first = try XCTUnwrap(RuleBook.input(book: book, today: "2026-09-16").sessions.filter { $0.counts }.min { $0.day < $1.day })
        var e = LogEntry(); e.actualDuration = "40"
        try book.apply(QueuedEntry(workout: try XCTUnwrap(book.session(first.id)), entry: e, now: noon(first.day)), now: noon(first.day))
        let made = PlanView.addDays(first.day, 6)
        let set = try XCTUnwrap(BackPlan253.due(RuleBook.input(book: book, today: made), facts: BackPlan253.facts(book)))
        try BackPlan253.apply(set, input: RuleBook.input(book: book, today: made), to: &book, now: noon(made))
        // The day after: his first session back, then his Undo.
        let day = PlanView.addDays(made, 1)
        let s = try XCTUnwrap(RuleBook.input(book: book, today: day).sessions
            .filter { $0.day >= day && $0.counts && $0.status == .open && BackPlan253.sessionSports.contains($0.sport) }.min { $0.day < $1.day })
        var back = LogEntry(); back.actualDuration = "30"
        try book.apply(QueuedEntry(workout: try XCTUnwrap(book.session(s.id)), entry: back, now: noon(s.day)), now: noon(s.day))
        XCTAssertGreaterThan(BackPlan253.undo([set.key], in: &book, from: s.day, now: noon(s.day)).undone, 0)
        for today in [s.day, PlanView.addDays(s.day, 1)] {
            if let again = BackPlan253.due(RuleBook.input(book: book, today: today), facts: BackPlan253.facts(book)) {
                XCTAssertTrue(again.offered, "made again by itself on \(today), after his Undo")
                XCTAssertEqual(again.key, set.key + "|again1")
            }
        }
    }

    /*
     * Fix round 3 (finding 2): the lighter days ran out while he was still away; the day he really returns gets
     * its own. Invented days: last session 9 Sep, app opened 15 Sep (lighter days 15–21 Sep), first session 1 Oct.
     */
    func testLighterDaysThatRanOutWhileAwayComeAgainOnHisReturn() {
        var facts = BackFacts253()
        facts.applied = ["away|2026-09-09"]
        facts.madeOn = ["away|2026-09-09": "2026-09-15"]
        facts.standsUntil = ["away|2026-09-09": "2026-09-21"]
        func name(_ firstBack: String?, _ today: String, _ f: BackFacts253) -> (key: String, offered: Bool) {
            BackPlan253.awayName(Return253(lastBefore: "2026-09-09", firstBack: firstBack, gapDays: 21, gapTo: "2026-09-30"), f, today: today)
        }
        // While they stand, and still away after they ran out: the same name, so nothing is due.
        XCTAssertEqual(name(nil, "2026-09-18", facts).key, "away|2026-09-09")
        XCTAssertEqual(name(nil, "2026-09-25", facts).key, "away|2026-09-09")
        // His first session back, after they ran out: a set of its own, made by itself.
        let own = name("2026-10-01", "2026-10-01", facts)
        XCTAssertEqual(own.key, "away|2026-09-09|back2026-10-01")
        XCTAssertFalse(own.offered)
        // Once that one is made it stands, and after it has run out too nothing more comes for this return.
        facts.applied.insert(own.key); facts.madeOn[own.key] = "2026-10-01"; facts.standsUntil[own.key] = "2026-10-14"
        XCTAssertEqual(name("2026-10-01", "2026-10-02", facts).key, own.key)
        XCTAssertEqual(name("2026-10-01", "2026-10-20", facts).key, own.key)
        // A set that covered his return (first session on one of its days) never makes a second one when it ends.
        var covered = BackFacts253()
        covered.applied = ["away|2026-09-09"]
        covered.madeOn = ["away|2026-09-09": "2026-09-15"]
        covered.standsUntil = ["away|2026-09-09": "2026-09-21"]
        XCTAssertEqual(name("2026-09-16", "2026-09-22", covered).key, "away|2026-09-09")
        XCTAssertEqual(name("2026-09-19", "2026-09-23", covered).key, "away|2026-09-09")
        // Fix round 4: back on one of its last two days (20, 21 Sep): the same own name, but only offered.
        for day in ["2026-09-20", "2026-09-21"] {
            let late = name(day, PlanView.addDays(day, 1), covered)
            XCTAssertEqual(late.key, "away|2026-09-09|back" + day)
            XCTAssertTrue(late.offered, day)
        }
        // The last day is the set's own (made 15 Sep after 5 days away → 7 days → 21 Sep), whatever session
        // still carries a line: none at all, or one he moved far ahead.
        var moved = covered
        moved.standsUntil = [:]
        XCTAssertEqual(name("2026-09-16", "2026-09-17", moved).key, "away|2026-09-09")
        moved.standsUntil = ["away|2026-09-09": "2026-10-05"]
        XCTAssertEqual(name("2026-10-01", "2026-10-01", moved).key, "away|2026-09-09|back2026-10-01")
        XCTAssertFalse(name("2026-10-01", "2026-10-01", moved).offered)
        // And his Undo always wins over all of this: taken back → only offered, whenever he trains.
        covered.tookBack = ["away|2026-09-09"]; covered.standsUntil["away|2026-09-09"] = "2026-09-16"
        let again = name("2026-10-01", "2026-10-01", covered)
        XCTAssertEqual(again.key, "away|2026-09-09|again1")
        XCTAssertTrue(again.offered)
    }

    /* Fix round 5: a session marked late inside the days away renames the gap; his Undo of the older name still holds. */
    func testAnUndoHoldsWhenTheGapGetsAnotherName() {
        func name(_ last: String, _ today: String, _ f: BackFacts253) -> (key: String, offered: Bool) {
            BackPlan253.awayName(Return253(lastBefore: last, firstBack: nil, gapDays: 5, gapTo: PlanView.addDays(today, -1)), f, today: today)
        }
        // Lighter days made 16 Sep for "away since 9 Sep", taken back; then 10 Sep is marked done late.
        var f = BackFacts253()
        f.applied = ["away|2026-09-09"]; f.madeOn = ["away|2026-09-09": "2026-09-16"]
        f.tookBack = ["away|2026-09-09"]; f.standsUntil = [:]
        let renamed = name("2026-09-10", "2026-09-16", f)
        XCTAssertEqual(renamed.key, "away|2026-09-10")
        XCTAssertTrue(renamed.offered, "made by itself again after his Undo, under the gap's new name")
        // Not taken back and still standing: nothing more is due for the renamed gap.
        f.tookBack = []; f.standsUntil = ["away|2026-09-09": "2026-09-20"]
        XCTAssertEqual(name("2026-09-10", "2026-09-17", f).key, "away|2026-09-09")
        // One session back on 23 Sep, the set of the return before made the day after and still standing,
        // then away again: the new days away are their own, not the older set's.
        var before = BackFacts253()
        before.applied = ["away|2026-09-09"]; before.madeOn = ["away|2026-09-09": "2026-09-24"]; before.standsUntil = ["away|2026-09-09": "2026-10-01"]
        XCTAssertEqual(name("2026-09-23", "2026-09-28", before).key, "away|2026-09-23")
        XCTAssertFalse(name("2026-09-23", "2026-09-28", before).offered)
        // A set of an older gap altogether (made before this gap began) has no say.
        var old = BackFacts253()
        old.applied = ["away|2026-08-01"]; old.madeOn = ["away|2026-08-01": "2026-08-08"]; old.tookBack = ["away|2026-08-01"]
        let fresh = name("2026-09-10", "2026-09-16", old)
        XCTAssertEqual(fresh.key, "away|2026-09-10"); XCTAssertFalse(fresh.offered)
    }

    /* Fix round 5: made the same day, his own "again" set is the newest, not the "back" set it followed. */
    func testOnTheSameDayAgainIsNewerThanBack() {
        var f = BackFacts253()
        let back = "away|2026-09-09|back2026-10-01", again = "away|2026-09-09|again2"
        f.applied = ["away|2026-09-09", back, again]
        f.madeOn = ["away|2026-09-09": "2026-09-15", back: "2026-10-01", again: "2026-10-01"]
        f.tookBack = ["away|2026-09-09", back, again]          // Undo, his tap, Undo again — all on 1 Oct
        f.standsUntil = ["away|2026-09-09": "2026-09-21"]
        let r = Return253(lastBefore: "2026-09-09", firstBack: "2026-10-01", gapDays: 21, gapTo: "2026-09-30")
        let next = BackPlan253.awayName(r, f, today: "2026-10-01")
        XCTAssertEqual(next.key, "away|2026-09-09|again3")
        XCTAssertTrue(next.offered)
        // While the "again" set stands, it is the one that counts: nothing is due.
        f.tookBack = ["away|2026-09-09", back]; f.standsUntil[again] = "2026-10-10"
        XCTAssertEqual(BackPlan253.awayName(r, f, today: "2026-10-02").key, again)
    }
}
