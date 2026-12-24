import XCTest
@testable import WorkoutCore

/*
 * 2.53, second fix round (review 2, finding 2; fix B's limit 5).
 *
 * 1. Marked from the watch → Undo → he opens Log details and saves the log himself, with the watch's
 *    numbers still in: that log is his own hand and the later word. It stays done with all its numbers
 *    at the next meeting with iCloud, on every device, whichever way round they meet. A mark the watch
 *    makes BY ITSELF still never beats his Undo, and a later Undo still takes his log back.
 * 2. A number he corrects in the form while the watch's numbers are in is his own for that box.
 *
 * Invented data only.
 */
final class LogAfterUndo253Tests: XCTestCase {
    private let run13 = "Weekly Schedules!7"
    private let t0 = 1_789_000_000.0
    private func at(_ s: Double) -> Date { Date(timeIntervalSince1970: t0 + s) }

    private func base() throws -> PlanBook {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/plan", withExtension: "xlsx"))
        var book = try PlanImport.read(try Data(contentsOf: url), fileName: "plan.xlsx", today: "2026-09-16", now: at(0)).book
        for box in ["actualDistance", "avgHr", "rpe", "notes"] where book.mapping.columns[box] == nil {
            book.mapping.columns[box] = (book.mapping.columns.values.max() ?? 0) + 1
        }
        return book
    }
    private func apply(_ book: inout PlanBook, _ s: Double, _ entry: LogEntry) throws {
        let w = try XCTUnwrap(book.session(run13))
        try book.apply(QueuedEntry(workout: w, entry: entry, now: at(s)), now: at(s))
    }
    private func log(_ book: inout PlanBook, _ s: Double, _ fill: (inout LogEntry) -> Void) throws {
        var e = LogEntry(); fill(&e)
        try apply(&book, s, e)
    }
    /* The watch marks the session by itself: 41 min, 7.9 km, pulse 141. */
    private func watchMarks(_ book: inout PlanBook, _ s: Double, id: Int = 812) throws {
        let mark = GarminMark.Mark(key: run13, activities: [GarminActivitySummary(id: id, typeKey: "running", day: "2026-09-13",
                                                                                 seconds: 41 * 60, metres: 7900, avgHr: 141)])
        try apply(&book, s, try XCTUnwrap(GarminMark.entry(for: mark, sport: "run")))
    }
    /* The log form's Save with the watch's numbers in, as the app hands it over (LogHand253): what he typed on top in `typed`. */
    private func formSave(_ book: inout PlanBook, _ s: Double, typed: [String: String] = [:]) throws {
        let watch = ["actualDuration": "41", "actualDistance": "7.9", "avgHr": "141"]
        let values = watch.merging(typed) { _, mine in mine }
        let kept = LogHand253.stillWatch(values: values, watch: watch, unit: "km", watchUnit: "km")
        for entry in LogHand253.entries(changes: values, kept: kept, distanceUnit: "km", source: "garmin:812") { try apply(&book, s, entry) }
    }
    private func text(_ book: PlanBook, _ field: String) -> String? { book.session(run13)?.results[field]?.text }
    private func m(_ a: PlanBook, _ b: PlanBook) throws -> PlanBook { try BookMerge.merged(a, b) }

    /* Every copy meets iCloud in turn until it is quiet; then three more rounds must write nothing. */
    private func atRest(_ books: [PlanBook], start: PlanBook, _ why: String) throws -> [PlanBook] {
        var ds = books, cloud = start
        func round() -> Int {
            var wrote = 0
            for i in ds.indices {
                let j = BookMerge.join(local: ds[i], cloud: [cloud], cloudFileThere: true)
                XCTAssertNil(j.refused)
                ds[i] = j.book
                if j.changesCloud { cloud = j.book; wrote += 1 }
            }
            return wrote
        }
        for _ in 0..<4 { _ = round() }
        for _ in 0..<3 { XCTAssertEqual(round(), 0, "\(why): at rest nobody writes the plan again") }
        for d in ds.dropFirst() { XCTAssertEqual(d.session(run13)?.results, ds[0].session(run13)?.results, "\(why): the same on every device") }
        return ds
    }

    // MARK: - 1. the reported case

    func testALogHeSavesHimselfAfterUndoOfAWatchMarkStaysDoneBothWaysRound() throws {
        // 10:00 marked from Garmin · 10:01 Undo · 10:05 Log details, "Filled in from your watch", effort 6 and a note, Save.
        let start = try base()
        var phone = start
        try watchMarks(&phone, 0)
        XCTAssertTrue(phone.takeBack(run13, now: at(60)))
        let cloud = phone                                                   // iCloud holds his Undo
        try formSave(&phone, 300, typed: ["rpe": "6", "notes": "Felt fine after all"])
        XCTAssertEqual(phone.session(run13)?.logged, true)

        let one = try m(phone, cloud), other = try m(cloud, phone)
        for joined in [one, other] {
            XCTAssertEqual(joined.session(run13)?.logged, true, "his own log after his Undo stays done")
            XCTAssertEqual(joined.session(run13)?.results["actualDuration"]?.number, phone.session(run13)?.results["actualDuration"]?.number)
            XCTAssertEqual(text(joined, "actualDistance"), "7.9")
            XCTAssertEqual(text(joined, "avgHr"), "141")
            XCTAssertEqual(text(joined, "rpe"), "6")
            XCTAssertEqual(text(joined, "notes"), "Felt fine after all")
            XCTAssertEqual(text(joined, PlanBook.tickedFromField), "garmin:812", "the activity stays used")
            XCTAssertNil(text(joined, PlanBook.notDoneField))
        }
        XCTAssertEqual(try one.encoded(), try other.encoded(), "the same either way round")
        XCTAssertEqual(try m(one, cloud).encoded(), try one.encoded(), "the Undo coming again changes nothing")
        XCTAssertEqual(try m(phone, one).encoded(), try one.encoded())
        XCTAssertTrue(BookMerge.takenAway(from: phone, to: one).isEmpty, "nothing he logged is taken away")
        // Before the fix: not done again on the phone, only the note left.
    }

    func testTheWatchsNumbersAloneSavedByHimAfterUndoStayDoneToo() throws {
        // The same, but he adds nothing: Save with only what the watch filled in. Still his own saving.
        let start = try base()
        var phone = start
        try watchMarks(&phone, 0)
        XCTAssertTrue(phone.takeBack(run13, now: at(60)))
        let cloud = phone
        try formSave(&phone, 300)
        for joined in [try m(phone, cloud), try m(cloud, phone)] {
            XCTAssertEqual(joined.session(run13)?.logged, true)
            XCTAssertEqual(text(joined, "avgHr"), "141")
        }
        XCTAssertEqual(try m(phone, cloud).encoded(), try m(cloud, phone).encoded())
    }

    func testThreeDevicesEndDoneWithHisNumbersInEveryOrder() throws {
        // The phone as above. The Mac only ever saw the watch's mark. The iPad saw the Undo. A fourth copy: a
        // device that met nobody and whose watch marks the session by itself, later than everything.
        let start = try base()
        var marked = start
        try watchMarks(&marked, 0)
        let mac = marked
        var phone = marked
        XCTAssertTrue(phone.takeBack(run13, now: at(60)))
        let pad = phone
        try formSave(&phone, 300, typed: ["rpe": "6", "notes": "Felt fine after all"])
        var late = start
        try watchMarks(&late, 420)

        for order in [[0, 1, 2], [2, 1, 0], [1, 2, 0], [2, 0, 1], [1, 0, 2]] {
            let three = [phone, mac, pad]
            let rest = try atRest(order.map { three[$0] }, start: start, "order \(order)")
            XCTAssertEqual(rest[0].session(run13)?.logged, true, "order \(order)")
            XCTAssertEqual(text(rest[0], "rpe"), "6", "order \(order)")
            XCTAssertEqual(text(rest[0], "actualDistance"), "7.9", "order \(order)")
            XCTAssertEqual(text(rest[0], "avgHr"), "141", "order \(order)")

            // With the late device in the round as well, in every place of the order.
            for place in 0...3 {
                var four = order.map { three[$0] }
                four.insert(late, at: place)
                let all = try atRest(four, start: start, "order \(order), late device at \(place)")
                XCTAssertEqual(all[0].session(run13)?.logged, true, "order \(order), late device at \(place)")
                XCTAssertEqual(text(all[0], "rpe"), "6")
                XCTAssertEqual(text(all[0], "notes"), "Felt fine after all")
                XCTAssertEqual(text(all[0], "avgHr"), "141")
            }
        }
    }

    // MARK: - what must still hold

    func testAMarkTheWatchMakesByItselfStillNeverBeatsHisUndo() throws {
        let start = try base()
        // Undo, and nothing after it: a device that met nobody marks it from the watch later — his Undo stands.
        var phone = start
        try watchMarks(&phone, 0)
        XCTAssertTrue(phone.takeBack(run13, now: at(60)))
        var late = start
        try watchMarks(&late, 420)
        for joined in [try m(phone, late), try m(late, phone)] {
            XCTAssertEqual(joined.session(run13)?.logged, false)
            XCTAssertNil(text(joined, PlanBook.tickedFromField))
        }
        // He saved it himself, then took it back AGAIN: the later Undo is the later word, against his own log …
        var again = phone
        try formSave(&again, 300, typed: ["rpe": "6"])
        let logged = again
        XCTAssertTrue(again.takeBack(run13, now: at(360)))
        for joined in [try m(again, logged), try m(logged, again)] {
            XCTAssertEqual(joined.session(run13)?.logged, false, "a later Undo takes his own log back")
        }
        // … and against the watch's own late mark.
        for joined in [try m(again, late), try m(late, again)] {
            XCTAssertEqual(joined.session(run13)?.logged, false)
        }
        let rest = try atRest([again, logged, late], start: start, "second Undo")
        XCTAssertEqual(rest[0].session(run13)?.logged, false)
    }

    func testTheBoxesHisUndoEmptiedDoNotKeepHisOwnLaterLogOut() throws {
        // After the Undo: on the iPad he types a note and an effort (done again, no numbers); on the phone he
        // saves the log with the watch's numbers. Both are his own hand after the Undo: the numbers stay.
        let start = try base()
        var phone = start
        try watchMarks(&phone, 0)
        XCTAssertTrue(phone.takeBack(run13, now: at(60)))
        var pad = phone
        try log(&pad, 120) { $0.rpe = "5"; $0.notes = "Short one" }
        try formSave(&phone, 300)
        for joined in [try m(phone, pad), try m(pad, phone)] {
            XCTAssertEqual(joined.session(run13)?.logged, true)
            XCTAssertEqual(text(joined, "avgHr"), "141", "the Undo's emptying is older than his own saving")
            XCTAssertEqual(text(joined, "actualDistance"), "7.9")
            XCTAssertEqual(text(joined, "rpe"), "5")
            XCTAssertEqual(text(joined, "notes"), "Short one")
        }
        XCTAssertEqual(try m(phone, pad).encoded(), try m(pad, phone).encoded())
        // A box he empties by hand AFTER that saving still stays empty against the watch's late mark.
        var fixed = phone
        try log(&fixed, 400) { $0.cleared = ["avgHr"] }
        var late = start
        try watchMarks(&late, 500)
        for joined in [try m(fixed, late), try m(late, fixed)] { XCTAssertNil(text(joined, "avgHr")) }
    }

    // MARK: - 2. a number he corrects in the form is his own

    func testANumberHeCorrectsInTheFormWhileTheWatchsNumbersAreInIsHisOwn() throws {
        let watch = ["actualDuration": "41", "actualDistance": "7.9", "avgHr": "141"]
        // He corrects the distance to 8.4 and adds an effort: two entries, the watch's boxes first.
        var values = watch; values["actualDistance"] = "8.4"; values["rpe"] = "6"
        let kept = LogHand253.stillWatch(values: values, watch: watch, unit: "km", watchUnit: "km")
        XCTAssertEqual(kept, ["actualDuration", "avgHr"])
        let parts = LogHand253.entries(changes: values, kept: kept, distanceUnit: "km", source: "garmin:812")
        XCTAssertEqual(parts.count, 2)
        XCTAssertEqual(parts[0].tickedFrom, "garmin:812")
        XCTAssertEqual(parts[0].actualDuration, "41"); XCTAssertNil(parts[0].actualDistance); XCTAssertNil(parts[0].rpe)
        XCTAssertNil(parts[1].tickedFrom)
        XCTAssertEqual(parts[1].actualDistance, "8.4"); XCTAssertEqual(parts[1].rpe, "6"); XCTAssertNil(parts[1].actualDuration)
        // Nothing changed: one entry with the source. Every watch box changed: one entry, by hand.
        XCTAssertEqual(LogHand253.entries(changes: watch, kept: Set(watch.keys), distanceUnit: "km", source: "garmin:812").map(\.tickedFrom), ["garmin:812"])
        XCTAssertEqual(LogHand253.entries(changes: values, kept: [], distanceUnit: "km", source: "garmin:812").map(\.tickedFrom), [nil])
        // The same distance in another unit is not the watch's any more.
        XCTAssertEqual(LogHand253.stillWatch(values: watch, watch: watch, unit: "mi", watchUnit: "km"), ["actualDuration", "avgHr"])

        // In the plan: the Mac, which has not met iCloud, marks the session from the watch later (7.9 km).
        let start = try base()
        var phone = start, mac = start
        try formSave(&phone, 10, typed: ["actualDistance": "8.4", "rpe": "6"])
        try watchMarks(&mac, 75)
        for joined in [try m(phone, mac), try m(mac, phone)] {
            XCTAssertEqual(text(joined, "actualDistance"), "8.4", "his own distance, not the watch's later one")
            XCTAssertEqual(text(joined, "avgHr"), "141")
            XCTAssertEqual(text(joined, "rpe"), "6")
        }
        XCTAssertEqual(try m(phone, mac).encoded(), try m(mac, phone).encoded())
        // And against a distance he emptied on the Mac earlier, his later correction comes in.
        var pad = start
        try log(&pad, 2) { $0.actualDuration = "40"; $0.actualDistance = "7" }
        try log(&pad, 5) { $0.cleared = ["actualDistance"] }
        for joined in [try m(phone, pad), try m(pad, phone)] { XCTAssertEqual(text(joined, "actualDistance"), "8.4") }
        // Before the fix the corrected 8.4 was saved in the same moment as the watch's source, counted as the
        // watch's, and lost both times.
    }
}
