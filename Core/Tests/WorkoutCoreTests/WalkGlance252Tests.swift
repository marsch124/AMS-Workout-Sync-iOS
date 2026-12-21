import XCTest
@testable import WorkoutCore

/* 2.52: the Training tile for AMS Walk Through's Board. All sessions and minutes invented. */
final class WalkGlance252Tests: XCTestCase {
    private func brief(_ key: String, _ day: String, _ sport: String, _ label: String, _ minutes: Double?,
                       title: String = "", done: Bool = false) -> SessionBrief {
        SessionBrief(key: key, dayKey: day, sportID: sport, sportLabel: label, title: title,
                     plannedSeconds: minutes.map { $0 * 60 }, done: done, missed: false)
    }

    private func note(_ briefs: [SessionBrief]) -> TodayNote {
        TodayNoteMaker.make(briefs: briefs, today: "2026-12-01", canLog: true, planReady: true,
                            weekDoneSeconds: 40 * 60, weekPlannedSeconds: 215 * 60, now: Date(timeIntervalSince1970: 0))
    }

    func testTileForToDoDoneAndRestDays() throws {
        let tomorrow = brief("t", "2026-12-02", "bike", "Bike", 60)
        let minutes = ["2026-11-25": 30.0, "2026-11-30": 44.6, "2026-12-01": 38, "2026-11-20": 99]

        // To do, the feel question waiting.
        let todo = WalkGlanceMaker.make(note: note([brief("a", "2026-12-01", "run", "Run", 35, title: "Easy run, zone 2"), tomorrow]),
                                        minutesByDay: minutes, feelWaits: true, now: Date(timeIntervalSince1970: 0))
        XCTAssertEqual(todo.tile, "training")
        XCTAssertEqual(todo.figure, "Run 35 min")
        XCTAssertEqual(todo.line, "Easy run, zone 2")
        XCTAssertFalse(todo.doneToday)
        XCTAssertTrue(todo.needsYou)
        XCTAssertEqual(todo.week, [30, 0, 0, 0, 0, 45, 38], "seven days, oldest first, today last")
        XCTAssertEqual(todo.change, "\u{2212}7 min", "today 38 against yesterday 45")
        XCTAssertEqual(todo.trend, "down")
        XCTAssertEqual(todo.details, ["Today: Run 35 min, to do", "Tomorrow: Bike, 1 h",
                                      "This week: 40 min done of 3 h 35 min planned", "How do you feel? Not answered yet"])
        XCTAssertEqual(todo.day, "2026-12-01")

        // Done: the step ticks itself.
        let done = WalkGlanceMaker.make(note: note([brief("a", "2026-12-01", "run", "Run", 35, done: true)]),
                                        minutesByDay: minutes, feelWaits: false)
        XCTAssertTrue(done.doneToday)
        XCTAssertEqual(done.line, "Done · 38 min")
        XCTAssertFalse(done.needsYou)

        // Rest day: counts as done, line says tomorrow; nothing trained → no change.
        let rest = WalkGlanceMaker.make(note: note([brief("r", "2026-12-01", "rest", "Rest", nil), tomorrow]),
                                        minutesByDay: [:], feelWaits: false)
        XCTAssertEqual(rest.figure, "Rest day")
        XCTAssertEqual(rest.line, "Tomorrow: Bike, 1 h")
        XCTAssertTrue(rest.doneToday)
        XCTAssertNil(rest.change)
        let morning = WalkGlanceMaker.make(note: note([brief("r", "2026-12-01", "rest", "Rest", nil)]),
                                           minutesByDay: ["2026-11-30": 45], feelWaits: false)
        XCTAssertNil(morning.change, "nothing trained yet today: no drop against yesterday")
        XCTAssertNil(morning.trend)

        let json = String(decoding: try XCTUnwrap(WalkGlanceMaker.encoded(rest)), as: UTF8.self)
        XCTAssertTrue(json.contains("\"tile\":\"training\""))
        XCTAssertFalse(json.contains("change"), "unknown change is left out")
        var later = rest; later.updated = "2030-01-01T00:00:00Z"
        XCTAssertTrue(WalkGlanceMaker.sameContent(rest, later))
    }
}
