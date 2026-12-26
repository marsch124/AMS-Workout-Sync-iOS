import XCTest
@testable import WorkoutCore

final class Harden264Tests: XCTestCase {
    func testAbsurdNumbersNeverStopTheApp() {
        let long = "99999999999999999999"
        for t in [long, long + ":00", "1e30", "9999999999999999:00", long + "h"] { XCTAssertNil(parseDuration(t).map { $0 > 3_600_000 ? $0 : 0 }.flatMap { $0 > 0 ? $0 : nil }, t) }
        XCTAssertEqual(parseDuration("1:15"), 4500); XCTAssertEqual(parseDuration("72h"), 259_200)
        for d in [Double.nan, .infinity, -.infinity, 1e30] { _ = formatDuration(d); _ = WeekPace.duration(d); _ = Words253.length(d) }
        XCTAssertNil(durationFromCell(1e30, "minutes")); XCTAssertEqual(durationFromCell(45, "minutes"), 2700)
        XCTAssertNil(BrickLog.make(bike: long, change: long, run: long)); XCTAssertNil(BrickLog.parseMinutesSeconds("inf"))
        XCTAssertNil(BrickLog.parseMinutesSeconds("\(Int.max):00")); XCTAssertEqual(BrickLog.parseMinutesSeconds("1:30"), 90)
        for change in [true, false] { XCTAssertNil(RacePacing.parse(long, changeOver: change)); XCTAssertNil(RacePacing.parse("9999999999999999:00", changeOver: change)) }
        XCTAssertEqual(RacePacing.parse("1:10", changeOver: false), 4200)
    }

    func testASessionsLengthIsRefusedWithAReason() {
        XCTAssertEqual(SafeNumbers264.sessionLength(""), .none)
        XCTAssertEqual(SafeNumbers264.sessionLength(" 45,5 "), .minutes(45.5))
        for t in ["-30", "nan", "inf", "1e30", "999999999999999999", "2881", "soon"] {
            guard case .refused = SafeNumbers264.sessionLength(t) else { XCTFail(t); continue }
        }
    }

    func testStoredNonsenseIsLeftOut() throws {
        XCTAssertNil(ExtraSummary(id: "a", dayKey: "2026-12-26", activity: "walk", label: "Walk", what: "", minutes: 1e30, isTraining: false, pending: false).minutes)
        let row = try JSONDecoder().decode(RaceFuelRow.self, from: Data(#"{"carbs":9000000000000000000}"#.utf8))
        XCTAssertGreaterThan(RaceFuel(rows: [row, row]).totalGrams, 0)
    }

    func testTodayCountsOurYears() { XCTAssertEqual(PlanView.phoneCalendar.identifier, .gregorian); XCTAssertTrue(PlanView.todayKey().hasPrefix("20")) }

    func testHisOwnCalendarEventsAreNotOurs() {
        for t in ["Rest day", "Run 35", "Bike 2h30min", "Swim 1h"] { XCTAssertTrue(CalendarTitles264.isOurs(title: t, hasNotes: false), t) }
        for t in ["Run with Sam", "Swim gala 14:00", "Dentist", "Run", "Bike service 12 Jan"] { XCTAssertFalse(CalendarTitles264.isOurs(title: t, hasNotes: false), t) }
        XCTAssertTrue(CalendarTitles264.isOurs(title: "Run", hasNotes: true))
    }

    /* Undo on the zones card: iCloud's older copy must not bring the entry back, and the meetings must come to rest. */
    func testATestEntryTakenBackStaysOut() throws {
        var book = try base()
        let mine = TestResult(name: "T9", dates: "26.12.2026", lthr: 160, css: nil, notes: SessionZones.mark)
        let own = TestResult(name: "T1", dates: "1.12.2026", lthr: 158, css: nil, notes: "")
        book.tests = [own, mine]
        let cloud = book
        let after = SessionZones.takingBack(["T9"], in: book)!.stamped(after: book)
        let join = BookMerge.join(local: after, cloud: [cloud], cloudFileThere: true)
        XCTAssertEqual(join.book.tests.map(\.name), ["T1"])
        XCTAssertFalse(join.changesLocal); XCTAssertTrue(join.changesCloud)
        let again = BookMerge.join(local: join.book, cloud: [join.book], cloudFileThere: true)
        XCTAssertFalse(again.changesLocal || again.changesCloud)
        XCTAssertNil(SessionZones.takingBack(["T9"], in: join.book))
    }

    private func base() throws -> PlanBook {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/plan", withExtension: "xlsx"))
        return try PlanImport.read(try Data(contentsOf: url), fileName: "plan.xlsx", today: "2026-09-16", now: Date(timeIntervalSince1970: 1_789_000_000)).book
    }

    /* A move taken back is not counted as moved after iCloud's older copy has been met. */
    func testAMoveTakenBackIsNotCountedAfterMeetingICloud() throws {
        let start = try base(), t = Date(timeIntervalSince1970: 1_789_000_100)
        let key = try XCTUnwrap(start.sessions.first { $0.dayKey > "2026-09-16" && $0.discipline.id == "run" }?.key)
        let was = try XCTUnwrap(start.session(key)).dayKey
        var d = try XCTUnwrap(start.draft(of: key)); d.dayKey = PlanView.addDays(was, 1)
        var moved = start
        let change = try XCTUnwrap(try moved.change(key, to: d, now: t))
        // Another device's clock ran ahead: the record is a little later than the change, and Undo still finds it.
        moved.moves[key] = MoveRecord(from: was, to: d.dayKey, disciplineId: "run", at: change.at.addingTimeInterval(5))
        var back = moved
        try back.undo(change.id, now: t.addingTimeInterval(60))
        for joined in [BookMerge.join(local: back, cloud: [moved], cloudFileThere: true).book, BookMerge.join(local: moved, cloud: [back], cloudFileThere: true).book] {
            XCTAssertEqual(joined.session(key)?.dayKey, was)
            XCTAssertEqual(joined.moves[key]?.to, was); XCTAssertEqual(joined.moves[key]?.from, was)
        }
    }
}
