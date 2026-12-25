import Foundation

/*
 * 2.50 (T10): one name for the door he taps to say he is not well. It was "Unwell" (the sixth
 * face), "Not well?" (the pill and the session's More entry), "I'm ill" (the plate's row and its
 * page) and "Not well after all" (on the way back). Now every door says "Not well".
 * 2.56: ONE door, the grey button beside Today's title; its page asks only which days he is sick.
 *
 * Only words: the stored feel stays 0 (`Feel.unwell`), identifiers stay as they were.
 */
public enum NotWellWords {
    /* The door on Today, and the title of the page it opens (2.56: the page asks only which days, Sick256). */
    public static let door = "Not well"

    /*
     * His own words for "not well", old and new, as the illness gate reads them in a note
     * or a question: "unwell" (the face's old word) and "not well" (its new one).
     */
    public static func saysNotWell(_ text: String) -> Bool {
        let words = text.lowercased().split(whereSeparator: { !($0.isLetter || $0 == "\u{2019}" || $0 == "'") }).map(String.init)
        if words.contains("unwell") { return true }
        return zip(words, words.dropFirst()).contains { $0 == "not" && $1 == "well" }
    }
}
