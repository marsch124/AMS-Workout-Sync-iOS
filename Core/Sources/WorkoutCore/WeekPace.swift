import Foundation

/*
 * The words under the This week bar (2.29, his pick 1): the share of the
 * planned time recorded, and where that stands against the plan by today.
 * Within five minutes either way counts as on track.
 */
public enum WeekPace {
    public static func share(done: Double, planned: Double) -> String {
        guard planned > 0 else { return "" }
        return "\(Int((min(max(done / planned, 0), 9.99) * 100).rounded())) %"
    }

    public static func words(done: Double, dueByToday: Double) -> String {
        let gap = done - dueByToday
        if abs(gap) < 300 { return "on track" }
        return gap < 0 ? "\(duration(-gap)) behind" : "\(duration(gap)) ahead"
    }

    /* "1h 15m", "30m", "2h" — the card's own way of writing a length. */
    public static func duration(_ seconds: Double) -> String {
        let m = Int((seconds / 60).rounded())
        let h = m / 60, r = m % 60
        if h == 0 { return "\(r)m" }
        return r == 0 ? "\(h)h" : "\(h)h \(r)m"
    }
}
