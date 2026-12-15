import Foundation

/*
 * 2.50 (his pick T12): Progress leaves out every part that has nothing to show yet, instead of a card that
 * says "Not yet" or "Not enough logged yet". One closing line at the foot says how many are waiting.
 */
public enum ProgressHidden {
    /* How many parts are left out: one for each `true`. */
    public static func count(_ waiting: [Bool]) -> Int { waiting.filter { $0 }.count }

    /* "1 part appears once more is logged", "3 parts appear once more is logged"; nil when nothing is left out. */
    public static func line(count: Int) -> String? {
        guard count > 0 else { return nil }
        return count == 1 ? "1 part appears once more is logged" : "\(count) parts appear once more is logged"
    }
}
