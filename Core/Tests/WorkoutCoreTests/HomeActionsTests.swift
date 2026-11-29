import XCTest
@testable import WorkoutCore

/* 2.24: the Home Screen actions, made from the today note. All sessions invented. */
final class HomeActionsTests: XCTestCase {
    private func b(_ key: String, _ day: String, _ sport: String, _ label: String, _ minutes: Double?,
                   done: Bool = false, missed: Bool = false) -> SessionBrief {
        SessionBrief(key: key, dayKey: day, sportID: sport, sportLabel: label, title: "Easy \(key)",
                     plannedSeconds: minutes.map { $0 * 60 }, done: done, missed: missed)
    }

    private func note(_ briefs: [SessionBrief], canLog: Bool = true) -> TodayNote {
        TodayNoteMaker.make(briefs: briefs, today: "2026-12-01", canLog: canLog, planReady: true,
                            weekDoneSeconds: 0, weekPlannedSeconds: 0, now: Date(timeIntervalSince1970: 0))
    }

    func testTheFourActionsFollowTheDay() {
        // A done swim and a run still to do: the run is talked about, and may be marked done.
        let plan = [b("a", "2026-12-01", "swim", "Swim", 40, done: true), b("r", "2026-12-01", "run", "Run", 45),
                    b("t", "2026-12-02", "bike", "Bike", 60)]
        let items = HomeActions.items(note: note(plan))
        XCTAssertEqual(items.map(\.kind), ["today", "done", "sessions", "body"])
        XCTAssertEqual(items[0].title, "Today's run")
        XCTAssertEqual(items[0].subtitle, "45 min · Easy r")
        XCTAssertEqual(items[0].icon, "qa-run")
        XCTAssertEqual(items[0].url, "amsworkoutsync://session/r")
        XCTAssertEqual(items[1].title, "Mark run done")
        XCTAssertEqual(items[1].subtitle, "45 min, as planned")
        XCTAssertEqual(items[1].url, "amsworkoutsync://done/r")
        XCTAssertEqual(items[2].subtitle, "Tomorrow: Bike, 1 h")
        XCTAssertEqual(items[3].url, "amsworkoutsync://body")

        // No "Mark done" when this device may not log, or the session is already done.
        XCTAssertEqual(HomeActions.items(note: note(plan, canLog: false)).map(\.kind), ["today", "sessions", "body"])
        let allDone = HomeActions.items(note: note([b("a", "2026-12-01", "swim", "Swim", 40, done: true)]))
        XCTAssertEqual(allDone.map(\.kind), ["today", "sessions", "body"])
        XCTAssertEqual(allDone[0].subtitle, "Done")
        XCTAssertEqual(allDone[0].icon, "qa-swim")
        XCTAssertNil(allDone[1].subtitle, "nothing planned tomorrow: no second line")

        // Rest day and an empty day.
        let rest = HomeActions.items(note: note([b("x", "2026-12-01", "rest", "Rest", nil)]))
        XCTAssertEqual(rest[0].title, "Today"); XCTAssertEqual(rest[0].subtitle, "Rest day"); XCTAssertEqual(rest[0].icon, "qa-today")
        let empty = HomeActions.items(note: note([]))
        XCTAssertEqual(empty[0].subtitle, "Nothing planned"); XCTAssertEqual(empty[0].url, "amsworkoutsync://today")
    }
}
