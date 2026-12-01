import XCTest
@testable import WorkoutCore

/* 2.33: the Done sessions table — every done session and extra, newest first, with where a tick came from. Test workbook + invented values only. */
final class DoneTable233Tests: XCTestCase {
    func testDoneSessionsAndExtrasNewestFirstWithTheirSource() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/plan", withExtension: "xlsx"))
        var book = try PlanImport.read(try Data(contentsOf: url), fileName: "plan.xlsx", today: "2026-09-16").book
        let open = book.sessions.filter { $0.discipline.id != "rest" && !$0.loggedInSheet }
        let a = try XCTUnwrap(open.first), b = try XCTUnwrap(open.dropFirst().first)
        var e1 = LogEntry(); e1.actualDuration = "35"; e1.rpe = "7"; e1.avgHr = "142"; e1.notes = "Felt strong"; e1.tickedFrom = "workouts"
        _ = try book.apply(QueuedEntry(workout: a, entry: e1))
        var e2 = LogEntry(); e2.actualDuration = "20"
        _ = try book.apply(QueuedEntry(workout: b, entry: e2))
        let extra = ExtraSummary(id: "x1", dayKey: "2099-01-01", activity: "run", label: "Run", what: "Run to pool",
                                 minutes: 20, isTraining: true, pending: false, distance: "3,5", notes: " easy ")
        let rows = DoneTable.rows(PlanView(plan: book.sessions, mapping: book.mapping, extras: [extra]))
        XCTAssertEqual(rows.first?.extraId, "x1", "newest day first")
        XCTAssertEqual(rows.first?.distance, "3,5 km")
        XCTAssertEqual(rows.first?.notes, "easy")
        let ra = try XCTUnwrap(rows.first { $0.sessionKey == a.key })
        XCTAssertEqual(ra.from, "Workout Companion")
        XCTAssertEqual(ra.effort, "7"); XCTAssertEqual(ra.pulse, "142")
        XCTAssertEqual(rows.first { $0.sessionKey == b.key }?.from, "", "logged by hand: no source")
        XCTAssertEqual(DoneTable.fromWord("garmin:12"), "Garmin")
        XCTAssertEqual(DoneTable.fromWord("morning"), "Magic Morning")
    }
}
