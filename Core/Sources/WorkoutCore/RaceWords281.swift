import Foundation

/*
 * 2.81 (his words, 29 December 2026: "One heading (short). Some describing text. Some more detail in grey"). A plan
 * writes everything about the race into one cell: its name, its date, the course and what to do on the day. No page
 * prints that cell: it shows the name, and at most the two short lines made here. The plan keeps its own words.
 */
public struct RaceWords281: Equatable, Sendable {
    /* "IRONMAN 70.3 Jönköping": what the race is called, never a sentence. */
    public let name: String
    /* "Lake Vättern · rolling Småland · lakeside": the first words in brackets after each part. */
    public let course: String?
    /* "Steady swim, controlled effort on the bike.": what the plan says about the day. */
    public let plan: String?

    public static let longest = 40

    public init(_ full: String) {
        // A line break ends the name as a comma does.
        var t = full.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\\s*[\r\n]+\\s*", with: "; ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        // "RACE \u{2014}", "Race day:", "A race:", "11 July 2027:": not its name. "Race to the lake" is a name and stays.
        let lead = "^((the |[abc][ -]|key |main )?race([ -]?day)?|" + Self.date + ")\\s*([:;,\u{2014}\u{2013}\u{00B7}]|[.-](?= |$))+\\s*"
        for _ in 0..<3 {
            guard let r = t.range(of: lead, options: [.regularExpression, .caseInsensitive]) else { break }
            t.removeSubrange(r)
        }
        var end = t.endIndex
        for mark in [", ", ": ", "; ", " \u{2014} ", " \u{2013} ", " - ", " (", " / ", " \u{00B7} "] {
            if let r = t.range(of: mark), r.lowerBound > t.startIndex, r.lowerBound < end { end = r.lowerBound }
        }
        if let dot = Self.fullStop(in: t[..<end]) { end = dot }
        var short = String(t[..<end]).trimmingCharacters(in: CharacterSet(charactersIn: " .,:;"))
        if short.count > Self.longest {
            let cut = short.prefix(Self.longest)
            short = String(cut.lastIndex(of: " ").map { cut[..<$0] } ?? cut) + "\u{2026}"
        }
        let bare = ["race", "raceday", "race day", "race-day"].contains(short.lowercased())
        name = short.isEmpty || bare ? "Race day" : short.prefix(1).uppercased() + short.dropFirst()

        let rest = String(t[end...])
        // The day's own words come after the first full stop outside brackets.
        let stop = Self.fullStop(in: rest[...]).map { rest.index(after: $0) }
        let about = stop.map { String(rest[..<$0]) } ?? rest
        var places: [String] = []
        var from = about.startIndex
        while let r = about.range(of: "\\([^()]+\\)", options: .regularExpression, range: from..<about.endIndex) {
            let first = about[r].dropFirst().dropLast().components(separatedBy: CharacterSet(charactersIn: ",;")).first ?? ""
            let word = first.trimmingCharacters(in: .whitespaces)
            if !word.isEmpty, word.count <= 30 { places.append(word) }
            from = r.upperBound
        }
        course = places.isEmpty ? nil : places.prefix(3).joined(separator: " \u{00B7} ")

        var day = stop.map { String(rest[$0...]).trimmingCharacters(in: .whitespaces) } ?? ""
        // "Execute the plan: steady swim, …" says it all after the colon.
        if let r = day.range(of: ": "), day.distance(from: day.startIndex, to: r.lowerBound) <= 25 { day = String(day[r.upperBound...]) }
        if day.count > 110 {
            let cut = day.prefix(110)
            if let r = cut.range(of: "[,;.] ", options: [.regularExpression, .backwards]) { day = String(cut[..<r.lowerBound]) + "." }
            else { day = String(cut.lastIndex(of: " ").map { cut[..<$0] } ?? cut) + "\u{2026}" }
        }
        plan = day.count < 4 ? nil : day.prefix(1).uppercased() + day.dropFirst()
    }

    /* "11 July 2027", "Sunday, 11 July 2027", "Sun 11.7.2027", "2027-07-11". */
    private static let date = "((mon|tue|wed|thu|fri|sat|sun|m\u{00E5}n|tis|ons|tor|fre|l\u{00F6}r|s\u{00F6}n|die|mit|don|sam|son)\\p{L}*\\.?,? )?\\d{1,4}"
        + "([./-]\\d{1,2}[./-]\\d{1,4}|\\.? (jan|feb|mar|m\u{00E4}r|apr|may|mai|maj|jun|jul|aug|sep|oct|okt|nov|dec|dez)\\p{L}*\\.?( \\d{4})?)"

    /* Short words with a stop that ends nothing. */
    private static let abbreviations: Set<String> = ["st", "sta", "ste", "mt", "dr", "nr", "no", "ca", "c", "approx", "bzw", "vs", "mr", "mrs",
        "mon", "tue", "wed", "thu", "fri", "sat", "sun", "jan", "feb", "mar", "apr", "jun", "jul", "aug", "sep", "sept", "oct", "okt", "nov", "dec", "dez"]

    /*
     * The first full stop that ends a sentence: outside brackets, a space and a capital letter after it, and no
     * abbreviation or day of the month before it ("St. P\u{00F6}lten", "approx. 900 m", "11. Juli" and "21.1 km" are not ends).
     */
    private static func fullStop(in t: Substring) -> String.Index? {
        var depth = 0
        for i in t.indices {
            if t[i] == "(" { depth += 1 } else if t[i] == ")" { depth = max(0, depth - 1) }
            guard depth == 0, t[i] == ".", i > t.startIndex else { continue }
            let next = t.index(after: i)
            guard next < t.endIndex, t[next] == " ", let first = t[t.index(after: next)...].first, first.isUppercase else { continue }
            let word = String(t[..<i].reversed().prefix { !$0.isWhitespace && $0 != "(" }.reversed()).lowercased()
            if !abbreviations.contains(word), !(word.count <= 2 && word.allSatisfy(\.isNumber)) { return i }
        }
        return nil
    }
}
