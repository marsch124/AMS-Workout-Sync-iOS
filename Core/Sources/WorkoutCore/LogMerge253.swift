import Foundation

/*
 * 2.53 — one session logged on two devices: joined box by box.
 *
 * Until 2.52 a log was one piece with one mark: when the iPhone and the Mac both
 * wrote the same session, the later one replaced the WHOLE log — his note and
 * his effort were gone on every device. Now each box keeps its own time and the
 * newer one wins box by box, so a note typed on one device and a number on the
 * other both stay.
 *
 * Nothing new in the plan's stored shape: the times live in the `stamps` list
 * the plan already has, under names an older app carries along untouched
 * (it keeps every mark it does not know, the later of two):
 *
 *   log:<session>                the log's own mark, as before
 *   log:<session>#<mark>:*       the time of every box that has no time of its own
 *   log:<session>#<mark>:<box>   one box's own time; for a box that is empty: when it was emptied
 *   log:<session>#<mark>:=       a check sum of the boxes and their times (not a time: a small number kept as one)
 *
 * <mark> is the log's own mark in whole milliseconds: the box times are named after
 * the log they belong to, and they are believed only while the log's mark is still
 * that one AND the check sum fits. An older app that logs moves the log mark and
 * writes no box times under the new one: every box then counts as written at the
 * log mark — exactly what the older app meant. A log with no box times at all
 * (every log before 2.53) reads the same way.
 *
 * Older apps in the round (2.52 and 2.34 know a log only as a whole: the later mark
 * wins; the same mark is settled by length, then A–Z; of every mark they do not
 * know they keep the later of two, and they never drop one):
 *   - One mark never stands for two different logs. A joined log keeps the later
 *     side's mark only when it IS that side's log, box for box and time for time.
 *     Otherwise its mark is 1 ms later: every older app then takes the joined log
 *     as the newer one, and every 2.53 device gives it that same mark. Without this
 *     an older app could keep its own copy at the same mark, and the two would write
 *     the plan over each other at every meeting.
 *   - Because the names hold the mark, "the later of two" can never pair one log's
 *     boxes with another log's times. Box times of a mark that is no longer the
 *     log's are never read — and never taken out, here or in the join: an older app
 *     would bring them back and the plan would be written again at every meeting.
 *     (A few short marks per changed log; a later version may clear them once no
 *     device older than 2.53 is in the round.)
 *
 * Rules (the same answer whichever copy is named first; joining twice is joining once):
 *   - both sides hold a done log: box by box, the later time wins; a box one side never
 *     had is kept; an emptied box stays empty against an OLDER value — and against a
 *     value a watch or a neighbour app filled in, however late: what he took out by
 *     hand, a tick does not put back (his own later typing does);
 *   - what he typed beats what a watch or a neighbour app filled in at the same box
 *     (a note and an effort are always his own: no watch knows them);
 *   - anything else (one side missed, taken back with "Not done after all", or without a
 *     log): the later log wins as a whole, as before — but his newer note is still kept
 *     when neither side is marked missed, and what either side emptied stays known, so
 *     a third, older copy cannot bring those boxes back;
 *   - a mark a watch or a neighbour app made by itself never beats his own "Not done
 *     after all" or his Missed, however late it comes (a device that had not yet met
 *     iCloud may mark what he already took back elsewhere);
 *   - but a log he saved himself AFTER that "Not done after all" is his own hand and the
 *     later word, also when it holds only the watch's numbers (the log form fills them
 *     in): it stays done, with its numbers, on every device. It is known by the time
 *     the taken-back mark was emptied, which only his own saving does — no watch and
 *     no neighbour app ever marks a session he took back. A later "Not done after all"
 *     still takes it back;
 *   - 2.61: a Missed he took back with Undo is withdrawn the same way: it stands neither against a watch's
 *     mark nor against a log made on another device, and an older copy of that Missed cannot bring it back.
 */

struct LogSide: Equatable {
    var results: [String: ResultValue]
    /* The log's mark; nil when this side never logged the session. */
    var log: Date?
    /* The time of boxes without their own; equals `log` when the box times are not believed. */
    var base: Date?
    /* Believed box times: a filled box's own time, an empty box's time of emptying. */
    var own: [String: Date]

    /* When a box that is filled was written. */
    func time(_ field: String) -> Date { own[field] ?? base ?? log ?? .distantPast }
    /* When a box that is empty was emptied; nil when it was never filled here. */
    func emptied(_ field: String) -> Date? { results[field] == nil ? own[field] : nil }
    /* A box a tick filled in (Garmin, Workout Companion, Magic Morning), not his own hand: written together with the tick's source. */
    func byTick(_ field: String) -> Bool {
        guard field != "notes", field != "rpe" else { return false }   // always his own hand
        return results[PlanBook.tickedFromField] != nil && results[field] != nil && time(field) == time(PlanBook.tickedFromField)
    }
    /*
     * The log as a whole is a tick and nothing after it: nothing in it was written or emptied later than
     * the tick's source. (Not "the source is as late as the log's mark": a joined log's mark can be 1 ms
     * later than everything in it.)
     */
    var tickOnly: Bool {
        guard results[PlanBook.tickedFromField] != nil, log != nil else { return false }
        let tick = time(PlanBook.tickedFromField)
        return results.keys.allSatisfy { time($0) <= tick } && own.allSatisfy { results[$0.key] != nil || $0.value <= tick }
    }
    /*
     * When he logged this session again himself after a "Not done after all": the time the taken-back mark
     * was emptied. Only his own saving empties it (PlanBook.apply) — a watch or a neighbour app never marks
     * a session he took back (NeighbourRules.openForATick, GarminMark.open). Nil when he never did.
     */
    var loggedAgain: Date? { emptied(PlanBook.notDoneField) }
    /* 2.61: nothing is logged and his Missed was taken back with Undo: as good as never logged. */
    var withdrawn: Bool { results.isEmpty && loggedAgain != nil }
    /* He logged it again himself at or after `t`: what was taken back or emptied until then is answered by his own hand. */
    func answers(_ t: Date) -> Bool { loggedAgain.map { $0 >= t } ?? false }
}

struct LogJoined: Equatable {
    var results: [String: ResultValue]
    var log: Date?
    /* The time of every filled box, and of every box emptied on purpose. */
    var times: [String: Date]
}

enum LogMerge {
    /* Two names in a log's box times that are no box: the shared time, and the check sum. */
    static let baseBox = "*"
    static let sumBox = "="

    /* How the names of one log's box times begin: the session, and the log mark (whole ms) they belong to. */
    static func family(_ key: String, _ log: Date) -> String { "log:" + key + "#" + String(PlanBook.ms(log)) + ":" }

    /*
     * The check sum of a log's boxes and their times, kept as a mark (whole seconds, always far in the past,
     * so nothing that looks for the newest mark ever sees it). The same on every device: no hasher with a seed.
     */
    static func sum(_ results: [String: ResultValue], base: Date, own: [String: Date]) -> Date {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        func eat(_ bytes: some Sequence<UInt8>) { for b in bytes { h = (h ^ UInt64(b)) &* 0x0000_0100_0000_01b3 } }
        func ms(_ t: Date) -> String { String(Int64((t.timeIntervalSince1970 * 1000).rounded())) }
        eat(PlanBook.bytes(results)); eat([0])
        eat(ms(base).utf8); eat([0])
        for f in own.keys.sorted() { eat(f.utf8); eat([1]); eat(ms(own[f]!).utf8); eat([0]) }
        return Date(timeIntervalSince1970: Double(h & 0x3fff_ffff))
    }

    /* Every box a log can have: the plan's result boxes and the two the app keeps for itself. */
    static func boxes(_ more: [String: ResultValue]...) -> Set<String> {
        var out = Set(Fields.resultFields)
        out.insert(PlanBook.tickedFromField)
        out.insert(PlanBook.notDoneField)
        for m in more { out.formUnion(m.keys) }
        return out
    }

    // MARK: reading one side

    static func side(_ stamps: [String: Date], key: String, results: [String: ResultValue]) -> LogSide {
        let lk = "log:" + key
        let log = stamps[lk] ?? (results.isEmpty ? nil : stamps[key])
        let plain = LogSide(results: results, log: log, base: log, own: [:])
        // Only the box times named after the log's mark as it is now.
        guard let log else { return plain }
        let named = family(key, log)
        guard let base = stamps[named + baseBox] else { return plain }
        var own: [String: Date] = [:]
        for f in boxes(results) { if let t = stamps[named + f] { own[f] = t } }
        guard stamps[named + sumBox] == sum(results, base: base, own: own) else { return plain }
        return LogSide(results: results, log: log, base: base, own: own)
    }

    // MARK: writing the times back

    /*
     * One way to write a log's box times, so equal logs give equal marks on every device: nothing at
     * all when every filled box is as old as the log mark and no box was emptied; else the oldest time
     * as the shared one and a time of its own for every box that differs. The names hold the log's mark.
     * Box times named after an earlier mark of this log are left where they are (see the top of the file).
     */
    static func write(_ joined: LogJoined, into stamps: inout [String: Date], key: String) {
        guard let log = joined.log else { return }
        // A time is never later than the log's own mark, and a filled box without one is as old as the log.
        func time(_ f: String) -> Date { min(joined.times[f] ?? log, log) }
        let filled = joined.results.keys.map(time)
        // Only the boxes `side` reads back, so what is written and what is read always agree.
        let known = boxes(joined.results)
        let emptied = joined.times.keys.filter { joined.results[$0] == nil && known.contains($0) }
        if emptied.isEmpty && filled.allSatisfy({ $0 == log }) { return }
        let base = filled.min() ?? log
        var own: [String: Date] = [:]
        for f in joined.results.keys where time(f) != base { own[f] = time(f) }
        for f in emptied { own[f] = time(f) }
        let named = family(key, log)
        stamps[named + baseBox] = base
        for (f, t) in own { stamps[named + f] = t }
        stamps[named + sumBox] = sum(joined.results, base: base, own: own)
    }

    // MARK: joining two sides

    private static func bytes(_ v: ResultValue?) -> Data { PlanBook.bytes(v) }
    private static func later(_ x: Date?, _ y: Date?) -> Date? {
        guard let x else { return y }
        guard let y else { return x }
        return max(x, y)
    }
    private static func done(_ r: [String: ResultValue], _ mapping: Mapping) -> Bool {
        Plan.isLogged(r) && !missed(r, mapping)
    }
    private static func missed(_ r: [String: ResultValue], _ mapping: Mapping) -> Bool {
        r["done"].map { normalise($0.text) == normalise(mapping.missedValue) } ?? false
    }

    /* He took it back himself, or marked it missed. */
    private static func refused(_ r: [String: ResultValue], _ mapping: Mapping) -> Bool {
        r[PlanBook.notDoneField] != nil || missed(r, mapping)
    }
    /*
     * A done log against his own no. True: the done log stands. False: his no stands. Nil: neither rule
     * speaks (not such a pair, or a log with his own later typing in it) — the later log wins, as before.
     *   - He saved the log himself at or after that very "Not done after all": it stands, whatever the two
     *     marks say (a join can move a mark 1 ms on; the times of the taken-back mark itself are compared).
     *   - Else a tick and nothing after it never beats his no, however late it comes.
     */
    private static func doneAgainstNo(_ d: LogSide, _ no: LogSide, _ mapping: Mapping) -> Bool? {
        guard done(d.results, mapping), refused(no.results, mapping) else { return nil }
        if no.results[PlanBook.notDoneField] != nil, d.answers(no.time(PlanBook.notDoneField)) { return true }
        // 2.61: a Missed he took back with Undo at or after it was made is no longer his no.
        if missed(no.results, mapping), d.answers(no.time("done")) { return true }
        return d.tickOnly ? false : nil
    }
    /* The time of a box both sides hold with the same value: the later — but his own hand's when the other side is a tick. */
    private static func sameValueTime(_ x: LogSide, _ y: LogSide, _ f: String) -> Date {
        let xTick = x.byTick(f), yTick = y.byTick(f)
        if xTick != yTick { return xTick ? y.time(f) : x.time(f) }
        return max(x.time(f), y.time(f))
    }

    /* The joined log is exactly this side's log: the same boxes, written and emptied at the same times. */
    private static func same(_ out: LogJoined, _ s: LogSide) -> Bool {
        guard out.results == s.results, out.results.keys.allSatisfy({ out.times[$0] == s.time($0) }) else { return false }
        let known = boxes(out.results)
        return out.times.filter { out.results[$0.key] == nil && known.contains($0.key) } == s.own.filter { s.results[$0.key] == nil }
    }

    /*
     * The joined log's mark: the later side's — but only when the joined log IS that side's log (and, when
     * both sides carry that same mark, is both). Otherwise 1 ms later, so that an older app, which takes
     * the later mark as a whole and settles the same mark by length, picks the joined log on every device,
     * and so that one mark never names two different logs. Joining the result with either side again
     * gives the result again: it is then the later side itself.
     */
    private static func mark(_ out: LogJoined, _ x: LogSide, _ y: LogSide) -> Date? {
        guard let t = later(x.log, y.log) else { return nil }
        let latest = [x, y].filter { $0.log.map { PlanBook.ms($0) == PlanBook.ms(t) } ?? false }
        if latest.allSatisfy({ same(out, $0) }) { return t }
        return PlanBook.date(ms: PlanBook.ms(t) + 1)
    }

    static func joined(_ x: LogSide, _ y: LogSide, _ mapping: Mapping) -> LogJoined {
        var out = boxesJoined(x, y, mapping)
        out.log = mark(out, x, y)
        return out
    }

    private static func boxesJoined(_ x: LogSide, _ y: LogSide, _ mapping: Mapping) -> LogJoined {
        let log = later(x.log, y.log)
        var out = LogJoined(results: [:], log: log, times: [:])

        // The same boxes on both sides: only the times are joined (the later of each).
        if x.results == y.results {
            out.results = x.results
            for f in boxes(x.results).union(x.own.keys).union(y.own.keys) {
                if x.results[f] != nil { out.times[f] = sameValueTime(x, y, f) }
                else if let t = later(x.emptied(f), y.emptied(f)) { out.times[f] = t }
            }
            return out
        }

        // Not two done logs: the later log as a whole, as before 2.53.
        guard done(x.results, mapping), done(y.results, mapping) else {
            let xWins: Bool
            // 2.61: an undone Missed says nothing against a log made on another device meanwhile, whichever is later.
            if done(x.results, mapping), y.withdrawn { xWins = true }
            else if done(y.results, mapping), x.withdrawn { xWins = false }
            // And the Missed it took back never returns with an old copy, whatever that copy's own mark has become.
            else if x.withdrawn, missed(y.results, mapping), x.answers(y.time("done")) { xWins = true }
            else if y.withdrawn, missed(x.results, mapping), y.answers(x.time("done")) { xWins = false }
            else if let stands = doneAgainstNo(x, y, mapping) { xWins = stands }
            else if let stands = doneAgainstNo(y, x, mapping) { xWins = !stands }
            else { xWins = BookMerge.aWins(x.log, y.log, PlanBook.bytes(x.results), PlanBook.bytes(y.results)) }
            let win = xWins ? x : y, lose = xWins ? y : x
            out.results = win.results
            for f in win.results.keys { out.times[f] = win.time(f) }
            // What either side emptied stays known (the later time), for the boxes the winner does not hold.
            for f in Set(win.own.keys).union(lose.own.keys) where win.results[f] == nil {
                if let t = later(win.emptied(f), lose.emptied(f)) { out.times[f] = t }
            }
            // His note outlives it — the newer one — unless a side is marked missed (that note says why it was missed)
            // or the winner holds nothing at all (a note alone would read as a log).
            let n = "notes"
            if !win.results.isEmpty, !missed(win.results, mapping), !missed(lose.results, mapping), let theirs = lose.results[n] {
                if let mine = win.results[n] {
                    if mine != theirs, lose.time(n) > win.time(n) { out.results[n] = theirs; out.times[n] = lose.time(n) }
                } else if (win.emptied(n) ?? .distantPast) < lose.time(n) {
                    out.results[n] = theirs; out.times[n] = lose.time(n)
                }
            }
            return out
        }

        // Two done logs: box by box.
        for f in boxes(x.results, y.results).union(x.own.keys).union(y.own.keys) {
            switch (x.results[f], y.results[f]) {
            case let (p?, q?):
                if p == q { out.results[f] = p; out.times[f] = sameValueTime(x, y, f); continue }
                let xTick = x.byTick(f), yTick = y.byTick(f)
                let xWins: Bool
                if xTick != yTick { xWins = yTick }                     // his own hand beats a tick
                else { xWins = BookMerge.aWins(x.time(f), y.time(f), bytes(p), bytes(q)) }
                out.results[f] = xWins ? p : q
                out.times[f] = xWins ? x.time(f) : y.time(f)
            // One side emptied it by hand: it stays empty against an older value, and against a value a tick
            // filled in, however late (a device that had not met iCloud may mark what he already put right).
            // His own later typing still comes in — and so do the watch's numbers in a log he saved himself
            // after a "Not done after all" that was as late as the emptying (that Undo emptied these boxes).
            case let (p?, nil):
                if let gone = y.emptied(f), gone > x.time(f) || (x.byTick(f) && !x.answers(gone)) { out.times[f] = gone } else { out.results[f] = p; out.times[f] = x.time(f) }
            case let (nil, q?):
                if let gone = x.emptied(f), gone > y.time(f) || (y.byTick(f) && !y.answers(gone)) { out.times[f] = gone } else { out.results[f] = q; out.times[f] = y.time(f) }
            default:
                if let gone = later(x.emptied(f), y.emptied(f)) { out.times[f] = gone }
            }
        }
        return out
    }
}

extension PlanBook {
    /*
     * A log was written on this device: its mark moves on (never backwards) and every box that changed
     * takes that time; a box that went (also by "Not done after all") is known as emptied at that time.
     * `was` = the boxes before. The session's new boxes are read from the book, so call it after the
     * session is put back in.
     */
    mutating func stampLog(_ key: String, was: [String: ResultValue], now: Date) {
        let lk = "log:" + key
        let before = LogMerge.side(stamps, key: key, results: was)
        let t = mark(lk, now: now)
        stamps[lk] = t
        let cur = session(key)?.results ?? [:]
        PlanBook.stampBoxes(&stamps, key: key, before: before, was: was, now: cur, at: t)
    }

    /*
     * 2.61 Undo of Missed: his "no" is withdrawn. It is known the way a log saved after "Not done after all" is:
     * by the time the taken-back mark was emptied (`loggedAgain`), here the log's own mark.
     */
    mutating func stampWithdrawn(_ key: String) {
        guard let w = session(key), w.results.isEmpty, let log = stamps["log:" + key] else { return }
        // Every box time already standing under this mark is kept as it is read back, so the check sum always fits,
        // also when the change and its save fall in the same millisecond and share one mark.
        let named = LogMerge.family(key, log)
        var joined = LogJoined(results: [:], log: log, times: [:])
        for f in LogMerge.boxes([:]) { if let t = stamps[named + f] { joined.times[f] = t } }
        joined.times[PlanBook.notDoneField] = log
        LogMerge.write(joined, into: &stamps, key: key)
    }

    /* Whether this session was ever logged, for the watch: a Missed he took back leaves it as open as before. */
    public func everLogged(_ key: String) -> Bool {
        guard stamps["log:" + key] != nil else { return false }
        return !LogMerge.side(stamps, key: key, results: session(key)?.results ?? [:]).withdrawn
    }

    /* When a watch or a neighbour app marked this session done (the time of the mark itself, not of what he added later); nil when none did. */
    public func tickedAt(_ key: String) -> Date? {
        guard let results = session(key)?.results, results[PlanBook.tickedFromField] != nil else { return nil }
        return LogMerge.side(stamps, key: key, results: results).time(PlanBook.tickedFromField)
    }

    /* The box times after a change from `was` to `now` made at `t`. `before` = how the log read until then (nil: never logged). */
    static func stampBoxes(_ stamps: inout [String: Date], key: String, before: LogSide?, was: [String: ResultValue],
                           now cur: [String: ResultValue], at t: Date) {
        var joined = LogJoined(results: cur, log: t, times: [:])
        guard let before, before.log != nil else {
            // A first log: every box is as old as the log itself.
            LogMerge.write(joined, into: &stamps, key: key)
            return
        }
        for f in LogMerge.boxes(was, cur).union(before.own.keys) {
            if was[f] != cur[f] {
                joined.times[f] = t                                   // written or emptied just now
            } else if cur[f] != nil {
                joined.times[f] = before.time(f)                      // untouched: as old as it was
            } else if let gone = before.own[f] {
                joined.times[f] = gone                                // emptied earlier: still emptied then
            }
        }
        LogMerge.write(joined, into: &stamps, key: key)
    }
}

/*
 * 2.53: the log form saves while the watch's numbers are in.
 *
 * A box counts as the watch's when it was written in the same moment as the watch's source. Saved as one
 * entry, a number he corrected in the form (and his effort and note) would be written in that moment too,
 * and the corrected number would count as the watch's: a later mark from the watch on another device could
 * replace it, and a box he emptied elsewhere would keep it out.
 *
 * So the form hands in two entries, one right after the other: first the boxes that still hold exactly what
 * the watch gave, with its source; then everything he changed or added. The second is written at a later
 * time (a log's mark never stands still), so each of its boxes is his own hand.
 */
public enum LogHand253 {
    /* The boxes a watch fills in. */
    public static let watchBoxes = ["actualDuration", "actualDistance", "avgHr"]

    /* The boxes of the form that still hold exactly what the watch filled in (the distance also in the watch's unit). */
    public static func stillWatch(values: [String: String], watch: [String: String], unit: String, watchUnit: String?) -> Set<String> {
        Set(watchBoxes.filter { id in
            guard let w = watch[id], !w.isEmpty, values[id] == w else { return false }
            return id != "actualDistance" || watchUnit == nil || unit == watchUnit
        })
    }

    /*
     * The entries to log, in order. `changes` = what the form changed (LogForm.changedOnly); `kept` = stillWatch.
     * One entry when nothing but the watch's boxes changed; none of the watch's boxes kept: one entry, by hand, no source.
     */
    public static func entries(changes: [String: String], kept: Set<String>, distanceUnit: String, source: String) -> [LogEntry] {
        let fromWatch = changes.filter { kept.contains($0.key) }
        guard !fromWatch.isEmpty else { return [LogForm.entry(from: changes, distanceUnit: distanceUnit)] }
        var first = LogForm.entry(from: fromWatch, distanceUnit: distanceUnit)
        first.tickedFrom = source
        let own = changes.filter { !kept.contains($0.key) }
        return own.isEmpty ? [first] : [first, LogForm.entry(from: own, distanceUnit: distanceUnit)]
    }
}

extension Workout {
    /* This session with these boxes laid in; logged / missed worked out again from the mapping. */
    func withResults(_ results: [String: ResultValue], _ mapping: Mapping) -> Workout {
        var other = self
        other.results = results
        return withLog(of: other, mapping)
    }
}
