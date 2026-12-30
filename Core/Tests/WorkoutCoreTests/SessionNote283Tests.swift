import XCTest
@testable import WorkoutCore

final class SessionNote283Tests: XCTestCase {
    func testLapFiguresAreShort() {
        XCTAssertEqual([1000, 130, 1500, 1004, 12_340].map { LapWords.distance($0) }, ["1", "0.13", "1.5", "1", "12.34"].map { $0 + "\u{00A0}km" })
        XCTAssertEqual([304, 58, 0, 3723, 299.6].map { LapWords.time($0) }.prefix(4), ["5:04", "0:58", "0:00", "1:02:03"])
        XCTAssertEqual(LapWords.time(.nan), "—")
    }

    func testOnlyTheNoteIsWrittenAndWhatWaitsTravelsWithIt() {
        var w = Workout(key: "k", sheet: "S", row: 1, rows: [1], date: parseDayKey("2026-09-12")!, dayKey: "2026-09-12", disciplineRaw: "run",
                        discipline: Discipline(id: "run", label: "Run", synonyms: []), title: "A run", phase: "", sections: [],
                        planned: Planned(durationRaw: 60, distanceRaw: nil, intensity: "", description: ""),
                        results: [:], loggedInSheet: true, missed: false, logged: true)
        XCTAssertNil(SessionNote.entry(w, " \n", opened: ""), "nothing typed is nothing to save")
        XCTAssertEqual(SessionNote.entry(w, " Calm sea\nwarm ", opened: "")?.notes, "Calm sea\nwarm")
        var waiting = LogEntry(); waiting.actualDuration = "45"; waiting.notes = "Old"
        w.pending = waiting
        XCTAssertEqual(SessionNote.text(w), "Old")
        let changed = SessionNote.entry(w, "New", opened: "Old")
        XCTAssertEqual(changed?.actualDuration, "45")
        XCTAssertEqual(changed?.notes, "New")
        let emptied = SessionNote.entry(w, "", opened: "Old")
        XCTAssertNil(emptied?.notes)
        XCTAssertEqual(emptied?.cleared, ["notes"])
        w.pending = emptied
        XCTAssertEqual(SessionNote.text(w), "")
        XCTAssertNil(SessionNote.entry(w, "Again", opened: "")?.cleared, "a note written again is not emptied")
        // The Mac changed the note while the page was open on the iPhone.
        w.pending = nil
        w.results["notes"] = ResultValue(text: "From the Mac", number: nil, date: nil)
        XCTAssertNil(SessionNote.entry(w, "Old", opened: "Old"), "he typed nothing: the newer note stays")
        XCTAssertNil(SessionNote.entry(w, "", opened: "Old"))
        XCTAssertEqual(SessionNote.entry(w, "Old and more", opened: "Old")?.notes, "From the Mac\nand more")
        XCTAssertEqual(SessionNote.entry(w, "Older", opened: "Old")?.notes, "From the Mac\nOlder", "never half a word")
        XCTAssertEqual(SessionNote.entry(w, "Mine", opened: "")?.notes, "From the Mac\nMine")
    }

    func testWordsNotYetSavedAreKept() {
        let d = UserDefaults(suiteName: "SessionNote283Tests")!
        SessionNoteDraft.keep(SessionNoteDraft(opened: "", text: "Half a"), "k", d)
        XCTAssertEqual(SessionNoteDraft.load("k", d)?.text, "Half a")
        SessionNoteDraft.keep(SessionNoteDraft(opened: "", text: ""), "k", d)
        XCTAssertNil(SessionNoteDraft.load("k", d))
    }
}
