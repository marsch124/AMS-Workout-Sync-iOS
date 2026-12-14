import XCTest
@testable import WorkoutCore

/* 2.48 "Not done after all": a done session goes back to not done, in both of the plan's homes. Invented data only. */
final class NotDone248Tests: XCTestCase {
    private let t1 = Date(timeIntervalSince1970: 1_789_000_000)
    private let t2 = Date(timeIntervalSince1970: 1_789_000_600)
    private let t3 = Date(timeIntervalSince1970: 1_789_001_200)

    private func fixture() throws -> Data {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/plan", withExtension: "xlsx"))
        return try Data(contentsOf: url)
    }

    private func book(_ data: Data? = nil) throws -> PlanBook {
        try PlanImport.read(try data ?? fixture(), fileName: "plan.xlsx", today: "2026-09-16", now: t1).book
    }

    /* A session still to do, with a planned length. */
    private func openKey(_ book: PlanBook) throws -> String {
        try XCTUnwrap(book.sessions.first {
            $0.discipline.id != "rest" && !$0.loggedInSheet && !$0.missed && (Plan.plannedSeconds($0, book.mapping) ?? 0) > 0
        }).key
    }

    private func fullLog(note: String? = "Legs felt heavy on the hill") -> LogEntry {
        var e = LogEntry()
        e.actualDuration = "45"; e.actualDistance = "8,2"; e.avgHr = "141"; e.maxHr = "163"; e.rpe = "6"
        e.notes = note
        e.tickedFrom = "garmin:917001"
        return e
    }

    private func notDone() -> LogEntry { var e = LogEntry(); e.notDone = true; return e }

    /* The fixture's plan has no Notes column, so his note is laid in the way a plan with one holds it. */
    private func logged(_ book: inout PlanBook, _ key: String, note: String? = "Legs felt heavy on the hill") throws {
        _ = try book.apply(QueuedEntry(workout: try XCTUnwrap(book.session(key)), entry: fullLog(note: nil), now: t1), now: t1)
        let i = try XCTUnwrap(book.sessions.firstIndex { $0.key == key })
        if let note { book.sessions[i].results["notes"] = ResultValue(text: note, number: nil, date: nil) }
    }

    func testTakingBackLeavesNoLoggedValueAndTheNoteStays() throws {
        var book = try book()
        let key = try openKey(book)
        try logged(&book, key)
        let done = try XCTUnwrap(book.session(key))
        XCTAssertTrue(done.logged)
        XCTAssertNotNil(done.results["actualDuration"])

        let how = try book.apply(QueuedEntry(workout: done, entry: notDone(), now: t2), now: t2)
        XCTAssertEqual(how, .written)
        let w = try XCTUnwrap(book.session(key))
        XCTAssertFalse(w.logged)
        XCTAssertFalse(w.loggedInSheet)
        XCTAssertFalse(w.missed)
        XCTAssertFalse(Plan.isLogged(w.results))
        XCTAssertEqual(Set(w.results.keys), ["notes", PlanBook.notDoneField], "only his note and the taken-back mark are left")
        XCTAssertEqual(w.results["notes"]?.text, "Legs felt heavy on the hill")
        XCTAssertNil(NeighbourRules.tickedFrom(w))
        XCTAssertEqual(book.stamps["log:" + key], t2, "marked like any log, so the newer 'nothing logged' wins elsewhere")
        XCTAssertEqual(done.planBytes, w.planBytes, "the plan's own side is untouched")
    }

    func testItSurvivesTheFileAndWinsOverTheOlderTickOnAnotherDevice() throws {
        var mac = try book()
        let key = try openKey(mac)
        _ = try mac.apply(QueuedEntry(workout: try XCTUnwrap(mac.session(key)), entry: fullLog(note: nil), now: t1), now: t1)
        var phone = mac
        XCTAssertTrue(phone.takeBack(key, now: t2))

        let again = try PlanBook.decoded(try phone.encoded())
        let w = try XCTUnwrap(again.session(key))
        XCTAssertFalse(w.logged)
        XCTAssertFalse(w.missed)
        XCTAssertEqual(Array(w.results.keys), [PlanBook.notDoneField])
        XCTAssertEqual(again.stamps["log:" + key], t2)

        // The Mac still holds the tick; whichever way round they meet, the later "not done" stands.
        for joined in [try BookMerge.merged(mac, again), try BookMerge.merged(again, mac)] {
            let s = try XCTUnwrap(joined.session(key))
            XCTAssertFalse(s.logged)
            XCTAssertNil(s.results["actualDuration"])
            XCTAssertTrue(NeighbourRules.takenBackByHim(s))
        }
    }

    func testNoAutomaticTickTakesItAgainButHeCanLogIt() throws {
        var book = try book()
        let key = try openKey(book)
        XCTAssertTrue(NeighbourRules.openForATick(try XCTUnwrap(book.session(key))))
        XCTAssertNil(book.stamps["log:" + key])
        try logged(&book, key)
        XCTAssertTrue(book.takeBack(key, now: t2))

        let w = try XCTUnwrap(book.session(key))
        XCTAssertFalse(NeighbourRules.openForATick(w), "Workout Companion and Magic Morning leave it alone")
        XCTAssertNotNil(book.stamps["log:" + key], "Garmin's tick skips a session with a log mark")
        XCTAssertTrue(NeighbourRules.garminIdsUsed(book.sessions).isEmpty)
        let afterFile = try XCTUnwrap(try PlanBook.decoded(try book.encoded()).session(key))
        XCTAssertFalse(NeighbourRules.openForATick(afterFile), "and that is remembered in the file, on every device")

        // By hand it is logged like any session, and the taken-back mark goes.
        var e = LogEntry(); e.actualDuration = "30"
        _ = try book.apply(QueuedEntry(workout: w, entry: e, now: t3), now: t3)
        let relogged = try XCTUnwrap(book.session(key))
        XCTAssertTrue(relogged.logged)
        XCTAssertNil(relogged.results[PlanBook.notDoneField])
        XCTAssertEqual(relogged.results["notes"]?.text, "Legs felt heavy on the hill")
    }

    func testTakingBackASessionThatIsNotDoneChangesNothing() throws {
        var book = try book()
        let key = try openKey(book)
        let before = book
        XCTAssertFalse(book.takeBack(key, now: t2))
        XCTAssertFalse(book.takeBack("no such session", now: t2))
        let how = try book.apply(QueuedEntry(workout: try XCTUnwrap(book.session(key)), entry: notDone(), now: t2), now: t2)
        XCTAssertEqual(how, .dropped)
        XCTAssertEqual(book, before)

        // Marked missed is not "done": it has its own way back ("Log it after all").
        var e = LogEntry(); e.missed = true; e.notes = "Ill"
        _ = try book.apply(QueuedEntry(workout: try XCTUnwrap(book.session(key)), entry: e, now: t1), now: t1)
        let missed = book
        XCTAssertFalse(book.takeBack(key, now: t2))
        XCTAssertEqual(book, missed)
    }

    func testInTheWorkbookTheRowIsEmptiedAndAnOpenRowIsLeftAlone() throws {
        let fixture = try fixture()
        let key = try openKey(try book(fixture))
        let open = try XCTUnwrap(try book(fixture).session(key))
        // Not done in the workbook: nothing to write.
        let (none, dropped) = try Sync.apply([QueuedEntry(workout: open, entry: notDone(), now: t1)], to: fixture, now: t1)
        XCTAssertNil(none)
        XCTAssertEqual(dropped.dropped.count, 1)

        let (loggedBytes, _) = try Sync.apply([QueuedEntry(workout: open, entry: fullLog(), now: t1)], to: fixture, now: t1)
        let logged = try XCTUnwrap(loggedBytes)
        let done = try XCTUnwrap(try book(logged).session(key))
        XCTAssertTrue(done.loggedInSheet)

        let (clearedBytes, result) = try Sync.apply([QueuedEntry(workout: done, entry: notDone(), now: t2)], to: logged, now: t2)
        XCTAssertEqual(result.written.count, 1)
        let after = try XCTUnwrap(try book(try XCTUnwrap(clearedBytes)).session(key))
        XCTAssertFalse(after.loggedInSheet)
        XCTAssertFalse(after.missed)
        XCTAssertTrue(after.results.isEmpty, "every result cell of the row is empty again: \(after.results.keys.sorted())")
        XCTAssertEqual(after.planBytes, open.planBytes)

        // Waiting on the phone, it already shows as it will be written.
        let shown = Sync.overlay([done], [QueuedEntry(workout: done, entry: notDone(), now: t2)])[0]
        XCTAssertFalse(shown.logged)
        XCTAssertNil(shown.pending)
        XCTAssertNil(shown.results["actualDuration"])
    }

    func testTheSpreadsheetCopyIsStillMadeAfterTakingBack() throws {
        let template = try fixture()
        var book = try book(template)
        let key = try openKey(book)
        try logged(&book, key, note: nil)
        XCTAssertTrue(book.takeBack(key, now: t2))
        XCTAssertNoThrow(try PlanExport.workbook(book, template: template))
        XCTAssertEqual(try openKey(book), key, "taken back = the first session still to do again")
    }

    func testAnEntryFromAnOlderVersionReadsAsAnOrdinaryLog() throws {
        let old = #"{"actualDuration":"45","missed":false}"#
        XCTAssertFalse(try JSONDecoder().decode(LogEntry.self, from: Data(old.utf8)).notDone)
        XCTAssertTrue(try JSONDecoder().decode(LogEntry.self, from: try JSONEncoder().encode(notDone())).notDone)
    }
}
