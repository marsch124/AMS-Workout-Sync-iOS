import XCTest
@testable import WorkoutCore

/*
 * 2.53, fix round after the second reviewer (findings 1 and 2).
 *
 * 1. Devices on 2.52 and 2.34 stay in the round. They know a log only as a
 *    whole and settle two copies with their own rule (`OldBookMerge`, a copy of
 *    main's). A log 2.53 joins box by box must be the one that rule picks too,
 *    on every device, whichever way round they meet — else the plan is written
 *    again at every meeting and two devices show different numbers.
 * 2. A box he emptied by hand stays empty against a value a watch filled in,
 *    however late; his own later typing still comes in.
 *
 * Invented data only.
 */
final class OldRound253Tests: XCTestCase {
    private let run13 = "Weekly Schedules!7"
    private let bike12 = "Weekly Schedules!6"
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

    /* One device with its own copy of the plan; `old` = it runs 2.52 or 2.34. */
    private struct Device { var name: String; var book: PlanBook; var old = false }

    /* Box times an older app never writes: it only carries the ones it was given. */
    private func asOld(_ d: inout Device, _ key: String, _ change: (inout PlanBook) throws -> Void) rethrows {
        let start = "log:" + key + "#"
        let carried = d.book.stamps.filter { $0.key.hasPrefix(start) }
        try change(&d.book)
        guard d.old else { return }
        for k in d.book.stamps.keys where k.hasPrefix(start) { d.book.stamps[k] = nil }
        for (k, t) in carried { d.book.stamps[k] = t }
    }
    private func log(_ d: inout Device, _ key: String, _ s: Double, _ fill: (inout LogEntry) -> Void) throws {
        let w = try XCTUnwrap(d.book.session(key))
        var e = LogEntry(); fill(&e)
        try asOld(&d, key) { try $0.apply(QueuedEntry(workout: w, entry: e, now: at(s)), now: at(s)) }
    }
    private func watch(_ id: Int, minutes: Double = 41) -> (inout LogEntry) -> Void {
        { e in
            let mark = GarminMark.Mark(key: "x", activities: [GarminActivitySummary(id: id, typeKey: "running", day: "2026-09-13",
                                                                                     seconds: minutes * 60, metres: 7900, avgHr: 141)])
            e = GarminMark.entry(for: mark, sport: "run")!
        }
    }

    /* One meeting with iCloud, each device by its own version's rule. True when the device wrote the plan file. */
    private func meet(_ d: inout Device, _ cloud: inout PlanBook) -> Bool {
        let j = d.old ? OldBookMerge.join(local: d.book, cloud: [cloud], cloudFileThere: true)
                      : BookMerge.join(local: d.book, cloud: [cloud], cloudFileThere: true)
        XCTAssertNil(j.refused)
        d.book = j.book
        if j.changesCloud { cloud = j.book }
        return j.changesCloud
    }
    /* Every device meets iCloud in turn, `n` times over. Who wrote the file, in order. */
    private func rounds(_ ds: inout [Device], _ cloud: inout PlanBook, _ n: Int) -> [String] {
        var wrote: [String] = []
        for _ in 0..<n { for i in ds.indices where meet(&ds[i], &cloud) { wrote.append(ds[i].name) } }
        return wrote
    }
    private func text(_ book: PlanBook, _ key: String, _ field: String) -> String? { book.session(key)?.results[field]?.text }
    private func minutes(_ book: PlanBook, _ key: String) -> Double? { book.session(key)?.results["actualDuration"]?.number }
    private func ms(_ book: PlanBook, _ key: String) -> Int64? { book.stamps["log:" + key].map(PlanBook.ms) }

    // MARK: - 1. the older rule picks the joined log

    /* The reviewer's example: "Mark done · 35m" on the phone, the same session marked from Garmin with 41 on an older device. */
    private func thirtyFiveAndFortyOne() throws -> (phone: Device, pad: Device, start: PlanBook) {
        let start = try base()
        var phone = Device(name: "phone", book: start), pad = Device(name: "pad", book: start, old: true)
        try log(&phone, run13, 10) { $0.actualDuration = "35" }
        try log(&pad, run13, 20, watch(5))
        return (phone, pad, start)
    }

    func testTheOlderRulePicksTheJoinedLogWhicheverWayRoundTheyMeet() throws {
        let (phone, pad, _) = try thirtyFiveAndFortyOne()
        let joined = try BookMerge.merged(phone.book, pad.book)
        XCTAssertEqual(minutes(joined, run13), 35, "his 35 minutes, not the watch's 41")
        XCTAssertEqual(text(joined, run13, "avgHr"), "141", "what only the watch knew is filled in")
        XCTAssertEqual(ms(joined, run13), ms(pad.book, run13)! + 1, "not the later side's own log: its mark is 1 ms later")
        // The join is the same whichever side is "mine", and joining it with either side again changes nothing.
        XCTAssertEqual(try joined.encoded(), try BookMerge.merged(pad.book, phone.book).encoded())
        XCTAssertEqual(try BookMerge.merged(joined, phone.book).encoded(), try joined.encoded())
        XCTAssertEqual(try BookMerge.merged(pad.book, joined).encoded(), try joined.encoded())
        // What 2.52 and 2.34 do with it: against either copy, either way round, the joined log.
        for copy in [phone.book, pad.book] {
            for old in [try OldBookMerge.merged(copy, joined), try OldBookMerge.merged(joined, copy)] {
                XCTAssertEqual(old.session(run13)?.results, joined.session(run13)?.results)
                XCTAssertEqual(ms(old, run13), ms(joined, run13))
            }
        }
        // Before the fix it kept the pad's mark, and the older rule settled the equal mark by length: 41 again.
    }

    func testTheSameMarkOnTwoDifferentLogsIsNeverLeftToTheLongerOne() throws {
        let start = try base()
        var phone = Device(name: "phone", book: start), pad = Device(name: "pad", book: start, old: true)
        try log(&phone, run13, 20) { $0.actualDuration = "35" }
        try log(&pad, run13, 20) { $0.actualDuration = "41"; $0.notes = "A long note that makes this copy the longer one" }
        XCTAssertEqual(ms(phone.book, run13), ms(pad.book, run13), "logged in the same millisecond")
        let joined = try BookMerge.merged(phone.book, pad.book)
        XCTAssertEqual(ms(joined, run13), ms(pad.book, run13)! + 1)
        XCTAssertEqual(try joined.encoded(), try BookMerge.merged(pad.book, phone.book).encoded())
        for copy in [phone.book, pad.book] {
            XCTAssertEqual(try OldBookMerge.merged(copy, joined).session(run13)?.results, joined.session(run13)?.results)
            XCTAssertEqual(try OldBookMerge.merged(joined, copy).session(run13)?.results, joined.session(run13)?.results)
        }
    }

    func testTheLaterSidesOwnLogKeepsItsMark() throws {
        // Nothing to join in: the later log as it stands. No new mark, so nothing is written for nothing.
        let start = try base()
        var phone = Device(name: "phone", book: start), mac = Device(name: "mac", book: start)
        try log(&phone, run13, 10) { $0.actualDuration = "45" }
        mac.book = phone.book
        try log(&mac, run13, 20) { $0.rpe = "6" }
        let joined = try BookMerge.merged(phone.book, mac.book)
        XCTAssertEqual(ms(joined, run13), ms(mac.book, run13))
        XCTAssertEqual(try joined.encoded(), try BookMerge.merged(mac.book, mac.book).encoded())
    }

    func testARoundWithAnOlderDeviceComesToRestAndMeetingThreeMoreTimesChangesNothing() throws {
        let (phone, pad, start) = try thirtyFiveAndFortyOne()
        var cloud = start
        var ds = [phone, pad]
        _ = rounds(&ds, &cloud, 2)
        let rest = try cloud.encoded()
        XCTAssertEqual(rounds(&ds, &cloud, 3), [], "three more meetings each: nobody writes the plan again")
        XCTAssertEqual(try cloud.encoded(), rest)
        XCTAssertEqual(ds.map { minutes($0.book, run13) }, [35, 35], "and both show the same number")
        XCTAssertEqual(ds[0].book.session(run13)?.results, ds[1].book.session(run13)?.results)

        // He goes on in the log on the phone — effort, a note, a second note, the pulse taken out: each time
        // the phone writes once, the older device takes it and writes nothing, and the box times stay readable.
        let steps: [(inout LogEntry) -> Void] = [{ $0.rpe = "6" }, { $0.notes = "Windy" }, { $0.notes = "Windy, then calm" }, { $0.cleared = ["avgHr"] }]
        for (i, step) in steps.enumerated() {
            try log(&ds[0], run13, 100 + Double(i), step)
            XCTAssertEqual(rounds(&ds, &cloud, 3), ["phone"], "change \(i)")
            XCTAssertEqual(ds[1].book.session(run13)?.results, ds[0].book.session(run13)?.results)
        }
        XCTAssertNil(text(ds[1].book, run13, "avgHr"))
        let side = LogMerge.side(ds[1].book.stamps, key: run13, results: ds[1].book.session(run13)?.results ?? [:])
        XCTAssertNotNil(side.emptied("avgHr"), "the older device's copy still says when the pulse was taken out")
        XCTAssertEqual(side.time("rpe"), at(100), "and when the effort was written")
    }

    func testThreeDevicesTwoOfThemOlderEndOnTheSameNumbers() throws {
        // His round: the iPhone on 2.53, the Mac still on 2.52, the iPad on 2.34. All three touch one session apart.
        let start = try base()
        for order in [[0, 1, 2], [2, 1, 0], [1, 2, 0], [2, 0, 1]] {
            var cloud = start
            var all = [Device(name: "phone", book: start), Device(name: "mac", book: start, old: true), Device(name: "pad", book: start, old: true)]
            try log(&all[0], run13, 10) { $0.actualDuration = "35"; $0.rpe = "6" }
            try log(&all[1], run13, 20, watch(5))
            try log(&all[2], run13, 30) { $0.actualDuration = "38"; $0.notes = "From the iPad" }
            var ds = order.map { all[$0] }
            _ = rounds(&ds, &cloud, 3)
            XCTAssertEqual(rounds(&ds, &cloud, 3), [], "at rest, order \(order)")
            let shown = ds.map { $0.book.session(run13)?.results }
            XCTAssertEqual(shown[0], shown[1]); XCTAssertEqual(shown[1], shown[2])
            XCTAssertEqual(minutes(ds[0].book, run13), 38, "the latest time he typed, order \(order)")
            XCTAssertEqual(text(ds[0].book, run13, "notes"), "From the iPad")
        }
    }

    /* A small generator with a seed: the same histories on every run. */
    private struct Dice {
        var s: UInt64
        mutating func roll(_ n: Int) -> Int {
            s = s &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((s >> 33) % UInt64(n))
        }
    }

    func testRandomHistoriesOfTwoAndThreeDevicesOldAndNewAlwaysComeToRest() throws {
        var start = try base()
        start.sessions = start.sessions.filter { [run13, bike12].contains($0.key) }   // two sessions: quick
        var dice = Dice(s: 253)
        for history in 0..<240 {
            let n = 2 + dice.roll(2)
            var ds = (0..<n).map { Device(name: "d\($0)", book: start, old: dice.roll(2) == 0) }
            ds[dice.roll(n)].old = false                                              // at least one on 2.53
            var cloud = start
            // A history has either two devices writing in the same millisecond now and then, or marks from the watch —
            // not both: a watch's mark and something typed elsewhere in that same millisecond cannot be told apart
            // (a box counts as the watch's when it is exactly as old as the watch's source). With watch marks every
            // device has its own tenth of a second.
            let sameMoments = dice.roll(2) == 0
            var tick = 10.0
            for _ in 0..<(8 + dice.roll(8)) {
                let i = dice.roll(n), key = dice.roll(4) == 0 ? bike12 : run13
                if dice.roll(3) != 0 { tick += 1 }
                let t = tick + (sameMoments ? 0 : Double(i) * 0.1)
                let w = try XCTUnwrap(ds[i].book.session(key))
                switch dice.roll(10) {
                case 0: let v = ["35", "41", "52"][dice.roll(3)]; try log(&ds[i], key, t) { $0.actualDuration = v }
                case 1: let v = ["Windy", "Legs heavy", "Fine"][dice.roll(3)]; try log(&ds[i], key, t) { $0.notes = v }
                case 2: let v = ["4", "6", "8"][dice.roll(3)]; try log(&ds[i], key, t) { $0.rpe = v }
                case 3: let v = ["139", "150"][dice.roll(2)]; try log(&ds[i], key, t) { $0.avgHr = v }
                case 4:
                    let v = ["avgHr", "actualDuration", "notes"][dice.roll(3)]
                    if !ds[i].old, w.logged, !w.missed { try log(&ds[i], key, t) { $0.cleared = [v] } }
                case 5:
                    let id = 5 + dice.roll(2)
                    if !sameMoments, w.results.isEmpty, ds[i].book.stamps["log:" + key] == nil { try log(&ds[i], key, t, watch(id)) }
                case 6: let now = at(t); asOld(&ds[i], key) { _ = $0.takeBack(key, now: now) }
                case 7: if !w.logged { try log(&ds[i], key, t) { $0.missed = true; $0.notes = "Ill" } }
                case 8:
                    // Second fix round: after "Not done after all" he saves the log form himself with the watch's
                    // numbers in (a 2.53 device only) — now and then with an effort, which travels right after.
                    let id = 5 + dice.roll(2), effort = dice.roll(2) == 0
                    if !sameMoments, !ds[i].old, w.results[PlanBook.notDoneField] != nil {
                        try log(&ds[i], key, t, watch(id))
                        if effort { try log(&ds[i], key, t) { $0.rpe = "7" } }
                    }
                default: _ = meet(&ds[i], &cloud)
                }
            }
            // Two copies as they stand, by the 2.53 rule: the same either way round, joining again changes nothing,
            // and the older rule takes the joined log against either copy, either way round.
            let a = ds[0].book, b = ds[1].book
            let j = try BookMerge.merged(a, b)
            XCTAssertEqual(try j.encoded(), try BookMerge.merged(b, a).encoded(), "history \(history): either way round")
            XCTAssertEqual(try BookMerge.merged(j, a).encoded(), try j.encoded(), "history \(history): joined again with mine")
            XCTAssertEqual(try BookMerge.merged(b, j).encoded(), try j.encoded(), "history \(history): joined again with theirs")
            for key in [run13, bike12] {
                for copy in [a, b] {
                    for old in [try OldBookMerge.merged(copy, j), try OldBookMerge.merged(j, copy)] {
                        XCTAssertEqual(old.session(key)?.results, j.session(key)?.results, "history \(history): the older rule picks the joined log")
                        XCTAssertEqual(ms(old, key), ms(j, key), "history \(history)")
                    }
                }
            }
            // The round: everybody meets iCloud until it is quiet, then three more times.
            _ = rounds(&ds, &cloud, 4)
            XCTAssertEqual(rounds(&ds, &cloud, 3), [], "history \(history): at rest nobody writes the plan again")
            for key in [run13, bike12] {
                for d in ds.dropFirst() {
                    XCTAssertEqual(d.book.session(key)?.results, ds[0].book.session(key)?.results, "history \(history): the same numbers on every device")
                }
            }
        }
    }

    // MARK: - 2. a box he emptied stays empty against the watch

    func testABoxHeEmptiedStaysEmptyAgainstALaterMarkFromTheWatch() throws {
        // The phone: marked from Garmin; he takes the pulse out. The Mac, which has not met iCloud, marks the
        // same session from Garmin a minute later.
        let start = try base()
        var phone = Device(name: "phone", book: start), mac = Device(name: "mac", book: start)
        try log(&phone, run13, 10, watch(5))
        try log(&phone, run13, 15) { $0.cleared = ["avgHr"] }
        try log(&mac, run13, 75, watch(5))
        XCTAssertEqual(text(mac.book, run13, "avgHr"), "141")
        // Both ways round (the emptied side named first, and second).
        let one = try BookMerge.merged(phone.book, mac.book), other = try BookMerge.merged(mac.book, phone.book)
        for joined in [one, other] {
            XCTAssertNil(text(joined, run13, "avgHr"), "the pulse he took out does not come back with the later mark")
            XCTAssertEqual(minutes(joined, run13), 41)
            XCTAssertEqual(joined.session(run13)?.logged, true)
        }
        XCTAssertEqual(try one.encoded(), try other.encoded())
        XCTAssertEqual(try BookMerge.merged(one, mac.book).encoded(), try one.encoded(), "and it stays out when the Mac's copy comes again")
        // Before the fix only the time decided: 141 was back on every device.
    }

    func testHisOwnLaterTypingStillComesIntoAnEmptiedBox() throws {
        let start = try base()
        var phone = Device(name: "phone", book: start)
        try log(&phone, run13, 10, watch(5))
        var mac = Device(name: "mac", book: phone.book)
        try log(&phone, run13, 15) { $0.cleared = ["avgHr"] }
        // On the Mac he types a pulse himself, later.
        try log(&mac, run13, 75) { $0.avgHr = "148" }
        for joined in [try BookMerge.merged(phone.book, mac.book), try BookMerge.merged(mac.book, phone.book)] {
            XCTAssertEqual(text(joined, run13, "avgHr"), "148", "what he typed after the emptying counts")
        }
        // Typed BEFORE the emptying: it stays out, as before.
        var early = Device(name: "mac", book: start)
        try log(&early, run13, 5) { $0.actualDuration = "41"; $0.avgHr = "150" }
        var later = Device(name: "phone", book: early.book)
        try log(&later, run13, 15) { $0.cleared = ["avgHr"] }
        for joined in [try BookMerge.merged(early.book, later.book), try BookMerge.merged(later.book, early.book)] {
            XCTAssertNil(text(joined, run13, "avgHr"))
        }
    }
}
