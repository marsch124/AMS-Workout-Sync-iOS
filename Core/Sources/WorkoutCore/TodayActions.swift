import Foundation

/*
 * 2.49 "What I did · Undo". After each of his own taps that changes something —
 * Done, Missed, Move, Take it, Keep my plan, Not done after all — Today (and
 * the session's own page) shows ONE line in one pattern for the rest of that
 * day: what the app did, in plain words, then either an Undo button or, where
 * no real undo exists, where he can change it.
 *
 * This file is the list and its words; it holds no screen and no clock. The
 * list is kept per device (a tap is made on one device) and holds today only:
 * at midnight every line goes. One line per thing: a newer action on the same
 * session (or the same card) takes the older one's place.
 */
public struct TodayAction: Codable, Equatable, Identifiable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case done, missed, moved, swapped, took, kept, notDone
    }

    public var id: String
    /* The day it was tapped: the line shows on that day only. */
    public var day: String
    public var kind: Kind
    /* The session's key, or the card's id (took, kept). */
    public var subject: String
    /* "Tue run" — the session as it was named when he tapped. Empty for a card. */
    public var name: String
    /* Done: the minutes recorded. */
    public var minutes: Int?
    /* Done by the one tap (the planned length and nothing else): only such a Done has an Undo. Optional: older lines read without it. */
    public var plain: Bool?
    /* Moved and swapped: where it was, and where it went. */
    public var fromDay: String?
    public var toDay: String?
    /* Swapped: the other session. */
    public var otherKey: String?
    public var otherName: String?
    /* A move made as a change to the plan (the week board): the change to undo. */
    public var changeID: String?
    /* Took: the card's own change line. Kept: "next week" for the Next week card. */
    public var detail: String?
    /* Missed (2.61): the lines it took the place of, put back by its Undo. */
    public var replaced: [TodayAction]?
    public var at: Date

    public init(id: String = UUID().uuidString, day: String, kind: Kind, subject: String, name: String = "",
                minutes: Int? = nil, fromDay: String? = nil, toDay: String? = nil, otherKey: String? = nil,
                otherName: String? = nil, changeID: String? = nil, detail: String? = nil, plain: Bool? = nil, at: Date = Date()) {
        self.id = id; self.day = day; self.kind = kind; self.subject = subject; self.name = name
        self.minutes = minutes; self.fromDay = fromDay; self.toDay = toDay; self.otherKey = otherKey
        self.otherName = otherName; self.changeID = changeID; self.detail = detail; self.plain = plain; self.at = at
    }
}

public enum TodayActions {

    /* The detail of a "Keep my plan" tapped on the Next week card. */
    public static let nextWeekDetail = "next week"

    /* The detail of a "not done after all" that turned the session back into the rest day it was (lighter days). */
    public static let restAgainDetail = "rest again"
    public static let restAgainWords = "it is rest again \u{00B7} to bring it back: Settings \u{203A} Changes to the plan"

    /* The detail of a Missed on a session he had taken back himself before: its Undo keeps the watch away from it, as it was. */
    public static let closedDetail = "closed"

    // MARK: the list

    /* "Tue run": the weekday and the sport, the way a suggestion names a session. */
    public static func name(day: String, sport: String) -> String {
        RuleBookWords.day(day) + " " + sport.lowercased()
    }

    /* Today's lines only, with `new` in place of any older line about the same session or card. */
    public static func recorded(_ new: TodayAction, in list: [TodayAction], today: String) -> [TodayAction] {
        var touched: Set<String> = [new.subject]
        if let other = new.otherKey { touched.insert(other) }
        var out = list.filter { a in
            guard a.day == today else { return false }
            if touched.contains(a.subject) { return false }
            if let other = a.otherKey, touched.contains(other) { return false }
            return true
        }
        if new.day == today {
            var new = new
            if new.kind == .missed {
                let kept = Set(out.map(\.id))
                let gone = list.filter { $0.day == today && !kept.contains($0.id) && $0.kind != .missed }
                if !gone.isEmpty { new.replaced = gone }
            }
            out.append(new)
        }
        return out
    }

    /* After an Undo: the line goes; the lines a Missed had taken the place of come back (2.61). */
    public static func removed(_ id: String, from list: [TodayAction]) -> [TodayAction] {
        let back = list.first { $0.id == id }?.replaced ?? []
        return list.filter { $0.id != id } + back.filter { b in !list.contains { $0.id == b.id } }
    }

    /* What Today shows: today's lines, newest first. */
    public static func shown(_ list: [TodayAction], today: String) -> [TodayAction] {
        list.filter { $0.day == today }.sorted { $0.at > $1.at }
    }

    /* The line for one session's page: the newest of today that names it. */
    public static func line(forSession key: String, in list: [TodayAction], today: String) -> TodayAction? {
        shown(list, today: today).first { $0.subject == key || $0.otherKey == key }
    }

    /*
     * 2.60: every line of a session's page — what he did to it (never Done: its tick says so), and beside it,
     * never hidden by it, each card taken today that changed this session: its Undo has no other place.
     * `cards`: for a taken card (its id), the sessions its change touched.
     */
    public static func lines(forSession key: String, in list: [TodayAction], today: String, cards: [String: Set<String>]) -> [TodayAction] {
        let own = line(forSession: key, in: list, today: today).flatMap { $0.kind == .done ? nil : $0 }
        let taken = shown(list, today: today).filter { $0.kind == .took && cards[$0.subject]?.contains(key) == true }
        return (own.map { [$0] } ?? []) + taken
    }

    /*
     * 2.60 (his list: "I don't want it here"): what Today itself still shows — only what no session's page can
     * say: a change that can be undone but left no session to open, and a session that is a rest day again.
     * `cards` holds only sessions that can be opened.
     */
    public static func leftOnToday(_ list: [TodayAction], today: String, cards: [String: Set<String>], canUndo: (TodayAction) -> Bool) -> [TodayAction] {
        shown(list, today: today).filter { a in
            switch a.kind {
            case .took: return (cards[a.subject] ?? []).isEmpty && canUndo(a)
            case .notDone: return a.detail == restAgainDetail
            default: return false
            }
        }
    }

    // MARK: the words

    /* What the app did, in plain words. */
    public static func what(_ a: TodayAction) -> String {
        switch a.kind {
        case .done:
            let length = a.minutes.map { $0 > 0 ? ", " + WeekPace.duration(Double($0) * 60) : "" } ?? ""
            return "Marked done: \(a.name)\(length)"
        case .missed: return "Marked missed: \(a.name)"
        case .notDone: return "Marked not done: \(a.name)"
        case .moved: return "Moved \(a.name) to \(a.toDay.map(RuleBookWords.day) ?? "another day")"
        case .swapped: return "Swapped \(a.name) with \(a.otherName ?? "another session")"
        case .took: return "Changed your plan: \(a.detail ?? "")"
        case .kept: return a.detail == nextWeekDetail ? "You kept next week as planned" : "You kept your plan"
        }
    }

    /* Whether this kind of action can be taken back at all. Keep my plan and Not done after all cannot. */
    public static func hasUndo(_ kind: TodayAction.Kind) -> Bool {
        switch kind {
        case .done, .missed, .moved, .swapped, .took: return true   // 2.61: Missed too
        case .kept, .notDone: return false
        }
    }

    /* A session as it stands now, for asking whether an Undo would still do what its line says. */
    public struct SessionNow: Equatable, Sendable {
        public var day: String
        public var done: Bool
        public var missed: Bool
        /* The minutes it holds now, and whether it holds more than a length (distance, pulse, effort). */
        public var minutes: Int?
        public var more: Bool
        public init(day: String, done: Bool, missed: Bool, minutes: Int? = nil, more: Bool = false) {
            self.day = day; self.done = done; self.missed = missed; self.minutes = minutes; self.more = more
        }
    }

    /*
     * Undo is offered only when it would do exactly what the line says:
     *   done    — a one-tap Done, and the session still holds only what that tap wrote;
     *   missed  — it is still marked missed;
     *   moved   — it is still on the day it was moved to, and still to do;
     *   swapped — both are still on the swapped days, and still to do;
     *   took    — the card's change is still the one "Changed" today (`cardUndoable`).
     */
    public static func canUndo(_ a: TodayAction, session: SessionNow?, other: SessionNow? = nil, cardUndoable: Bool = false) -> Bool {
        switch a.kind {
        case .done:
            // Undo removes the whole log. So it is offered only for the one-tap Done, and only while the session
            // still holds exactly what that tap wrote: figures he typed since are never wiped by one tap here.
            guard let s = session, a.plain == true, s.done, !s.missed, !s.more else { return false }
            if let was = a.minutes, let now = s.minutes, was != now { return false }
            return true
        case .missed:
            return session?.missed == true
        case .moved:
            guard let s = session, let to = a.toDay, a.fromDay != nil else { return false }
            return s.day == to && !s.done && !s.missed
        case .swapped:
            guard let s = session, let o = other, let to = a.toDay, let from = a.fromDay else { return false }
            return s.day == to && o.day == from && !s.done && !s.missed && !o.done && !o.missed
        case .took:
            return cardUndoable
        case .kept, .notDone:
            return false
        }
    }

    /*
     * The words after the dot when there is no Undo button: where he can change it.
     * For a kind that has an Undo which can no longer be done, one plain reason.
     */
    public static func instead(_ a: TodayAction, canUndo: Bool) -> String? {
        guard !canUndo else { return nil }
        switch a.kind {
        case .missed: return "to change it, tap \u{201C}Log it after all\u{201D}"
        // Fix round 2: a session the watch had brought back is a rest day again, so there is no session to open.
        case .notDone: return a.detail == restAgainDetail ? restAgainWords : "to mark it done again, tap Mark done or Log details"
        case .kept:
            return a.detail == nextWeekDetail ? "the card is closed" : "the card is closed; it is listed in Settings \u{203A} Suggestions"
        case .done: return "to take it back, open the session and tap \u{201C}Not done after all\u{201D}"
        case .moved, .swapped: return "changed again since, so there is nothing to undo here"
        case .took: return "undo it in Settings \u{203A} Changes to the plan"
        }
    }

    /* The whole line as one sentence, for VoiceOver and for the tests: "Moved Thu swim to Fri · Undo". */
    public static func sentence(_ a: TodayAction, canUndo: Bool) -> String {
        what(a) + " \u{00B7} " + (instead(a, canUndo: canUndo) ?? "Undo")
    }
}
