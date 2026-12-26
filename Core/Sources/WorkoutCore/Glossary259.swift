import Foundation

/*
 * 2.59 (his pick, 26 Dec 2026: Tri Glossary merged into this app): the words of the sport, each with
 * a plain explanation. The terms are in GlossaryData259.swift; here is how they are listed and searched.
 */
public struct GlossaryTerm: Equatable, Identifiable, Sendable {
    public let term: String
    /* What an abbreviation stands for; nil when the term is no abbreviation. */
    public let full: String?
    public let def: String
    public let category: String
    /* How the word is used in a sentence; only a few terms have one. */
    public let example: String?
    public var id: String { term }

    public init(_ term: String, _ full: String?, _ def: String, _ category: String, example: String? = nil) {
        self.term = term; self.full = full; self.def = def; self.category = category; self.example = example
    }

    /* The whole term as plain text, for Copy. */
    public var copyText: String {
        var lines = [full.map { "\(term) (\($0))" } ?? term, def]
        if let example { lines.append(example) }
        return lines.joined(separator: "\n")
    }
}

public enum Glossary {
    /* Every term, A to Z. */
    public static let terms: [GlossaryTerm] = data.sorted { plain($0.term) < plain($1.term) }

    public static func count(in category: String) -> Int { terms.filter { $0.category == category }.count }

    /*
     * The terms to show. Every word typed must be found somewhere in a term (its name, what it stands
     * for, its explanation, its example or its category). A term whose NAME fits comes before one where only the
     * explanation fits; inside each group A to Z. No words typed = all terms of the category.
     */
    public static func find(_ search: String, category: String? = nil, in all: [GlossaryTerm] = terms) -> [GlossaryTerm] {
        let pool = category.map { c in all.filter { $0.category == c } } ?? all
        // A pasted page of text is cut to its first 200 letters and 8 words, so typing never stalls.
        let whole = String(plain(String(search.prefix(2000))).split(whereSeparator: { $0.isWhitespace }).joined(separator: " ").prefix(200))
        var words: [String] = []
        for w in whole.split(separator: " ").map(String.init) where !words.contains(w) && words.count < 8 { words.append(w) }
        guard !words.isEmpty else { return pool }
        var hits: [(rank: Int, place: Int, term: GlossaryTerm)] = []
        for (place, t) in pool.enumerated() {
            let name: String, full: String, hay: String
            if let f = folded[t.term] { (name, full, hay) = f } else { (name, full, hay) = fold(t) }
            guard words.allSatisfy({ hay.contains($0) }) else { continue }
            let rank: Int
            if name == whole { rank = 0 }
            else if name.hasPrefix(whole) { rank = 1 }
            else if words.allSatisfy({ name.contains($0) }) { rank = 2 }
            else if words.allSatisfy({ (name + " " + full).contains($0) }) { rank = 3 }
            else { rank = 4 }
            hits.append((rank, place, t))
        }
        return hits.sorted { ($0.rank, $0.place) < ($1.rank, $1.place) }.map(\.term)
    }

    /* Each built-in term's searchable text, folded once. */
    private static let folded: [String: (String, String, String)] = Dictionary(uniqueKeysWithValues: data.map { ($0.term, fold($0)) })

    private static func fold(_ t: GlossaryTerm) -> (String, String, String) {
        let name = plain(t.term), full = plain(t.full ?? "")
        return (name, full, name + " " + full + " " + plain(t.def) + " " + plain(t.example ?? "") + " " + plain(t.category))
    }

    /* "450 terms" · "12 of 450 terms" · "No term fits" */
    public static func countWords(shown: Int, of all: Int) -> String {
        if shown == 0 { return "No term fits" }
        if shown == all { return all == 1 ? "1 term" : "\(all) terms" }
        return "\(shown) of \(all) terms"
    }

    /* Small letters, no accents, curly quotes straight: "Café" is found by "cafe", "VO₂" stays as typed; a long dash is found by a typed hyphen. */
    static func plain(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en"))
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "–", with: "-").replacingOccurrences(of: "—", with: "-")
    }
}
