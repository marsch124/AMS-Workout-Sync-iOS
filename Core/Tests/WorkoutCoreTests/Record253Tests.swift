import XCTest
@testable import WorkoutCore

/*
 * 2.53, lane "record": marked from Garmin by itself, the log joined box by box
 * between devices, a box that is emptied really empties, "1.30" is a clock
 * time, and the log form's picks. Invented data only.
 */
final class Record253Tests: XCTestCase {

    // MARK: - marked from Garmin

    private let today = "2030-01-10"   // a Thursday

    private func act(_ id: Int, _ day: String, _ type: String, minutes: Double, hour: Int = 7, km: Double? = nil, hr: Double? = nil) -> GarminActivitySummary {
        let start = ISO8601DateFormatter().date(from: "\(day)T\(String(format: "%02d", hour)):00:00Z")
        return GarminActivitySummary(id: id, name: type, typeKey: type, day: day, startGMT: start, seconds: minutes * 60,
                                     metres: km.map { $0 * 1000 }, avgHr: hr)
    }
    private func s(_ key: String, _ day: String, _ sport: String, _ minutes: Double?, row: Int = 0) -> GarminMark.Session {
        GarminMark.Session(key: key, day: day, sport: sport, plannedSeconds: minutes.map { $0 * 60 }, row: row)
    }
    private func marks(_ sessions: [GarminMark.Session], _ list: [GarminActivitySummary], used: Set<Int> = []) -> [String: [Int]] {
        Dictionary(uniqueKeysWithValues: GarminMark.marks(open: sessions, activities: list, used: used, today: today)
            .map { ($0.key, $0.activities.map(\.id)) })
    }

    func testSameDaySameSportFamilyMarksRunRideAndSwim() {
        let list = [act(1, today, "treadmill_running", minutes: 44), act(2, today, "virtual_ride", minutes: 58),
                    act(3, today, "open_water_swimming", minutes: 31), act(4, today, "walking", minutes: 50),
                    act(5, today, "motorcycling", minutes: 60)]
        let got = marks([s("run", today, "run", 45), s("bike", today, "bike", 60), s("swim", today, "swim", 30)], list)
        XCTAssertEqual(got, ["run": [1], "bike": [2], "swim": [3]], "a walk and a motorcycle ride mark nothing")
        for (type, family) in [("trail_running", "run"), ("track_running", "run"), ("indoor_cycling", "bike"), ("road_biking", "bike"),
                               ("gravel_cycling", "bike"), ("lap_swimming", "swim"), ("strength_training", "strength")] {
            XCTAssertEqual(GarminActivity.family(ofGarmin: type), family, type)
        }
        XCTAssertNil(GarminActivity.family(ofGarmin: "motorcycling"))
        XCTAssertNil(GarminActivity.family(ofGarmin: "hiking"))
    }

    func testTheBandAThirdOfThePlannedTimeAndNeverUnderTenMinutes() {
        // A 5-minute test start does not mark the long run; 29 of 90 minutes is under a third; 30 is not.
        XCTAssertTrue(marks([s("long", today, "run", 90)], [act(1, today, "running", minutes: 5)]).isEmpty)
        XCTAssertTrue(marks([s("long", today, "run", 90)], [act(1, today, "running", minutes: 29)]).isEmpty)
        XCTAssertEqual(marks([s("long", today, "run", 90)], [act(1, today, "running", minutes: 30)]), ["long": [1]])
        // Never under ten minutes, whatever the plan says; no upper limit; no planned time: ten minutes is enough.
        XCTAssertTrue(marks([s("short", today, "run", 15)], [act(1, today, "running", minutes: 9)]).isEmpty)
        XCTAssertEqual(marks([s("easy", today, "bike", 30)], [act(1, today, "cycling", minutes: 200)]), ["easy": [1]])
        XCTAssertEqual(marks([s("open", today, "swim", nil)], [act(1, today, "lap_swimming", minutes: 12)]), ["open": [1]])
        XCTAssertTrue(GarminMark.plausible(seconds: 1800, planned: 5400))
        XCTAssertFalse(GarminMark.plausible(seconds: 599, planned: nil))
    }

    func testTwoSessionsOfOneSportEachTakeTheClosestAndNoActivityIsUsedTwice() {
        let sessions = [s("am", today, "run", 30, row: 1), s("pm", today, "run", 60, row: 2)]
        // Two activities: each session takes the one nearest its planned time, whatever the order they were recorded in.
        XCTAssertEqual(marks(sessions, [act(1, today, "running", minutes: 55, hour: 6), act(2, today, "running", minutes: 28, hour: 17)]),
                       ["am": [2], "pm": [1]])
        // One activity: it marks one session only — the closest.
        XCTAssertEqual(marks(sessions, [act(1, today, "running", minutes: 55)]), ["pm": [1]])
        // An activity already in a log is never used again.
        XCTAssertEqual(marks(sessions, [act(1, today, "running", minutes: 55), act(2, today, "running", minutes: 28)], used: [1]), ["am": [2]])
        // One session, two activities: it takes one, the closest; the other stays for "Extra workout".
        XCTAssertEqual(marks([s("only", today, "run", 40)], [act(1, today, "running", minutes: 12), act(2, today, "running", minutes: 41)]),
                       ["only": [2]])
    }

    func testABrickTakesARideAndARunOrOneMultisport() throws {
        let ride = act(1, today, "cycling", minutes: 60, hour: 7, km: 30, hr: 130), run = act(2, today, "running", minutes: 20, hour: 8, km: 4, hr: 150)
        let got = GarminMark.marks(open: [s("brick", today, "brick", 80)], activities: [run, ride], today: today)
        XCTAssertEqual(got.map(\.key), ["brick"])
        let mark = try XCTUnwrap(got.first)
        XCTAssertEqual(mark.activities.map(\.id), [1, 2])
        XCTAssertEqual(mark.source, "garmin:1+2")
        XCTAssertEqual(GarminMark.ids(inSource: mark.source), [1, 2])
        XCTAssertEqual(mark.seconds, 80 * 60)
        XCTAssertEqual(mark.metres, 34_000)
        XCTAssertEqual(mark.avgHr ?? 0, 135, accuracy: 0.01, "weighted by time: 60 min at 130, 20 min at 150")
        let entry = try XCTUnwrap(GarminMark.entry(for: mark, sport: "brick"))
        XCTAssertEqual([entry.actualDuration, entry.actualDistance, entry.distanceUnit, entry.avgHr, entry.tickedFrom],
                       ["80", "34", "km", "135", "garmin:1+2"])
        // Only the ride: not the brick as planned — nothing is marked.
        XCTAssertTrue(marks([s("brick", today, "brick", 80)], [ride]).isEmpty)
        // A run recorded before the ride is not this brick.
        XCTAssertTrue(marks([s("brick", today, "brick", 80)], [ride, act(3, today, "running", minutes: 20, hour: 5)]).isEmpty)
        // One multisport recording marks it alone.
        XCTAssertEqual(marks([s("brick", today, "brick", 80)], [act(9, today, "multi_sport", minutes: 82), ride, run]), ["brick": [9]])
        // A brick and a plain run on one day: the brick takes its ride and run first, the plain run the other run.
        XCTAssertEqual(marks([s("brick", today, "brick", 80, row: 1), s("jog", today, "run", 30, row: 2)],
                             [ride, run, act(4, today, "running", minutes: 31, hour: 18)]), ["brick": [1, 2], "jog": [4]])
    }

    func testNoSuchSessionOtherDaysAndTheFutureMarkNothing() {
        let list = [act(1, today, "running", minutes: 40), act(2, "2030-01-09", "cycling", minutes: 60), act(3, "2030-01-11", "running", minutes: 40)]
        XCTAssertTrue(marks([s("swim", today, "swim", 40)], list).isEmpty, "a run on a day with only a swim planned stays for Extra workout")
        XCTAssertTrue(marks([s("run", "2030-01-08", "run", 40)], list).isEmpty, "another day")
        XCTAssertTrue(marks([s("tomorrow", "2030-01-11", "run", 40)], list).isEmpty, "never a day still to come")
        XCTAssertEqual(marks([s("wed", "2030-01-09", "bike", 60)], list), ["wed": [2]], "a past day is marked when he comes back")
        // Strength as since 2.17, through the same door.
        XCTAssertEqual(marks([s("gym", today, "strength", 45)], [act(7, today, "strength_training", minutes: 35)]), ["gym": [7]])
        XCTAssertEqual(GarminMark.firstDay(open: ["2029-11-01", "2029-12-20", today], today: today), "2029-12-20", "five weeks back at most")
        XCTAssertNil(GarminMark.firstDay(open: ["2029-11-01", "2030-01-11"], today: today))
    }

    func testASwimIsWrittenInMetresARunInKilometres() throws {
        let swim = try XCTUnwrap(GarminMark.entry(for: GarminMark.Mark(key: "s", activities: [act(1, today, "lap_swimming", minutes: 31.4, km: 1.5, hr: 121.6)]), sport: "swim"))
        XCTAssertEqual([swim.actualDuration, swim.actualDistance, swim.distanceUnit, swim.avgHr], ["31", "1500", "m", "122"])
        let run = try XCTUnwrap(GarminMark.entry(for: GarminMark.Mark(key: "r", activities: [act(2, today, "running", minutes: 44.6, km: 8.237)]), sport: "run"))
        XCTAssertEqual([run.actualDuration, run.actualDistance, run.distanceUnit, run.avgHr], ["45", "8.24", "km", nil])
        XCTAssertNil(GarminMark.entry(for: GarminMark.Mark(key: "x", activities: [act(3, today, "running", minutes: 0.2)]), sport: "run"))
        XCTAssertEqual(GarminMark.words(names: ["Thu run, 45m"]), "Marked from Garmin: Thu run, 45m.")
        XCTAssertEqual(GarminMark.words(names: ["a", "b", "c"]), "Marked from Garmin: 3 sessions.")
    }

    // MARK: - the plan: open sessions, marks, Undo

    private let run10 = "Weekly Schedules!4"
    private let bike12 = "Weekly Schedules!6"
    private let run13 = "Weekly Schedules!7"
    private let t0 = 1_789_000_000.0
    private func at(_ s: Double) -> Date { Date(timeIntervalSince1970: t0 + s) }

    private func base() throws -> PlanBook {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/plan", withExtension: "xlsx"))
        var book = try PlanImport.read(try Data(contentsOf: url), fileName: "plan.xlsx", today: "2026-09-16", now: at(0)).book
        // The invented workbook is a small one: give it every box his own plan has.
        for box in ["actualDistance", "avgHr", "rpe", "notes"] where book.mapping.columns[box] == nil {
            book.mapping.columns[box] = (book.mapping.columns.values.max() ?? 0) + 1
        }
        return book
    }
    private func log(_ book: inout PlanBook, _ key: String, _ s: Double, _ fill: (inout LogEntry) -> Void) throws {
        let w = try XCTUnwrap(book.session(key))
        var e = LogEntry(); fill(&e)
        try book.apply(QueuedEntry(workout: w, entry: e, now: at(s)), now: at(s))
    }
    private func text(_ book: PlanBook, _ key: String, _ field: String) -> String? { book.session(key)?.results[field]?.text }
    private func m(_ a: PlanBook, _ b: PlanBook) throws -> PlanBook { try BookMerge.merged(a, b) }
    private func isOpen(_ book: PlanBook, _ key: String, today: String = "2026-12-31") throws -> Bool {
        let w = try XCTUnwrap(book.session(key))
        return GarminMark.open(w, everLogged: book.stamps["log:" + key] != nil, waiting: false, today: today, oldest: "2026-01-01")
    }

    func testOnlyAnOpenSessionIsMarkedNeverHisOwnLogNorAfterUndoOrMissed() throws {
        var book = try base()
        let day = try XCTUnwrap(book.session(run13)?.dayKey)
        XCTAssertTrue(try isOpen(book, run13))
        XCTAssertFalse(try isOpen(book, run13, today: PlanView.addDays(day, -1)), "its day is still to come")
        XCTAssertTrue(try isOpen(book, run13, today: day))

        // Marked from Garmin: a log like any other, with its source.
        let mark = GarminMark.Mark(key: run13, activities: [GarminActivitySummary(id: 812, typeKey: "running", day: day, seconds: 2640, metres: 8100, avgHr: 141)])
        let entry = try XCTUnwrap(GarminMark.entry(for: mark, sport: "run"))
        try book.apply(QueuedEntry(workout: try XCTUnwrap(book.session(run13)), entry: entry, now: at(10)), now: at(10))
        XCTAssertEqual(text(book, run13, PlanBook.tickedFromField), "garmin:812")
        XCTAssertEqual(NeighbourRules.garminIdsUsed(book.sessions), [812])
        XCTAssertEqual(book.session(run13)?.logged, true)
        XCTAssertFalse(try isOpen(book, run13), "done: not marked again")

        // "Marked from Garmin · Undo" = Not done after all: it sticks.
        XCTAssertTrue(book.takeBack(run13, now: at(20)))
        XCTAssertEqual(book.session(run13)?.logged, false)
        XCTAssertFalse(try isOpen(book, run13), "taken back by him: never marked again")
        XCTAssertTrue(NeighbourRules.garminIdsUsed(book.sessions).isEmpty)

        // A session he logged by hand, and one he marked missed.
        try log(&book, bike12, 30) { $0.actualDuration = "60" }
        XCTAssertFalse(try isOpen(book, bike12))
        try log(&book, run10, 40) { $0.missed = true }
        XCTAssertFalse(try isOpen(book, run10))
    }

    // MARK: - two devices, one session: box by box

    func testNoteAndEffortAreKeptAndTheNewerNumberWins() throws {
        let start = try base()
        var phone = start, mac = start
        // The phone, offline: 45 minutes by hand, a note and an effort.
        try log(&phone, run13, 10) { $0.actualDuration = "45"; $0.notes = "Legs heavy, sun out"; $0.rpe = "6" }
        // Later the Mac, which has not seen it: one tap on Done, 50 minutes.
        try log(&mac, run13, 20) { $0.actualDuration = "50" }
        for joined in [try m(phone, mac), try m(mac, phone)] {
            XCTAssertEqual(text(joined, run13, "notes"), "Legs heavy, sun out", "the note is kept")
            XCTAssertEqual(text(joined, run13, "rpe"), "6", "the effort is kept")
            XCTAssertEqual(joined.session(run13)?.results["actualDuration"]?.number, mac.session(run13)?.results["actualDuration"]?.number,
                           "the newer number wins")
            XCTAssertEqual(joined.session(run13)?.logged, true)
            // Joined from both, it is neither side's own log: its mark is 1 ms after the later one, so an app that
            // knows a log only as a whole (2.52, 2.34) takes it as the newer log (OldRound253Tests).
            XCTAssertEqual(joined.stamps["log:" + run13].map(PlanBook.ms), mac.stamps["log:" + run13].map { PlanBook.ms($0) + 1 })
        }
        // The same whichever is named first, and joining twice is joining once.
        let one = try m(phone, mac), other = try m(mac, phone)
        XCTAssertEqual(try one.encoded(), try other.encoded())
        XCTAssertEqual(try m(one, one).encoded(), try one.encoded())
        XCTAssertEqual(try m(one, phone).encoded(), try one.encoded())
        XCTAssertEqual(try m(mac, one).encoded(), try one.encoded())
        XCTAssertTrue(BookMerge.takenAway(from: phone, to: one).isEmpty, "nothing he logged on the phone is gone")
    }

    func testAnEditOfOneBoxOnEachDeviceKeepsBoth() throws {
        var start = try base()
        try log(&start, run13, 5) { $0.actualDuration = "45"; $0.rpe = "4"; $0.avgHr = "150" }
        var phone = start, mac = start
        try log(&phone, run13, 10) { $0.rpe = "8" }                 // the phone: effort
        try log(&mac, run13, 20) { $0.notes = "Windy" }             // the Mac, later: a note
        let joined = try m(phone, mac)
        XCTAssertEqual(text(joined, run13, "rpe"), "8", "the Mac's later log mark does not bring its older effort back")
        XCTAssertEqual(text(joined, run13, "notes"), "Windy")
        XCTAssertEqual(text(joined, run13, "avgHr"), "150")
        XCTAssertEqual(try joined.encoded(), try m(mac, phone).encoded())
    }

    func testAnEmptiedBoxStaysEmptyAgainstAnOlderValueOnly() throws {
        var start = try base()
        try log(&start, run13, 5) { $0.actualDuration = "45"; $0.avgHr = "199"; $0.notes = "Strap slipped" }
        var phone = start, mac = start
        // He takes the wrong pulse out on the phone.
        try log(&phone, run13, 10) { $0.cleared = ["avgHr"] }
        XCTAssertNil(text(phone, run13, "avgHr"), "an emptied box is really emptied")
        XCTAssertEqual(text(phone, run13, "notes"), "Strap slipped")
        XCTAssertEqual(phone.session(run13)?.logged, true)
        // The Mac still holds the old pulse and changes something else later: the pulse stays out.
        try log(&mac, run13, 20) { $0.rpe = "5" }
        var joined = try m(phone, mac)
        XCTAssertNil(text(joined, run13, "avgHr"))
        XCTAssertEqual(text(joined, run13, "rpe"), "5")
        XCTAssertEqual(try joined.encoded(), try m(mac, phone).encoded())
        // A pulse typed AFTER the emptying comes in.
        try log(&mac, run13, 30) { $0.avgHr = "148" }
        joined = try m(joined, mac)
        XCTAssertEqual(text(joined, run13, "avgHr"), "148")
    }

    func testUndoOnOneDeviceAgainstALaterEditOnTheOtherAndTheOtherWayRound() throws {
        var start = try base()
        try log(&start, run13, 5) { $0.actualDuration = "45"; $0.notes = "First note" }
        // Undo first, then an edit elsewhere that had not seen it: the later edit stands, as a whole log.
        var phone = start, mac = start
        XCTAssertTrue(phone.takeBack(run13, now: at(10)))
        try log(&mac, run13, 20) { $0.rpe = "7" }
        var joined = try m(phone, mac)
        XCTAssertEqual(joined.session(run13)?.logged, true)
        XCTAssertEqual(text(joined, run13, "rpe"), "7")
        XCTAssertNotNil(text(joined, run13, "actualDuration"))
        XCTAssertNil(text(joined, run13, PlanBook.notDoneField))
        XCTAssertEqual(try joined.encoded(), try m(mac, phone).encoded())

        // An edit first (a new note), then Undo elsewhere: not done — and his newer note is kept.
        phone = start; mac = start
        try log(&mac, run13, 10) { $0.notes = "Second note, better" }
        XCTAssertTrue(phone.takeBack(run13, now: at(20)))
        joined = try m(phone, mac)
        XCTAssertEqual(joined.session(run13)?.logged, false, "the Undo is the later word")
        XCTAssertNil(text(joined, run13, "actualDuration"))
        XCTAssertNotNil(text(joined, run13, PlanBook.notDoneField))
        XCTAssertEqual(text(joined, run13, "notes"), "Second note, better")
        XCTAssertEqual(try joined.encoded(), try m(mac, phone).encoded())
        XCTAssertEqual(try m(joined, joined).encoded(), try joined.encoded())
    }

    func testAMissedMarkStillWinsOrLosesAsAWhole() throws {
        let start = try base()
        var phone = start, mac = start
        try log(&phone, run13, 10) { $0.actualDuration = "45"; $0.notes = "Good one" }
        try log(&mac, run13, 20) { $0.missed = true }
        let joined = try m(phone, mac)
        XCTAssertEqual(joined.session(run13)?.missed, true)
        XCTAssertNil(text(joined, run13, "notes"), "a missed mark carries only its own note")
        XCTAssertEqual(try joined.encoded(), try m(mac, phone).encoded())
    }

    func testWhatHeTypedBeatsWhatTheWatchFilledIn() throws {
        let start = try base()
        var phone = start, mac = start
        let day = try XCTUnwrap(start.session(run13)?.dayKey)
        // By hand on the phone; later the Mac, not knowing, marks it from Garmin.
        try log(&phone, run13, 10) { $0.actualDuration = "45"; $0.rpe = "6" }
        let mark = GarminMark.Mark(key: run13, activities: [GarminActivitySummary(id: 5, typeKey: "running", day: day, seconds: 2460, metres: 7900, avgHr: 139)])
        let entry = try XCTUnwrap(GarminMark.entry(for: mark, sport: "run"))
        try mac.apply(QueuedEntry(workout: try XCTUnwrap(mac.session(run13)), entry: entry, now: at(20)), now: at(20))
        let joined = try m(phone, mac)
        XCTAssertEqual(joined.session(run13)?.results["actualDuration"]?.number, phone.session(run13)?.results["actualDuration"]?.number,
                       "his 45 minutes, not the watch's 41")
        XCTAssertEqual(text(joined, run13, "rpe"), "6")
        XCTAssertEqual(text(joined, run13, "avgHr"), "139", "what only the watch knew is filled in")
        XCTAssertNotNil(text(joined, run13, "actualDistance"))
        XCTAssertEqual(NeighbourRules.garminIdsUsed(joined.sessions), [5], "the activity is used: it marks no other session")
        XCTAssertEqual(try joined.encoded(), try m(mac, phone).encoded())
    }

    func testAnOlderAppsLogStillJoinsSafelyAndItsMarksAreCarried() throws {
        var start = try base()
        try log(&start, run13, 5) { $0.actualDuration = "45"; $0.rpe = "4" }
        var phone = start, old = start
        try log(&phone, run13, 10) { $0.notes = "From the phone" }
        let named = LogMerge.family(run13, try XCTUnwrap(phone.stamps["log:" + run13]))
        XCTAssertNotNil(phone.stamps[named + LogMerge.baseBox], "box times are kept once one box is newer than the rest, named after the log's mark")
        XCTAssertEqual(phone.stamps[named + "notes"], at(10))
        // A device on 2.52 logs later: it moves the log mark and knows nothing of box times.
        let w = try XCTUnwrap(old.session(run13))
        var changed = w
        changed.results["rpe"] = ResultValue(text: "9", number: 9, date: nil)
        old.sessions = old.sessions.map { $0.key == run13 ? changed : $0 }
        old.stamps["log:" + run13] = at(20)
        let joined = try m(phone, old)
        XCTAssertEqual(text(joined, run13, "rpe"), "9", "the later log's number")
        XCTAssertEqual(text(joined, run13, "notes"), "From the phone", "and the note it never had is kept, not dropped")
        XCTAssertEqual(try joined.encoded(), try m(old, phone).encoded())
        // A plan from before 2.53 reads and joins exactly as it did: no box times appear by themselves.
        XCTAssertFalse(try m(start, start).stamps.keys.contains { $0.contains("#") })
        // The names of the box times are ones an older app carries along (not a session's own mark).
        XCTAssertTrue(phone.stamps.keys.filter { $0.contains("#") }.allSatisfy { $0.hasPrefix("log:" + run13 + "#") })
    }

    // MARK: - the log's own rules

    /* As the app saves: the change, then the marks by difference with the book before (Store.save). */
    private func appLog(_ book: inout PlanBook, _ key: String, _ s: Double, _ fill: (inout LogEntry) -> Void) throws {
        let old = book
        try log(&book, key, s, fill)
        book = book.stamped(after: old, now: at(s + 0.003))
    }
    private func watch(_ id: Int) -> (inout LogEntry) -> Void {
        { e in
            let mark = GarminMark.Mark(key: "x", activities: [GarminActivitySummary(id: id, typeKey: "running", day: "2026-09-13", seconds: 41 * 60, metres: 7900, avgHr: 139)])
            e = GarminMark.entry(for: mark, sport: "run")!
        }
    }

    func testAWatchMarkFromADeviceThatHadNotMetNeverBeatsHisUndoOrHisMissed() throws {
        let start = try base()
        // The phone: marked from Garmin, then Undo. The iPad never saw either and marks it from Garmin later.
        var phone = start, pad = start
        try appLog(&phone, run13, 10, watch(812))
        try appLog(&phone, run13, 20) { $0.notDone = true }
        try appLog(&pad, run13, 30, watch(812))
        for joined in [try m(phone, pad), try m(pad, phone)] {
            XCTAssertEqual(joined.session(run13)?.logged, false, "his Undo stands, however late the other device's mark")
            XCTAssertNil(joined.session(run13)?.results[PlanBook.tickedFromField])
        }
        // The same against Missed.
        var phone2 = start, pad2 = start
        try appLog(&phone2, run13, 20) { $0.missed = true; $0.notes = "Ill" }
        try appLog(&pad2, run13, 30, watch(812))
        XCTAssertEqual(try m(phone2, pad2).session(run13)?.missed, true)
        XCTAssertEqual(try m(pad2, phone2).session(run13)?.results["notes"]?.text, "Ill")
        // His own later log (by hand) still wins over an older Undo, as before.
        var mac = start
        try appLog(&mac, run13, 40) { $0.actualDuration = "38" }
        XCTAssertEqual(try m(phone, mac).session(run13)?.logged, true)
    }

    func testAfterUndoAndHisOwnLogAnOlderCopyBringsNothingBack() throws {
        var start = try base()
        try appLog(&start, run13, 5, watch(812))
        var phone = start
        let mac = start
        try appLog(&phone, run13, 10) { $0.notDone = true }
        try appLog(&phone, run13, 15) { $0.actualDuration = "30" }
        for joined in [try m(phone, mac), try m(mac, phone)] {
            let r = joined.session(run13)?.results ?? [:]
            XCTAssertEqual(r["actualDuration"]?.text, "30")
            XCTAssertNil(r["actualDistance"], "the watch's distance he took back stays away")
            XCTAssertNil(r["avgHr"])
            XCTAssertNil(r[PlanBook.tickedFromField])
        }
        // The time of the watch's mark does not move when he adds his effort later.
        var later = start
        let marked = try XCTUnwrap(later.tickedAt(run13))
        try appLog(&later, run13, 500) { $0.rpe = "6" }
        XCTAssertEqual(later.tickedAt(run13), marked)
        XCTAssertNil(phone.tickedAt(run13))
    }

    func testHisNoteAndEffortSavedWithTheWatchsNumbersAreHisOwnHand() throws {
        let start = try base()
        var phone = start, pad = start
        try appLog(&pad, run13, 10) { $0.actualDuration = "45"; $0.rpe = "4"; $0.notes = "Older note" }
        try appLog(&phone, run13, 20) { e in self.watch(5)(&e); e.rpe = "8"; e.notes = "New" }
        let r = try m(phone, pad).session(run13)?.results ?? [:]
        XCTAssertEqual(r["rpe"]?.text, "8", "the newer effort wins: an effort is never the watch's")
        XCTAssertEqual(r["notes"]?.text, "New")
        XCTAssertEqual(r["actualDuration"]?.text, "45", "a time he typed beats the watch's")
    }

    func testAnOlderAppCannotPairOneLogsBoxesWithAnotherLogsTimes() throws {
        var start = try base()
        try appLog(&start, run13, 5) { $0.actualDuration = "45"; $0.notes = "The first long note"; $0.avgHr = "150" }
        var phone = start, mac = start
        try appLog(&mac, run13, 8) { $0.notes = "Newer" }
        try appLog(&phone, run13, 9) { $0.rpe = "6" }
        XCTAssertEqual(try m(phone, mac).session(run13)?.results["notes"]?.text, "Newer", "two 2.53 devices: box by box")
        // What 2.52 does when the two meet: the later log whole, and of every mark it does not know the later of two.
        var old = phone
        for (k, t) in mac.stamps { old.stamps[k] = max(old.stamps[k] ?? t, t) }
        // The box times are named after their log's mark, so the phone's boxes keep the phone's times;
        // the Mac's lie beside them under the Mac's mark and are not read.
        let side = LogMerge.side(old.stamps, key: run13, results: old.session(run13)?.results ?? [:])
        XCTAssertEqual(side, LogMerge.side(phone.stamps, key: run13, results: phone.session(run13)?.results ?? [:]))
        XCTAssertEqual(side.time("rpe"), phone.stamps["log:" + run13])
        XCTAssertEqual(side.time("notes"), start.stamps["log:" + run13])
        XCTAssertEqual(try m(old, mac), try m(mac, old))
        // Box times whose check sum does not fit (a file touched by hand, a mark of the same millisecond): not believed.
        var bent = phone
        bent.stamps[LogMerge.family(run13, try XCTUnwrap(phone.stamps["log:" + run13])) + "notes"] = at(7)
        let plain = LogMerge.side(bent.stamps, key: run13, results: bent.session(run13)?.results ?? [:])
        XCTAssertTrue(plain.own.isEmpty)
        XCTAssertEqual(plain.base, plain.log)
    }

    func testOnePointThirtyIsAClockTime() {
        XCTAssertEqual(parseDuration("1.30"), 90 * 60)
        XCTAssertEqual(parseDuration("1,30"), 90 * 60)
        XCTAssertEqual(parseDuration("2.05"), 125 * 60)
        XCTAssertEqual(parseDuration("45,5"), 45.5 * 60, "one digit after the comma is still a part of a minute")
        XCTAssertEqual(parseDuration("1.75"), 1.75 * 60, "75 is no minute of an hour")
        XCTAssertEqual(parseDuration("45"), 45 * 60)
        XCTAssertEqual(parseDuration("1:30"), 90 * 60)
    }

    func testTheFormHandsAnEmptiedBoxOnAndOnlyWhatChanged() {
        let opened = ["actualDuration": "45", "avgHr": "199", "rpe": "", "notes": "x"]
        let now = ["actualDuration": "45", "avgHr": "", "rpe": "6", "notes": "x"]
        let changes = LogForm.changedOnly(now, openedWith: opened)
        XCTAssertEqual(changes, ["avgHr": "", "rpe": "6"])
        let entry = LogForm.entry(from: changes, distanceUnit: "km")
        XCTAssertEqual(entry.cleared, ["avgHr"])
        XCTAssertEqual(entry.rpe, "6")
        XCTAssertNil(entry.actualDuration)
        // It survives the waiting list on disk.
        let back = try? JSONDecoder().decode(LogEntry.self, from: JSONEncoder().encode(entry))
        XCTAssertEqual(back?.cleared, ["avgHr"])
    }

    func testTodayAsksHowHardOnceForTheNewestDoneSessionOfTodayOrYesterday() {
        let t = Date(timeIntervalSince1970: 1_900_000_000)
        func a(_ key: String, _ day: String, _ sport: String = "run", _ plus: Double = 0, effort: Bool = false) -> LogPick.Asked {
            LogPick.Asked(key: key, day: day, sport: sport, at: t.addingTimeInterval(plus), hasEffort: effort)
        }
        let done = [a("old", "2030-01-07"), a("yesterday", "2030-01-09"), a("morning", today, "swim", 10), a("evening", today, "run", 500),
                    a("stretch", today, "mobility", 900), a("answered", today, "bike", 800, effort: true)]
        XCTAssertEqual(LogPick.effortAsk(done, skipped: [], today: today), "evening")
        XCTAssertEqual(LogPick.effortAsk(done, skipped: ["evening"], today: today), "morning", "skipped: asked once, never again")
        XCTAssertEqual(LogPick.effortAsk(done, skipped: ["evening", "morning"], today: today), "yesterday")
        XCTAssertNil(LogPick.effortAsk(done, skipped: ["evening", "morning", "yesterday"], today: today), "an older day is never asked about")
    }

    func testThePicksAndTheLineAboveSave() {
        XCTAssertEqual(LogPick.minutes("1:15"), 75)
        XCTAssertEqual(LogPick.minutes("45"), 45)
        XCTAssertNil(LogPick.minutes("abc"))
        XCTAssertEqual(LogPick.timeText(hours: 1, minutes: 5), "65")
        XCTAssertEqual([LogPick.timeWords(45), LogPick.timeWords(65), LogPick.timeWords(120)], ["45 min", "1 h 05 min", "2 h"])
        XCTAssertEqual(LogPick.kmText(km: 8, tenths: 2), "8.2")
        XCTAssertEqual(LogPick.kmText(km: 10, tenths: 0), "10")
        XCTAssertEqual(LogPick.kmParts(8.24).km, 8); XCTAssertEqual(LogPick.kmParts(8.24).tenths, 2)
        XCTAssertEqual(LogPick.kmParts(9.96).km, 10); XCTAssertEqual(LogPick.kmParts(9.96).tenths, 0)
        XCTAssertEqual(LogPick.metreChoice(1512), 1500)
        XCTAssertEqual(LogPick.distanceWords("8,24", unit: "km"), "8.24 km")
        XCTAssertEqual(LogPick.effortSteps.map(\.word), ["Easy", "Steady", "Firm", "Hard", "All out"])
        XCTAssertEqual(LogPick.effortSteps.map(\.figure), [2, 4, 6, 8, 10])
        XCTAssertEqual((1...10).map { LogPick.effortStep(String($0))?.word },
                       ["Easy", "Easy", "Steady", "Steady", "Firm", "Firm", "Hard", "Hard", "All out", "All out"])
        XCTAssertNil(LogPick.effortStep(""))
        XCTAssertEqual(LogPick.effortWords("7"), "Hard \u{00B7} 7 of 10")

        let pulse = FormField(id: "maxHr", label: "Highest pulse", unit: "bpm", placeholder: "", keys: .digits, hint: "")
        let pace = FormField(id: "avgPace", label: "Pace", unit: "min/km", placeholder: "", keys: .text, hint: "")
        XCTAssertNil(LogPick.problem(pulse, ""))
        XCTAssertNil(LogPick.problem(pulse, "172"))
        XCTAssertEqual(LogPick.problem(pulse, "17x"), "Not a number.")
        XCTAssertNil(LogPick.problem(pace, "4:52"))
        XCTAssertNotNil(LogPick.problem(pace, "fast"))

        let fields = [FormField(id: "actualDuration", label: "Time", unit: "", placeholder: "", keys: .text, hint: ""),
                      FormField(id: "actualDistance", label: "Distance", unit: "km", placeholder: "", keys: .decimal, hint: ""),
                      FormField(id: "avgHr", label: "Average pulse", unit: "bpm", placeholder: "", keys: .digits, hint: ""),
                      FormField(id: "rpe", label: "Effort", unit: "1 to 10", placeholder: "", keys: .digits, hint: "")]
        XCTAssertEqual(LogPick.summary(changes: ["actualDuration": "65", "avgHr": "", "rpe": "6", "actualDistance": "8.2"], fields: fields, distanceUnit: "km"),
                       "Saves: time 1 h 05 min \u{00B7} distance 8.2 km \u{00B7} average pulse removed \u{00B7} effort Firm 6")
        XCTAssertNil(LogPick.summary(changes: [:], fields: fields, distanceUnit: "km"))
        XCTAssertEqual(LogForm.labels["rpe"], "Effort")
    }
}
