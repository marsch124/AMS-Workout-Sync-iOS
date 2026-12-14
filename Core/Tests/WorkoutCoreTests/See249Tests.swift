import XCTest
@testable import WorkoutCore

/* 2.49, lane "see": what I did · Undo, what happens next, the week pace, the pause on a tap, since yesterday, the Sunday pair. Invented values only. */
final class See249Tests: XCTestCase {
    private let today = "2026-09-16"   // a Wednesday
    private func t(_ s: Double) -> Date { Date(timeIntervalSince1970: 1_789_000_000 + s) }

    // MARK: 9 — what I did · Undo

    func testActionWordsAndUndoPerAction() {
        let open = TodayActions.SessionNow(day: today, done: false, missed: false)
        let done = TodayActions.SessionNow(day: today, done: true, missed: false)

        let d = TodayAction(day: today, kind: .done, subject: "a", name: TodayActions.name(day: "2026-09-15", sport: "Run"), minutes: 45, plain: true)
        XCTAssertEqual(TodayActions.sentence(d, canUndo: TodayActions.canUndo(d, session: done)), "Marked done: Tue run, 45m \u{00B7} Undo")
        XCTAssertFalse(TodayActions.canUndo(d, session: open), "taken back since: nothing to undo")

        let m = TodayAction(day: today, kind: .moved, subject: "b", name: "Thu swim", fromDay: "2026-09-17", toDay: "2026-09-18")
        XCTAssertEqual(TodayActions.sentence(m, canUndo: true), "Moved Thu swim to Fri \u{00B7} Undo")
        XCTAssertTrue(TodayActions.canUndo(m, session: .init(day: "2026-09-18", done: false, missed: false)))
        XCTAssertFalse(TodayActions.canUndo(m, session: .init(day: "2026-09-19", done: false, missed: false)), "moved again since")
        XCTAssertFalse(TodayActions.canUndo(m, session: .init(day: "2026-09-18", done: true, missed: false)), "done since")

        let s = TodayAction(day: today, kind: .swapped, subject: "b", name: "Thu swim", fromDay: "2026-09-17", toDay: "2026-09-18",
                            otherKey: "c", otherName: "Fri run")
        XCTAssertEqual(TodayActions.what(s), "Swapped Thu swim with Fri run")
        XCTAssertTrue(TodayActions.canUndo(s, session: .init(day: "2026-09-18", done: false, missed: false),
                                           other: .init(day: "2026-09-17", done: false, missed: false)))
        XCTAssertFalse(TodayActions.canUndo(s, session: .init(day: "2026-09-18", done: false, missed: false), other: nil))

        let k = TodayAction(day: today, kind: .took, subject: "card", detail: "Thu run: 40 \u{2192} 30 min, easy")
        XCTAssertEqual(TodayActions.sentence(k, canUndo: true), "Changed your plan: Thu run: 40 \u{2192} 30 min, easy \u{00B7} Undo")
        XCTAssertTrue(TodayActions.canUndo(k, session: nil, cardUndoable: true))
        XCTAssertFalse(TodayActions.canUndo(k, session: nil, cardUndoable: false))

        // No real undo exists for these three: the line never offers one, and says where to change it.
        let missed = TodayAction(day: today, kind: .missed, subject: "a", name: "Tue run")
        let kept = TodayAction(day: today, kind: .kept, subject: "card")
        let notDone = TodayAction(day: today, kind: .notDone, subject: "a", name: "Tue run")
        for a in [missed, kept, notDone] {
            XCTAssertFalse(TodayActions.hasUndo(a.kind))
            XCTAssertFalse(TodayActions.canUndo(a, session: done, cardUndoable: true))
            XCTAssertFalse(TodayActions.sentence(a, canUndo: false).hasSuffix("Undo"))
        }
        XCTAssertEqual(TodayActions.sentence(kept, canUndo: false),
                       "You kept your plan \u{00B7} the card is closed; it is listed in Settings \u{203A} Suggestions")
        XCTAssertEqual(TodayActions.sentence(missed, canUndo: false),
                       "Marked missed: Tue run \u{00B7} to change it, open the session and tap \u{201C}Log it after all\u{201D}")
        XCTAssertEqual(TodayActions.sentence(notDone, canUndo: false), "Marked not done: Tue run \u{00B7} to mark it done again, open the session")
        let keptNext = TodayAction(day: today, kind: .kept, subject: "tuning", detail: TodayActions.nextWeekDetail)
        XCTAssertEqual(TodayActions.sentence(keptNext, canUndo: false), "You kept next week as planned \u{00B7} the card is closed")
    }

    func testOneLinePerSessionAndTodayOnly() {
        var list: [TodayAction] = []
        list = TodayActions.recorded(TodayAction(day: "2026-09-15", kind: .missed, subject: "old", name: "Tue swim", at: t(0)), in: list, today: "2026-09-15")
        list = TodayActions.recorded(TodayAction(day: today, kind: .done, subject: "a", name: "Wed run", minutes: 40, at: t(10)), in: list, today: today)
        XCTAssertEqual(list.map(\.subject), ["a"], "yesterday's line is gone")
        list = TodayActions.recorded(TodayAction(day: today, kind: .kept, subject: "card", at: t(20)), in: list, today: today)
        list = TodayActions.recorded(TodayAction(day: today, kind: .notDone, subject: "a", name: "Wed run", at: t(30)), in: list, today: today)
        XCTAssertEqual(TodayActions.shown(list, today: today).map(\.kind), [.notDone, .kept], "newest first; the newer line replaced Done")
        XCTAssertEqual(TodayActions.line(forSession: "a", in: list, today: today)?.kind, .notDone)
        XCTAssertNil(TodayActions.line(forSession: "a", in: list, today: "2026-09-17"), "nothing after midnight")
        XCTAssertTrue(TodayActions.removed(list[0].id, from: list).count == 1)
    }

    // MARK: 11 — what happens next

    func testNextSentencesFollowTheRules() {
        XCTAssertEqual(TodayNext.card(closesOn: today, today: today),
                       "Next: the card closes tonight if you do not answer; your plan then stays as it is.")
        XCTAssertEqual(TodayNext.card(closesOn: "2026-09-18", today: today),
                       "Next: the card closes on Fri night if you do not answer; your plan then stays as it is.")
        // Seven days in the list; on the eighth day after its own it is gone.
        XCTAssertEqual(TodayNext.earlier(oldestDay: "2026-09-10"),
                       "Next: open each one and tap Done if you did it, Missed if not; left alone, the oldest leaves this list on Fri 18 Sep.")
        XCTAssertTrue(TodayNext.weekBehind(today: today).hasSuffix("a new week starts on Mon 21 Sep."))
        XCTAssertTrue(TodayNext.paused(since: "2026-09-14").contains("paused since Mon 14 Sep"))
        XCTAssertTrue(TodayNext.sundayCard(monday: "2026-09-21").contains("on Mon 21 Sep at 08:00"))
        for line in [TodayNext.changed, TodayNext.nextWeekOffers(monday: "2026-09-21"), TodayNext.weekBehind(today: today)] {
            XCTAssertTrue(line.hasPrefix("Next: ") && line.hasSuffix("."))
        }
    }

    // MARK: 12 — the week pace

    /* 07:00 on Wednesday: Monday's hour is done, Tuesday's 30 minutes are not recorded, today's hour is still open. */
    func testTodaysOpenSessionIsNotOwedInTheMorning() {
        let week = [WeekPace.Session(day: "2026-09-14", seconds: 3600, settled: true),
                    WeekPace.Session(day: "2026-09-15", seconds: 1800, settled: false),
                    WeekPace.Session(day: today, seconds: 3600, settled: false),
                    WeekPace.Session(day: "2026-09-17", seconds: 2700, settled: false)]
        let morning = WeekPace.due(week, today: today)
        XCTAssertEqual(morning.due, 5400)
        XCTAssertEqual(morning.openToday, 3600)
        XCTAssertEqual(WeekPace.words(done: 5400, dueByToday: morning.due), "on track", "Tuesday done too: nothing owed yet")
        XCTAssertEqual(WeekPace.todayWords(openToday: morning.openToday), "1h planned today")
        XCTAssertEqual(WeekPace.words(done: 3600, dueByToday: morning.due), "30m less than planned", "only Tuesday's 30 minutes, never today's hour")
        XCTAssertTrue(WeekPace.isBehind(done: 3600, dueByToday: morning.due))
        XCTAssertFalse(WeekPace.isBehind(done: 5400, dueByToday: morning.due))
    }

    func testTodaysSessionCountsOnceRecordedAndFromTomorrow() {
        var week = [WeekPace.Session(day: "2026-09-14", seconds: 3600, settled: true),
                    WeekPace.Session(day: today, seconds: 3600, settled: true)]
        let done = WeekPace.due(week, today: today)
        XCTAssertEqual(done.due, 7200)
        XCTAssertEqual(done.openToday, 0)
        XCTAssertNil(WeekPace.todayWords(openToday: done.openToday))
        XCTAssertEqual(WeekPace.words(done: 7200, dueByToday: done.due), "on track")
        // Marked missed today: it is owed (and not done), so the card may say behind.
        XCTAssertEqual(WeekPace.words(done: 3600, dueByToday: done.due), "1h less than planned")
        // Left open: owed from tomorrow.
        week[1].settled = false
        XCTAssertEqual(WeekPace.due(week, today: today).due, 3600)
        XCTAssertEqual(WeekPace.due(week, today: "2026-09-17").due, 7200)
        // 2.48 stays: rest days of an illness are never owed.
        XCTAssertEqual(WeekPace.due(week, today: "2026-09-17", restDays: [today]).due, 3600)
    }

    // MARK: 13 — the pause

    /* A suggestions file as 2.48 wrote it after the Stop sign page was merely opened: it still reads as paused, and ends the old way. */
    func testAnOldPauseStillReadsAndEndsTheOldWay() throws {
        let old = #"{"entries":[],"format":1,"health":{"stillNotRight":[],"stopSignSince":"2026-09-14"},"hurtAsked":{},"hurtDays":[],"illStamp":{"at":0},"settings":{},"stopStamp":{"at":777000000}}"#
        var keep = try SuggestionKeep.decoded(Data(old.utf8))
        func step(_ k: SuggestionKeep) -> RBLadderState {
            RuleBook.ladderStep(RuleBookInput(sessions: [], weeks: [], planStart: today, weekCaps: [:], today: today,
                                              health: k.health, settings: k.settings))
        }
        XCTAssertEqual(step(keep).step, .paused)
        XCTAssertEqual(step(keep).from, "2026-09-14")
        XCTAssertTrue(PauseShare.stopOn(keep.pause.health))
        XCTAssertEqual(TodayNext.whilePaused(since: step(keep).from, today: today).count, 2, "not the day it began: no 'take it back today'")
        XCTAssertEqual(TodayNext.whilePaused(since: today, today: today).count, 3)
        // "A doctor has seen me" ends it, as before.
        let was = keep.pause
        keep.health.doctorSeenOn = today
        keep.stampPause(from: was, now: t(0))
        XCTAssertEqual(step(keep).step, .none)
        XCTAssertNotNil(keep.pause.stop.lifts, "the all clear names the pause it ended, so the other devices follow")
    }

    /* The file shared between devices keeps its format: the same four keys, format 1. */
    func testThePauseFileKeepsItsFormat() throws {
        var keep = SuggestionKeep()
        let was = keep.pause
        keep.health.stopSignSince = today   // what the new button writes: the same field as before
        keep.stampPause(from: was, now: t(0))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: keep.pause.encoded()) as? [String: Any])
        XCTAssertEqual(Set(json.keys), ["format", "health", "ill", "stop"])
        XCTAssertEqual(json["format"] as? Int, 1)
        XCTAssertEqual(try PauseShare.decoded(keep.pause.encoded()), keep.pause)
        XCTAssertEqual(TodayNext.beforePause.count, 3)
        XCTAssertTrue(TodayNext.beforePause[0].hasPrefix("Opening this page changes nothing"))
    }

    // MARK: 14 — since yesterday

    private func card(_ day: String, _ answer: RBAnswer?, closes: String? = nil) -> SuggestionEntry {
        SuggestionEntry(record: SuggestionRecord(day: day, trigger: .t1, step: 1, key: "k" + day, headline: "Thu run: 40 \u{2192} 30 min, easy",
                                                 why: "Why: a test.", choices: [[]], tried: [], sessions: [], closesOn: closes ?? day,
                                                 answer: answer, answeredOn: answer == nil ? nil : (closes ?? day)))
    }

    func testSinceYesterdayLinesFromInventedInputs() {
        let since = t(0)                       // he last looked on Tuesday evening
        var input = SinceYesterday.Inputs()
        input.ticks = [.init(key: "a", name: "Tue run", minutes: 45, from: "garmin:123", at: t(3600)),
                       .init(key: "b", name: "Tue strength", minutes: 30, from: "workouts", at: t(-60)),     // before he looked
                       .init(key: "c", name: "Wed mobility", minutes: 15, from: "morning", at: t(7200))]
        input.cards = [card("2026-09-15", .closedUnanswered), card("2026-09-14", .keptPlan), card("2026-09-10", .closedUnanswered)]
        input.changes = [PlanChange(id: "x", at: t(-500), kind: "edit", key: "s", title: "Fri swim", before: "45 min", after: "30 min", why: "", undo: nil),
                         PlanChange(id: "y", at: t(100), kind: "edit", key: "s2", title: "Sat bike", before: "2h", after: "1h 30m", why: "", undo: nil)]
        input.arrived = ["x": t(5000)]         // y was made on this device: never listed
        input.checkins = [t(-9000), t(900)]
        let lines = SinceYesterday.lines(input, since: since, sinceDay: "2026-09-15", today: today)
        XCTAssertEqual(lines.map(\.text), [
            "A suggestion closed without your answer, so your plan stayed as it was: Thu run: 40 \u{2192} 30 min, easy.",
            "Ticked from Magic Morning: Wed mobility, 15m.",
            "Your plan was changed on another device: Fri swim: 45 min \u{2192} 30 min.",
            "Ticked from Garmin: Tue run, 45m.",
            "The Coach wrote your Sunday check-in; it is in Coach."
        ], "newest first; nothing from before he last looked")
        XCTAssertNil(SinceYesterday.shown(lines).more)
        XCTAssertEqual(SinceYesterday.title(sinceDay: "2026-09-15", today: today), "Since yesterday")
        XCTAssertEqual(SinceYesterday.title(sinceDay: "2026-09-12", today: today), "Since Sat 12 Sep")
        // Nothing to list: no card.
        XCTAssertTrue(SinceYesterday.lines(SinceYesterday.Inputs(), since: since, sinceDay: "2026-09-15", today: today).isEmpty)
    }

    func testSinceYesterdayShowsSixThenTheRest() {
        var input = SinceYesterday.Inputs()
        input.ticks = (0..<9).map { .init(key: "k\($0)", name: "Tue run", minutes: 30, from: "garmin", at: t(Double($0 + 1))) }
        let lines = SinceYesterday.lines(input, since: t(0), sinceDay: "2026-09-15", today: today)
        let shown = SinceYesterday.shown(lines)
        XCTAssertEqual(shown.lines.count, 6)
        XCTAssertEqual(shown.more, "and 3 more")
        XCTAssertEqual(shown.lines.first?.id, "tick|k8", "newest first")
    }

    /* The way back moves on by the calendar: a step that ended since he last looked is said; his own "I'm ill" tap is not. */
    func testSinceYesterdaySaysAStepOfTheWayBackThatEnded() {
        // Fever from the 1st, symptom-free on the 8th: rest to the 10th, two easy days (11th, 12th), week 1 back from the 13th.
        let health = RBHealthTaps(illSince: "2026-09-01", illness: .belowNeck, symptomFreeSince: "2026-09-08")
        let lines = SinceYesterday.stepLines(health: health, settings: RuleBookSettings(), after: "2026-09-10", through: "2026-09-11")
        XCTAssertEqual(lines.map(\.text), ["The way back: \u{201C}Rest\u{201D} ended and \u{201C}Two easy days\u{201D} began on Fri 11 Sep."])
        XCTAssertTrue(SinceYesterday.stepLines(health: health, settings: RuleBookSettings(), after: "2026-09-08", through: "2026-09-09").isEmpty,
                      "still resting: nothing moved")
        // Ill since today (his own tap): nothing "by itself".
        let fresh = RBHealthTaps(illSince: today, illness: .belowNeck)
        XCTAssertTrue(SinceYesterday.stepLines(health: fresh, settings: RuleBookSettings(), after: "2026-09-15", through: today).isEmpty)
    }

    func testArrivedChangesAreThoseThisDeviceDidNotHold() {
        let a = PlanChange(id: "a", at: t(0), kind: "edit", key: "s", title: "x", before: "", after: "", why: "", undo: nil)
        let b = PlanChange(id: "b", at: t(1), kind: "edit", key: "s", title: "x", before: "", after: "", why: "", undo: nil)
        XCTAssertEqual(SinceYesterday.arrivedIDs(local: [a], joined: [a, b]), ["b"])
        XCTAssertEqual(SinceYesterday.arrivedIDs(local: [a, b], joined: [a, b]), [])
    }

    // MARK: 15 — the Sunday pair

    func testTheSundayPairAfterOneIsApplied() {
        // Both open: both show, nothing said about the other.
        let both = NextWeekPair.judge(rules: .open, coach: .open, coachFits: true)
        XCTAssertTrue(both.rules && both.coach && both.coachMayApply)
        XCTAssertNil(both.rulesLine); XCTAssertNil(both.coachLine)

        // He applied the Coach's card: the rules' offer is withdrawn, with its line.
        let coachFirst = NextWeekPair.judge(rules: .open, coach: .applied, coachFits: false)
        XCTAssertFalse(coachFirst.rules)
        XCTAssertEqual(coachFirst.rulesLine, "Withdrawn: you changed next week with the Coach.")
        XCTAssertTrue(coachFirst.coach)
        XCTAssertEqual(NextWeekPair.judge(rules: .stays, coach: .applied, coachFits: false).rulesLine, NextWeekPair.withdrawn,
                       "\u{201C}stays as planned\u{201D} would no longer be true")
        // He undid it in Coach: the rules' offer is back.
        XCTAssertTrue(NextWeekPair.judge(rules: .open, coach: .closed, coachFits: false).rules)
        XCTAssertFalse(NextWeekPair.judge(rules: .open, coach: .closed, coachFits: false).coach)

        // He took the rules' offer: the Coach's card is judged again against the changed plan.
        let fits = NextWeekPair.judge(rules: .taken, coach: .open, coachFits: true)
        XCTAssertEqual(fits.coachLine, "You took \u{201C}Next week, tuned\u{201D}. This card was checked against the changed plan and still fits.")
        XCTAssertTrue(fits.coachMayApply)
        let not = NextWeekPair.judge(rules: .taken, coach: .open, coachFits: false)
        XCTAssertEqual(not.coachLine, "No longer fits: you changed next week with \u{201C}Next week, tuned\u{201D}.")
        XCTAssertFalse(not.coachMayApply)

        // Sunday and Monday only.
        XCTAssertEqual(NextWeekPair.monday(today: "2026-09-20"), "2026-09-21")
        XCTAssertEqual(NextWeekPair.monday(today: "2026-09-21"), "2026-09-21")
        XCTAssertNil(NextWeekPair.monday(today: today))
    }

    // MARK: 4-logic finding 8 — the move log after an Undo of his own day change

    /* The app now writes the move with the change's own moment; then the Undo takes it out of the move log. */
    func testUndoOfHisOwnDayChangeLeavesNoMove() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/plan", withExtension: "xlsx"))
        var book = try PlanImport.read(try Data(contentsOf: url), fileName: "plan.xlsx", today: today, now: t(0)).book
        let w = try XCTUnwrap(book.sessions.first { $0.dayKey > today && $0.discipline.id != "rest" && !$0.logged })
        var draft = try XCTUnwrap(book.draft(of: w.key))
        draft.dayKey = PlanView.addDays(w.dayKey, 1)
        let change = try XCTUnwrap(try book.change(w.key, to: draft, now: t(10)))
        // What Store.changeSession does since 2.49 (before: a second "now", which never matched).
        book.moves[w.key] = MoveRecord(from: w.dayKey, to: draft.dayKey, disciplineId: w.discipline.id, at: change.at)
        try book.undo(change.id, now: t(20))
        XCTAssertNil(book.moves[w.key])
        XCTAssertEqual(book.session(w.key)?.dayKey, w.dayKey)
    }

    /* Second reviewer, 2.49: Undo removes the whole log, so it is only for a one-tap Done that still holds just that. */
    func testUndoOfDoneNeverWipesTypedFigures() {
        let tap = TodayAction(day: "2026-09-15", kind: .done, subject: "a", name: "Tue run", minutes: 45, plain: true)
        XCTAssertTrue(TodayActions.canUndo(tap, session: .init(day: "2026-09-15", done: true, missed: false, minutes: 45)))
        XCTAssertFalse(TodayActions.canUndo(tap, session: .init(day: "2026-09-15", done: true, missed: false, minutes: 52)), "he corrected the time")
        XCTAssertFalse(TodayActions.canUndo(tap, session: .init(day: "2026-09-15", done: true, missed: false, minutes: 45, more: true)), "he added pulse or distance")
        let form = TodayAction(day: "2026-09-15", kind: .done, subject: "a", name: "Tue run", minutes: 52)
        XCTAssertFalse(TodayActions.canUndo(form, session: .init(day: "2026-09-15", done: true, missed: false, minutes: 52)), "logged with details")
        XCTAssertEqual(TodayActions.instead(form, canUndo: false), "to take it back, open the session and tap \u{201C}Not done after all\u{201D}")
    }

    /* "The illness is back" on one device beats an older "feel well" from the other. */
    func testIllnessBackBeatsAnOlderFeelWell() {
        var a = PauseShare(), b = PauseShare()
        a.health.illSince = "2026-12-01"; a.health.illBack = ["2026-12-12"]; a.ill = PauseStamp(at: Date(timeIntervalSince1970: 1000))
        b.health.illSince = "2026-12-01"; b.health.symptomFreeSince = "2026-12-05"; b.ill = PauseStamp(at: Date(timeIntervalSince1970: 2000))
        for j in [PauseShare.join(a, b), PauseShare.join(b, a)] {
            XCTAssertNil(j.health.symptomFreeSince)
            XCTAssertEqual(j.health.illBack, ["2026-12-12"])
        }
    }
}
