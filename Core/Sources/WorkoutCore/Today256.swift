import Foundation

/*
 * 2.56, a session's card says its sport once (his ask, 25 Dec 2026: "Mobility is repeated three
 * times in the same panel"). The sport stands in the card's top line; the title and the Why line
 * drop it when they begin with exactly that sport's name. Shown words only: the plan keeps its own.
 */
public enum CardWords256 {
    /* "Mobility: hips and back" on a Mobility card → "Hips and back". Any other title stays as it is. */
    public static func title(_ title: String, sport: String) -> String {
        rest(title, after: sport, marks: [":"]) ?? title
    }

    /* "Mobility — keeps you moving." on a Mobility card → "Keeps you moving."; "Why: mobility — keeps …" → "Why: keeps …". */
    public static func why(_ line: String, sport: String) -> String {
        let marks = ["\u{2014}", "\u{2013}", "-"]
        // The app's own line begins "Why: mobility — keeps …": the words after "Why: " stay as they are written.
        if line.hasPrefix(whyHead), let tail = rest(String(line.dropFirst(whyHead.count)), after: sport, marks: marks, spaced: true, capital: false) {
            return whyHead + tail
        }
        return rest(line, after: sport, marks: marks, spaced: true) ?? line
    }
    private static let whyHead = "Why: "

    /* The planned time and how hard, as plain facts: "30m · Easy"; nil when there is neither. */
    public static func facts(day: String? = nil, seconds: Double?, intensity: String?) -> String? {
        var parts: [String] = []
        if let day, !day.isEmpty { parts.append(day) }
        if let seconds, seconds > 0 { parts.append(minutes(seconds)) }
        if let i = intensity?.trimmingCharacters(in: .whitespaces), !i.isEmpty, !["\u{2014}", "\u{2013}", "-"].contains(i) { parts.append(i) }
        return parts.isEmpty ? nil : parts.joined(separator: " \u{00B7} ")
    }

    /* 2.61: what a done session really was: "36m · 6.1 km · 138 bpm"; only what was recorded, nil when nothing was. */
    public static func done(seconds: Double?, distance: String?, pulse: Double) -> String? {
        var parts: [String] = []
        if let seconds, seconds > 0 { parts.append(minutes(seconds)) }
        if let d = distance?.trimmingCharacters(in: .whitespaces), !d.isEmpty { parts.append(d) }
        if pulse > 0 { parts.append("\(Int(pulse.rounded())) bpm") }
        return parts.isEmpty ? nil : parts.joined(separator: " \u{00B7} ")
    }

    /* A length of time as everywhere else in the app ("30m", "1h 15m"): one card never shows two forms. */
    public static func minutes(_ seconds: Double) -> String { formatDuration(seconds) }

    private static func rest(_ text: String, after sport: String, marks: [String], spaced: Bool = false, capital: Bool = true) -> String? {
        let sport = sport.trimmingCharacters(in: .whitespaces)
        guard !sport.isEmpty, text.count > sport.count,
              text.prefix(sport.count).caseInsensitiveCompare(sport) == .orderedSame else { return nil }
        var tail = text.dropFirst(sport.count)
        if spaced {
            guard tail.first == " " else { return nil }
            tail = tail.drop { $0 == " " }
        }
        guard let mark = marks.first(where: { tail.hasPrefix($0) }) else { return nil }
        tail = tail.dropFirst(mark.count)
        if spaced, tail.first != " " { return nil }
        let words = tail.trimmingCharacters(in: .whitespaces)
        guard let first = words.first else { return nil }
        return capital ? first.uppercased() + words.dropFirst() : words
    }
}
