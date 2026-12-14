import Foundation

/*
 * 2.49 "Since yesterday". On the first opening of Today each day, one small
 * card lists what the app did BY ITSELF since he last looked: sessions ticked
 * from Garmin, Workout Companion or Magic Morning; suggestion cards that
 * closed unanswered; steps of the way back that ended or began by the
 * calendar; changes to the plan that arrived from another device; a Sunday
 * check-in the Coach wrote. One line each, newest first, six at most, then
 * "and 3 more". Nothing to list: no card.
 *
 * Pure: each source's own record goes in (nothing is invented here), with the
 * moment and the day he last looked; the lines come out.
 */
public enum SinceYesterday {

    public static let most = 6

    /* A session the app ticked by itself: where the tick came from (the log's `tickedFrom`) and when it was written. */
    public struct Tick: Equatable, Sendable {
        public var key: String
        public var name: String
        public var minutes: Int?
        public var from: String
        public var at: Date
        public init(key: String, name: String, minutes: Int?, from: String, at: Date) {
            self.key = key; self.name = name; self.minutes = minutes; self.from = from; self.at = at
        }
    }

    public struct Inputs {
        public var ticks: [Tick] = []
        /* Every card the suggestions keep. */
        public var cards: [SuggestionEntry] = []
        /* His illness taps and settings, for the steps of the way back. */
        public var health = RBHealthTaps()
        public var settings = RuleBookSettings()
        /* The plan's changes, and for those that arrived from another device the moment they arrived here. */
        public var changes: [PlanChange] = []
        public var arrived: [String: Date] = [:]
        /* When the Coach wrote each Sunday check-in. */
        public var checkins: [Date] = []
        public init() {}
    }

    public struct Line: Equatable, Identifiable, Sendable {
        public var id: String
        public var text: String
        public var at: Date
        public init(id: String, text: String, at: Date) { self.id = id; self.text = text; self.at = at }
    }

    /* The title: "Since yesterday", or "Since Mon 14 Dec" when he last looked earlier than that. */
    public static func title(sinceDay: String, today: String) -> String {
        sinceDay >= PlanView.addDays(today, -1) ? "Since yesterday" : "Since \(TodayNext.dayWords(sinceDay))"
    }

    public static let subtitle = "What happened without a tap on this device."

    /*
     * Every line, newest first. `since` is the moment he last looked at Today before today,
     * `sinceDay` the day of that moment.
     */
    public static func lines(_ input: Inputs, since: Date, sinceDay: String, today: String) -> [Line] {
        var out: [Line] = []

        for t in input.ticks where t.at > since {
            guard let head = NeighbourRules.tickedLine(from: t.from) else { continue }
            let length = t.minutes.map { $0 > 0 ? ", " + WeekPace.duration(Double($0) * 60) : "" } ?? ""
            out.append(Line(id: "tick|" + t.key, text: "\(head): \(t.name)\(length).", at: t.at))
        }

        // A card left unanswered closes after its day, as "Keep my plan" (SuggestionKeep.closeStale).
        for e in input.cards where e.record.answer == .closedUnanswered {
            let day = e.record.closedOn
            guard day >= sinceDay, day < today, let d = parseDayKey(day) else { continue }
            out.append(Line(id: "card|" + e.id, text: "A suggestion closed without your answer, so your plan stayed as it was: \(e.headline).",
                            at: d.addingTimeInterval(86_399)))
        }

        out += stepLines(health: input.health, settings: input.settings, after: sinceDay, through: today)

        for c in input.changes where !c.undone {
            guard let at = input.arrived[c.id], at > since else { continue }
            let what: String
            switch c.kind {
            case "add": what = "added \(c.title)" + (c.after.isEmpty ? "" : " (\(c.after))")
            case "remove": what = "took out \(c.title)"
            default: what = "\(c.title): \(c.before) \u{2192} \(c.after)"
            }
            out.append(Line(id: "change|" + c.id, text: "Your plan was changed on another device: \(what).", at: at))
        }

        for (i, at) in input.checkins.enumerated() where at > since {
            out.append(Line(id: "checkin|\(i)", text: "The Coach wrote your Sunday check-in; it is in Coach.", at: at))
        }

        return out.sorted { ($0.at, $0.id) > ($1.at, $1.id) }
    }

    /*
     * The way back moves on by the calendar, with no tap: for each day after `after` up to `through`,
     * the step that day against the day before. Only a step that ENDED by the calendar is said
     * (a step that begins with his own tap — "I'm ill" — is his doing, not the app's).
     */
    static func stepLines(health: RBHealthTaps, settings: RuleBookSettings, after: String, through: String) -> [Line] {
        guard health.illSince != nil, after < through else { return [] }
        func step(_ day: String) -> RBLadder {
            RuleBook.ladderStep(RuleBookInput(sessions: [], weeks: [], planStart: day, weekCaps: [:], today: day,
                                              health: health, settings: settings)).step
        }
        var out: [Line] = []
        var day = PlanView.addDays(after, 1)
        var before = step(after)
        var guardCount = 0
        while day <= through, guardCount < 60 {
            let now = step(day)
            if now != before, ReturnLadder.shown.contains(before), let at = parseDayKey(day) {
                let was = ReturnLadder.title(before)
                let text: String
                if ReturnLadder.shown.contains(now) {
                    text = "The way back: \u{201C}\(was)\u{201D} ended and \u{201C}\(ReturnLadder.title(now))\u{201D} began on \(TodayNext.dayWords(day))."
                } else if before == .back {
                    text = "The way back is finished since \(TodayNext.dayWords(day)); your plan runs as written."
                } else {
                    text = "The way back: \u{201C}\(was)\u{201D} ended on \(TodayNext.dayWords(day))."
                }
                out.append(Line(id: "step|" + day, text: text, at: at))
            }
            before = now
            day = PlanView.addDays(day, 1)
            guardCount += 1
        }
        return out
    }

    /* What the card shows: the first six, and "and 3 more" when there are more. */
    public static func shown(_ lines: [Line]) -> (lines: [Line], more: String?) {
        guard lines.count > most else { return (lines, nil) }
        return (Array(lines.prefix(most)), "and \(lines.count - most) more")
    }

    /* The changes in `joined` that this device's plan did not hold: they arrived from another device. */
    public static func arrivedIDs(local: [PlanChange], joined: [PlanChange]) -> [String] {
        let known = Set(local.map(\.id))
        return joined.filter { !known.contains($0.id) }.map(\.id)
    }
}
