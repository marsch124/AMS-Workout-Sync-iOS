import Foundation

/*
 * 2.49 "What happens next". Every status Today can show ends with exactly one
 * sentence that begins "Next:" and says the next step and its day. The words
 * that depend on a rule (when a card closes, when a session leaves a list, how
 * a pause ends) are worked out here, so a test can hold them to the rule.
 *
 * Also the Stop sign page's own words about the pause (2.49: the pause starts
 * only on a tap, never by opening the page).
 */
public enum TodayNext {

    /* "Mon 14 Dec" */
    public static func dayWords(_ key: String) -> String {
        guard let d = parseDayKey(key) else { return key }
        let f = DateFormatter()
        f.calendar = utc; f.timeZone = utc.timeZone; f.locale = Locale(identifier: "en_GB"); f.dateFormat = "EEE d MMM"
        return f.string(from: d)
    }

    /* An open suggestion card: it closes after `closesOn` (SuggestionKeep.closeStale), as "Keep my plan". */
    public static func card(closesOn: String, today: String, illness: Bool = false) -> String {
        let when = closesOn <= today ? "tonight" : "on \(RuleBookWords.day(closesOn)) night"
        // 2.49.5: the illness card's line uses its own button's words.
        if illness { return "Next: the card closes \(when) if you do not answer; you then \(RuleBookWords.illKeep.lowercased())." }
        return "Next: the card closes \(when) if you do not answer; your plan then stays as it is."
    }

    /* "Changed": the Undo on Today lasts until the day ends; the change itself stays in the list of changes. */
    public static let changed = "Next: Undo stays here until midnight; after that you find it in Settings \u{203A} Changes to the plan."

    /* Suggestions paused by the Stop sign: only "A doctor has seen me" ends it (RuleBook.ladderStep). */
    public static func paused(since: String) -> String {
        "Next: paused since \(dayWords(since)), and it stays so until you tap \u{201C}\(RuleBookWords.doctorSeenButton)\u{201D} under \(NotWellWords.door) \u{203A} \(NotWellWords.sheetDoctor)."
    }

    /* The days Today keeps a past, unrecorded session in its list. */
    public static let earlierDays = 7

    /* The list of earlier, unrecorded sessions: a session leaves it once it is more than seven days old. */
    public static func earlier(oldestDay: String) -> String {
        let leaves = PlanView.addDays(oldestDay, earlierDays + 1)
        return "Next: open each one and tap Done if you did it, Missed if not; left alone, the oldest leaves this list on \(dayWords(leaves))."
    }

    /* The week card when it says "behind": nothing is made up (rule L8), and the count starts afresh on Monday. */
    public static func weekBehind(today: String) -> String {
        let monday = PlanView.addDays(PlanView.weekStart(today), 7)
        return "Next: mark done what you did; missed time is gone, and a new week starts on \(dayWords(monday))."
    }

    /* The Sunday card: it stays until Monday morning (Reminders.cardUntilMinutes). */
    public static func sundayCard(monday: String) -> String {
        let m = Reminders.cardUntilMinutes
        let clock = String(format: "%02d:%02d", m / 60, m % 60)
        return "Next: this card closes by itself on \(dayWords(monday)) at \(clock); the sessions are in your plan either way."
    }

    /* The Next week offers (the rules' and the Coach's): they leave Today when Monday ends. */
    public static func nextWeekOffers(monday: String) -> String {
        "Next: nothing changes without your tap; these offers leave Today when \(dayWords(monday)) ends."
    }

    // MARK: the Stop sign page (2.49)

    public static let pauseButton = "Pause suggestions"
    public static let pauseByMistake = "I tapped this by mistake"
    /* Before the tap: what the tap does, and how the pause ends. One sentence a line. */
    public static let beforePause = [
        "Opening this page changes nothing.",
        "If one of these signs is yours, tap \u{201C}Pause suggestions\u{201D}: the app then makes no training suggestions and sends no reminders.",
        "The pause ends only when you tap \u{201C}A doctor has seen me\u{201D} on this page; a tap by mistake can be taken back the same day."
    ]

    /* While paused (also a pause an older build started by opening the page): since when, and how it ends. */
    public static func whilePaused(since: String, today: String) -> [String] {
        var out = ["Suggestions and reminders are paused since \(dayWords(since)).",
                   "They start again when you tap \u{201C}\(RuleBookWords.doctorSeenButton)\u{201D}."]
        if since == today { out.append("Tapped by mistake? You can take it back today.") }
        return out
    }
}
