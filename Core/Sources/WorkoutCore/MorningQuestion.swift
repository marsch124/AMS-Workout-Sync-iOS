import Foundation

/*
 * How the card "How do you feel?" stands at the top of Today (2.36).
 *
 * Until 2.35 the card went away once the day was answered and only the grey
 * words "Feeling bad" stayed; a tap on them brought it back, which nothing on
 * the screen said — and it was the one way to Unwell. Now the faces stay all
 * day, small once answered (his asks of 7 December 2026: "can't see How do you
 * feel?", then "the faces thing, but smaller").
 */
public enum MorningQuestion: Equatable {
    /* Six big faces with their words; with an answer also "Anything to add?". */
    case full
    /* One row: the question and six small faces, today's answer framed. */
    case slim
    /* Another app gave today's answer: its line says so, no faces here. */
    case hidden

    /*
     * `answerFromNeighbour`: today's answer in the diary came from another app.
     * `neighbourWaiting`: a note of today is waiting to be taken over. It counts only while the
     * day has no answer: his own answer is written into the same notes, and must not hide the card.
     */
    public static func look(answered: Bool, answerFromNeighbour: Bool, neighbourWaiting: Bool, noting: Bool) -> MorningQuestion {
        // He is choosing or adding a few words: the whole card, whoever answered before.
        if noting { return .full }
        if answered { return answerFromNeighbour ? .hidden : .slim }
        return neighbourWaiting ? .hidden : .full
    }
}
