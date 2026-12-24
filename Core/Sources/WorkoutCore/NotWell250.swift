import Foundation

/*
 * 2.50 (T10): one name for the door he taps to say he is not well. It was "Unwell" (the sixth
 * face), "Not well?" (the pill and the session's More entry), "I'm ill" (the plate's row and its
 * page) and "Not well after all" (on the way back). Now every door says "Not well"; the page it
 * opens is titled "Not well", and its first choice is "Stop sign", in red.
 *
 * Only words: the stored feel stays 0 (`Feel.unwell`), identifiers stay as they were.
 */
public enum NotWellWords {
    /* The door, on every screen: the face, the pill, the More entry, the way-back button. */
    public static let door = "Not well"
    /* The page the door opens. */
    public static let pageTitle = door
    /* Its first choice, in red. */
    public static let stopSignChoice = "Stop sign"
    /* Its second choice, and the title of the page it opens (was "I'm ill"). */
    public static let illnessChoice = "Illness"
    /* Where the Stop sign page is, as said by the app and by Claude. */
    public static let whereStopSign = "the doctor list is under Not well, the button beside the title on Today"

    /* 2.53 (his pick "One button, one sheet"): the ONE sheet behind the Not well button at Today's title. */
    public static let sheetRest = "Rest today"
    public static let sheetRestLine = "Today\u{2019}s sessions become rest. Nothing is owed."
    public static let sheetIll = "I am ill"
    public static let sheetIllLine = "Training stops, and the way back starts when you feel well."
    public static let sheetDoctor = "When to see a doctor"
    public static let sheetDoctorLine = "The signs that need a doctor before you train again."
    /* The red face on the morning question only records how he feels. */
    public static let faceOnlyRecords = "Recorded. If you want to rest or are ill, tap Not well beside the title."
    public static let sinceWhen = "Since when?"
    public static let restDone = "Today is a rest day now."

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
