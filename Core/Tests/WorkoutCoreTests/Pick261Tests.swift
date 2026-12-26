import XCTest
@testable import WorkoutCore

/* 2.61: Undo of Missed (rules, plan, two devices), the done card's words. Invented data only. */
final class Pick261Tests: XCTestCase {
    private let t1 = Date(timeIntervalSince1970: 1_789_000_000)
    private let t2 = Date(timeIntervalSince1970: 1_789_000_600)
    private let t3 = Date(timeIntervalSince1970: 1_789_001_200)

    private func fixture() throws -> (PlanBook, String) {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/plan", withExtension: "xlsx"))
        let book = try PlanImport.read(try Data(contentsOf: url), fileName: "plan.xlsx", today: "2026-09-16", now: t1).book
        let key = try XCTUnwrap(book.sessions.first {
            $0.discipline.id != "rest" && !$0.loggedInSheet && !$0.missed && (Plan.plannedSeconds($0, book.mapping) ?? 0) > 0
        }).key
        return (book, key)
    }

    private func entry(_ change: (inout LogEntry) -> Void) -> LogEntry { var e = LogEntry(); change(&e); return e }
    private func apply(_ e: LogEntry, _ key: String, _ book: inout PlanBook, _ t: Date) throws -> Applied {
        let old = book
        let how = try book.apply(QueuedEntry(workout: try XCTUnwrap(book.session(key)), entry: e, now: t), now: t)
        book = book.stamped(after: old, now: t.addingTimeInterval(0.007))   // every save of the app goes through this
        return how
    }

    func testUndoOfMissedLeavesTheSessionAsItWas() throws {
        var (book, key) = try fixture()
        let before = try XCTUnwrap(book.session(key))
        XCTAssertEqual(try apply(entry { $0.missed = true }, key, &book, t2), .written)
        XCTAssertTrue(try XCTUnwrap(book.session(key)).missed)
        XCTAssertEqual(try apply(entry { $0.notMissed = true }, key, &book, t3), .written)
        let after = try XCTUnwrap(book.session(key))
        XCTAssertEqual(after, before, "something of the mark stayed behind")
        XCTAssertTrue(NeighbourRules.openForATick(after), "the watch may mark it again")
        XCTAssertTrue(GarminMark.open(after, everLogged: book.everLogged(key), waiting: false, today: "2026-12-31", oldest: "2026-01-01"),
                      "after Undo the watch may never mark it")
        XCTAssertEqual(try apply(entry { $0.notMissed = true }, key, &book, t3), .dropped, "not missed: nothing to undo")
    }

    func testASessionHeHadTakenBackStaysClosedToTheWatch() throws {
        var (book, key) = try fixture()
        _ = try apply(entry { $0.missed = true }, key, &book, t2)
        _ = try apply(entry { $0.notMissed = true; $0.notDone = true }, key, &book, t3)
        let after = try XCTUnwrap(book.session(key))
        XCTAssertFalse(after.logged || after.missed)
        XCTAssertFalse(NeighbourRules.openForATick(after))
    }

    func testANoteNeverReadsAsALog() {
        let out = Plan.unmissed(["done": ResultValue(text: "Missed", number: nil, date: nil),
                                 "notes": ResultValue(text: "Knee", number: nil, date: nil)], closed: false)
        XCTAssertEqual(out["notes"]?.text, "Knee")
        XCTAssertNil(out["done"])
        XCTAssertFalse(Plan.isLogged(out))
    }

    func testTheUndoWinsOnTheOtherDeviceEitherWayRound() throws {
        var (mine, key) = try fixture()
        _ = try apply(entry { $0.missed = true }, key, &mine, t2)
        let theirs = mine                                    // the other device has the Missed
        _ = try apply(entry { $0.notMissed = true }, key, &mine, t3)
        for joined in [try BookMerge.merged(mine, theirs), try BookMerge.merged(theirs, mine)] {
            let w = try XCTUnwrap(joined.session(key))
            XCTAssertFalse(w.missed || w.logged, "the other device brought Missed back")
        }
    }

    /* Missed here; a log or a watch's mark on another device that had not heard of the Undo; then they meet, in every order. */
    func testAnUndoNeverWipesALogMadeElsewhere() throws {
        for tick in [false, true] {
            var (mine, key) = try fixture()
            var theirs = mine
            _ = try apply(entry { $0.missed = true }, key, &mine, t1.addingTimeInterval(60))
            let stale = mine
            _ = try apply(entry { $0.actualDuration = "45"; $0.avgHr = "141"; if tick { $0.tickedFrom = "garmin:917001" } }, key, &theirs, t2)
            _ = try apply(entry { $0.notMissed = true }, key, &mine, t3)
            for joined in [try BookMerge.merged(mine, theirs), try BookMerge.merged(theirs, mine)] {
                let w = try XCTUnwrap(joined.session(key))
                XCTAssertTrue(w.logged && !w.missed, "tick \(tick): the log is gone")
                XCTAssertEqual(w.results["avgHr"]?.text, "141")
                XCTAssertEqual(try BookMerge.merged(joined, mine).session(key), w, "joining again changed it")
                for third in [try BookMerge.merged(joined, stale), try BookMerge.merged(stale, joined)] {
                    XCTAssertTrue(try XCTUnwrap(third.session(key)).logged && !XCTUnwrap(third.session(key)).missed, "tick \(tick): an old copy brought Missed back")
                }
            }
        }
    }

    /* Undo, then the watch marks it here; a device that slept since the Missed comes back. */
    func testAnOldCopyOfMissedDoesNotBeatTheWatchAfterUndo() throws {
        var (mine, key) = try fixture()
        _ = try apply(entry { $0.missed = true }, key, &mine, t2)
        let asleep = mine
        _ = try apply(entry { $0.notMissed = true }, key, &mine, t3)
        _ = try apply(entry { $0.actualDuration = "45"; $0.tickedFrom = "garmin:917001" }, key, &mine, t3.addingTimeInterval(3600))
        for joined in [try BookMerge.merged(mine, asleep), try BookMerge.merged(asleep, mine)] {
            let w = try XCTUnwrap(joined.session(key))
            XCTAssertTrue(w.logged && !w.missed)
        }
        // But a Missed he sets later than the Undo still stands against a watch's mark.
        var later = asleep
        _ = try apply(entry { $0.notMissed = true }, key, &later, t3)
        _ = try apply(entry { $0.missed = true }, key, &later, t3.addingTimeInterval(60))
        XCTAssertTrue(try XCTUnwrap(BookMerge.merged(mine, later).session(key)).missed)
    }

    /* The same millisecond: the save adds no mark of its own, and the Undo is still known. */
    func testTheUndoSurvivesASaveInTheSameMoment() throws {
        var (book, key) = try fixture()
        _ = try apply(entry { $0.missed = true }, key, &book, t2)
        let old = book
        _ = try book.apply(QueuedEntry(workout: try XCTUnwrap(book.session(key)), entry: entry { $0.notMissed = true }, now: t3), now: t3)
        XCTAssertFalse(book.stamped(after: old, now: t3).everLogged(key))
        XCTAssertFalse(book.stamped(after: old, now: t1).everLogged(key), "a clock that is behind")
        XCTAssertTrue(old.everLogged(key), "a Missed counts as logged")
    }

    /* Three copies: the old Missed, the Undo, and a watch's mark later than both. However they meet, Missed never returns. */
    func testThreeCopiesInEveryOrder() throws {
        var (plain, key) = try fixture()
        var missed = plain
        _ = try apply(entry { $0.missed = true }, key, &missed, t1.addingTimeInterval(60))
        var undone = missed
        _ = try apply(entry { $0.notMissed = true }, key, &undone, t2)
        _ = try apply(entry { $0.actualDuration = "45"; $0.tickedFrom = "garmin:917001" }, key, &plain, t3)
        let c = [missed, undone, plain]
        for o in [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]] {
            let first = try BookMerge.merged(c[o[0]], c[o[1]])
            let all = try BookMerge.merged(first, c[o[2]])
            XCTAssertFalse(try XCTUnwrap(all.session(key)).missed, "order \(o): Missed is back")
            XCTAssertEqual(try BookMerge.merged(all, c[o[2]]).session(key), all.session(key), "order \(o): it does not settle")
        }
    }

    func testUndoOfMissedBringsTheMovedLineBack() {
        let day = "2026-09-16"
        let moved = TodayAction(day: day, kind: .moved, subject: "run", name: "Wed run", fromDay: day, toDay: "2026-09-18")
        let list = TodayActions.recorded(moved, in: [], today: day)
        let missed = TodayAction(day: day, kind: .missed, subject: "run", name: "Fri run")
        let after = TodayActions.recorded(missed, in: list, today: day)
        XCTAssertEqual(after.map(\.kind), [.missed])
        XCTAssertEqual(TodayActions.removed(missed.id, from: after), [moved])
    }

    func testMissedHasAnUndoWhileItIsMissed() {
        let a = TodayAction(day: "2026-09-16", kind: .missed, subject: "run", name: "Wed run")
        XCTAssertTrue(TodayActions.canUndo(a, session: .init(day: "2026-09-16", done: false, missed: true)))
        XCTAssertFalse(TodayActions.canUndo(a, session: .init(day: "2026-09-16", done: true, missed: false)))
        XCTAssertFalse(TodayActions.canUndo(a, session: nil))
        XCTAssertEqual(TodayActions.sentence(a, canUndo: true), "Marked missed: Wed run \u{00B7} Undo")
    }

    func testAnUndoStillWaitingShowsAtOnce() throws {
        var (book, key) = try fixture()
        _ = try apply(entry { $0.missed = true }, key, &book, t2)
        let w = try XCTUnwrap(book.session(key))
        let shown = try XCTUnwrap(Sync.overlay([w], [QueuedEntry(workout: w, entry: entry { $0.notMissed = true }, now: t3)]).first)
        XCTAssertFalse(shown.missed || shown.logged)
    }

    func testTheDoneCardSaysOnlyWhatWasRecorded() {
        XCTAssertEqual(CardWords256.done(seconds: 2160, distance: "6.1 km", pulse: 138), "36m \u{00B7} 6.1 km \u{00B7} 138 bpm")
        XCTAssertEqual(CardWords256.done(seconds: 1800, distance: nil, pulse: 0), "30m")
        XCTAssertNil(CardWords256.done(seconds: nil, distance: "", pulse: 0))
    }
}
