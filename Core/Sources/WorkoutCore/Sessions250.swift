import Foundation

/*
 * 2.50 lane "sessions": the words of two lines on a session's page. Pure; shown only.
 *
 * T14: the watch's pulse line on a done session. The word "hard" belongs only
 * to his own answer ("How hard was it? 1–10"); the watch line says what the
 * watch measured, in minutes and zones, and never a verdict.
 *
 * T15: one "Why:" line. The plan's own purpose (its "Purpose" column) and the
 * app's reason (`SessionPurpose`) become one line, without saying a thing twice.
 */

public enum SessionPulse {

    /*
     * "Pulse: 32 of 45 min in zone 2", from the watch's seconds in zones 1…5 and the session's
     * planned zone. With more than a little time above the zone: "· 11 min above it"; mostly
     * below: "· most of it below zone 2". Without a planned zone: the zone the watch spent most
     * time in, said as such. Without zones: the average pulse. Nothing measured: nil.
     */
    public static func line(zoneSeconds: [Double]?, plannedZone: Int?, averageHr: Double?) -> String? {
        if let secs = zoneSeconds?.map({ max(0, $0) }), secs.count == 5 {
            if let zone = plannedZone, let r = SessionScore.score(zoneSeconds: secs, plannedZone: zone) {
                let base = "Pulse: \(r.inZoneMinutes) of \(r.totalMinutes) min in zone \(zone)"
                if r.mostlyBelow { return base + " \u{00B7} most of it below zone \(zone)" }
                let above = Int((secs[zone...].reduce(0, +) / 60).rounded())
                if r.word != .onTarget, above > 0 { return base + " \u{00B7} \(above) min above it" }
                return base
            }
            let total = secs.reduce(0, +)
            if plannedZone == nil, total >= SessionScore.minSeconds, let top = secs.indices.max(by: { secs[$0] < secs[$1] }) {
                let most = Int((secs[top] / 60).rounded()), all = Int((total / 60).rounded())
                return "Pulse: most in zone \(top + 1), \(most) of \(all) min"
            }
        }
        if let hr = averageHr, hr > 0 { return "Pulse: average \(Int(hr.rounded()))" }
        return nil
    }
}

public enum SessionWhy {

    /* A plan heading that holds the session's purpose: "Purpose", "Why", "Zweck" (any case, a colon allowed). */
    public static func isWhyHeading(_ label: String) -> Bool {
        let l = label.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ":")))
        return ["purpose", "why", "zweck"].contains(l)
    }

    /*
     * The one line: "Why: <purpose> · <reason>". Either alone stands alone; when both say the same
     * (or one holds the other) only the longer is said. A "Why:" already in front is never doubled.
     */
    public static func line(purpose: String?, reason: String?) -> String? {
        let p = bare(purpose), r = bare(reason)
        if p.isEmpty && r.isEmpty { return nil }
        if p.isEmpty { return "Why: " + r }
        if r.isEmpty { return "Why: " + p }
        let np = squash(p), nr = squash(r)
        if np == nr || nr.contains(np) { return "Why: " + r }
        if np.contains(nr) { return "Why: " + p }
        return "Why: " + p + " \u{00B7} " + r
    }

    /* The words without a leading "Why:" and without spaces around them. */
    static func bare(_ s: String?) -> String {
        var t = (s ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if t.lowercased().hasPrefix("why:") { t = String(t.dropFirst(4)).trimmingCharacters(in: .whitespacesAndNewlines) }
        return t
    }

    /* For comparing only: letters and digits, lower case, one space between words. */
    static func squash(_ s: String) -> String {
        let kept = s.lowercased().unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? Character($0) : " " }
        return String(kept).split(separator: " ").joined(separator: " ")
    }
}
