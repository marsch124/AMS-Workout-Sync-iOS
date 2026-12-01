import Foundation

/*
 * 2.33 (his ask, 1 Dec 2026): "a view of all performed workouts, in an Excel-like
 * manner — a table with all comments, times, perceived effort, pulse and everything".
 * One row per done session and per extra, newest first. Empty values are "" here;
 * the page shows them as "–".
 */
public enum DoneTable {
    public struct Row: Identifiable, Equatable {
        public let id: String
        public let dayKey: String
        public let sportId: String
        public let sport: String
        public let title: String
        public let planned: String
        public let time: String
        public let distance: String
        public let pulse: String
        public let effort: String
        public let from: String
        public let notes: String
        /* The session's key, or nil for an extra (then `extraId` is set). */
        public let sessionKey: String?
        public let extraId: String?
    }

    /* "Workout Companion" / "Magic Morning" / "Garmin" for a log's `tickedFrom`; "" when logged by hand. */
    public static func fromWord(_ tickedFrom: String?) -> String {
        NeighbourRules.tickedLine(from: tickedFrom).map { String($0.dropFirst("Ticked from ".count)) } ?? ""
    }

    /* An extra's distance as typed: a bare number reads as km, nothing or 0 stays empty. */
    static func km(_ typed: String) -> String {
        let t = typed.trimmingCharacters(in: .whitespaces)
        if let n = Double(t.replacingOccurrences(of: ",", with: ".")) { return n > 0 ? t + " km" : "" }
        return t
    }

    public static func rows(_ view: PlanView) -> [Row] {
        let mapping = view.mapping
        func number(_ v: Double, _ format: String) -> String { v > 0 ? String(format: format, v) : "" }
        var out: [Row] = view.plan.filter { $0.logged && !$0.missed }.map { w in
            let a = Stats.actualsOf(w, mapping)
            let notes = (w.pending.flatMap { $0.missed ? nil : $0.notes } ?? w.results["notes"]?.text ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return Row(id: "s:" + w.key, dayKey: w.dayKey, sportId: w.discipline.id, sport: w.discipline.label,
                       title: w.title, planned: Plan.plannedSeconds(w, mapping).map { $0 > 0 ? formatDuration($0) : "" } ?? "",
                       time: a.minutes > 0 ? formatDuration(a.minutes * 60) : "",
                       distance: number(a.km, "%.1f km"), pulse: number(a.hr, "%.0f"), effort: number(a.rpe, "%.0f"),
                       from: fromWord(NeighbourRules.tickedFrom(w)), notes: notes, sessionKey: w.key, extraId: nil)
        }
        out += view.extras.map { x in
            Row(id: "x:" + x.id, dayKey: x.dayKey, sportId: x.activity, sport: "Extra · " + x.label,
                       title: x.what.isEmpty ? x.label : x.what, planned: "",
                       time: (x.minutes ?? 0) > 0 ? formatDuration(x.seconds) : "",
                       distance: km(x.distance),
                       pulse: x.avgHr, effort: x.effort, from: "",
                       notes: x.notes.trimmingCharacters(in: .whitespacesAndNewlines), sessionKey: nil, extraId: x.id)
        }
        // Newest day first; within a day the plan's sessions before extras, as the list shows them.
        return out.enumerated().sorted { a, b in
            a.element.dayKey != b.element.dayKey ? a.element.dayKey > b.element.dayKey : a.offset < b.offset
        }.map(\.element)
    }
}
