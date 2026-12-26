import Foundation

/*
 * 2.64 (his "harden"): a number nobody can mean never stops the app.
 * Swift's Int(Double) ends the app on nan, infinity and anything beyond about 9e18, and a length typed with
 * twenty digits was SAVED first, so the app would have ended again at every start.
 * Three guards: what is typed is refused with a reason, what is read is left out, what is drawn is held in bounds.
 */
public enum SafeNumbers264 {
    /* The longest time a box takes: 1000 hours (a trek of weeks still fits). */
    public static let mostSeconds = 3_600_000.0
    public static let mostMinutes = 60_000.0
    /* The longest planned session: two days. */
    public static let mostSessionMinutes = 2_880.0
    public static let mostKm = 10_000.0

    /* Int without the trap: nan is 0, the rest is held in bounds. */
    public static func whole(_ d: Double) -> Int {
        guard !d.isNaN else { return 0 }
        return Int(min(max(d, -1e12), 1e12).rounded())
    }

    /* A stored value: itself when it is a real number within the bound, otherwise nil. */
    public static func kept(_ d: Double?, most: Double) -> Double? {
        guard let d, d.isFinite, abs(d) <= most else { return nil }
        return d
    }

    /* A session's length as typed. */
    public enum Length: Equatable { case none, minutes(Double), refused(String) }
    public static func sessionLength(_ typed: String) -> Length {
        let t = typed.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        if t.isEmpty { return .none }
        guard let n = Double(t), n.isFinite, n >= 0 else { return .refused("The length must be a number of minutes.") }
        guard n <= mostSessionMinutes else { return .refused("The length is in minutes, at most 2880 (two days).") }
        return .minutes(n)
    }
}
