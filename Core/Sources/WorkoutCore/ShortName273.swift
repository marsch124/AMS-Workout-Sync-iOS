import Foundation

/*
 * 2.73, a short name on a card (his words, 28 Dec 2026: "too much to read"). The plan writes a whole
 * instruction as a session's name; a card shows only what to do, the session's own page shows it all.
 * Shown words only: the plan keeps its own.
 */
public enum ShortName273 {
    /* A name up to this long stays as it is written (a test's instructions are always shortened). */
    public static let longest = 60

    public static func short(_ full: String) -> String {
        let text = full.trimmingCharacters(in: .whitespacesAndNewlines)
        if let test = test(text) { return test }
        guard text.count > longest else { return text }
        // Side remarks in brackets go first, then what follows a semicolon or a dash, then the last parts one by one.
        var t = text.replacingOccurrences(of: " ?\\([^()]*\\)", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        cut(&t, at: ["; "])
        cut(&t, at: [" \u{2014} ", ", ", ": ", " + "])
        return t.isEmpty ? text : t
    }

    /* A card or a page names its sport already, so both drop it before the length is measured. */
    public static func short(_ full: String, sport: String) -> String {
        // 2.81: a race is called by its name.
        if sport.lowercased() == "race", full.count > RaceWords281.longest { return RaceWords281(full).name }
        return short(CardWords256.title(full, sport: sport))
    }

    /* The LAST part goes first, whatever mark stands before it, so the main work at the front is what stays. */
    private static func cut(_ t: inout String, at marks: [String]) {
        while t.count > longest,
              let r = marks.compactMap({ t.range(of: $0, options: .backwards) }).max(by: { $0.lowerBound < $1.lowerBound }),
              t.distance(from: t.startIndex, to: r.lowerBound) >= 8 {
            t = String(t[..<r.lowerBound])
        }
    }

    /* "TEST — CSS: warm-up, then 400 m TT + 200 m TT with full recovery between; …" → "Test: 400 m + 200 m". */
    private static func test(_ text: String) -> String? {
        guard text.count > longest, text.range(of: "^test(\\s+[\u{2014}\u{2013}-]|:)\\s", options: [.regularExpression, .caseInsensitive]) != nil,
              let then = text.range(of: ", then "),
              // Two steps or more: which one is the test is not known, so the plain rule shortens it.
              text.range(of: ", then ", range: then.upperBound..<text.endIndex) == nil else { return nil }
        var t = String(text[then.upperBound...])
        for cut in [";", " (", " with ", " on ", ", ", ". "] {
            if let r = t.range(of: cut) { t = String(t[..<r.lowerBound]) }
        }
        t = t.replacingOccurrences(of: "\\s+TT\\b", with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces)
        return t.isEmpty || t.count > longest ? nil : "Test: " + t
    }
}
