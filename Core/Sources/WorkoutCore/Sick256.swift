import Foundation

/*
 * 2.56 "Not well", built anew (his decision, 25 Dec 2026).
 *
 * His rule: the app never asks what is wrong with him. It asks only which days
 * he is sick and when he is back. When he is back the plan goes on in full: no
 * lighter days, no steps.
 *
 * Being sick is a break of kind Ill (Breaks253), kept beside the breaks he
 * enters himself, in the same shared note — so it travels to his other devices
 * and its days are never counted as missed.
 *
 *   Sick256.saved(...)     the Not well page's Save: one break from the first sick day
 *   Sick256.now(...)       the sick break that covers today (Today's coral card), or nil
 *   Sick256.back(...)      "I am back": the break ends yesterday
 *   Sick256.takeOver(...)  taps made before 2.56 (kinds of illness, the way back): read once,
 *                          turned into a break, and cleared — the way back never returns
 *
 * A sick break's name is "sick|<first day>": two devices that save the same
 * first day write the SAME break, and the later save stands (Breaks253.join).
 *
 * Pure: no clock but the `today` and `now` handed in, no files.
 */
public enum Sick256 {

    public static let idPrefix = "sick|"
    public static func id(from: String) -> String { idPrefix + from }

    // MARK: words

    public static let pageTitle = NotWellWords.door
    public static let firstHeading = "First sick day"
    public static let lastHeading = "Last sick day"
    public static let today = "Today"
    public static let yesterday = "Yesterday"
    public static let pickDay = "Pick a day"
    public static let dontKnow = "I don\u{2019}t know yet"
    public static let pageLine = "No training on these days. Nothing counts as missed."
    public static let backButton = "I am back"
    public static let changeButton = "Change days"
    public static let welcomeBack = "Welcome back. Your plan goes on from today."

    /* The main button says what it does: "Save: sick today", "Save: sick from today", "Save: sick 24–26 Dec". */
    public static func saveWords(first: String, last: String?, today: String) -> String {
        func word(_ day: String) -> String? {
            day == today ? "today" : (day == PlanView.addDays(today, -1) ? "yesterday" : nil)
        }
        guard let last else {
            return "Save: sick from " + (word(first) ?? Breaks253.span(from: first, to: first))
        }
        if last <= first { return "Save: sick " + (word(first) ?? Breaks253.span(from: first, to: first)) }
        return "Save: sick " + Breaks253.span(from: first, to: last)
    }

    /* "Sick since Fri 25 Dec" */
    public static func cardTitle(_ b: TrainingBreak) -> String { "Sick since " + Breaks253.dayWords(b.from) }

    /* "Day 3. Training is paused. Nothing counts as missed." — with the last day when he has set one. */
    public static func cardLine(_ b: TrainingBreak, today: String) -> String {
        let n = max(1, RuleBook.daysBetween(b.from, today) + 1)
        var out = "Day \(n)."
        if let to = b.to, to >= today { out += to == today ? " Last sick day: today." : " Last sick day: \(Breaks253.dayWords(to))." }
        return out + " Training is paused. Nothing counts as missed."
    }

    // MARK: the break that runs

    /* A break made by the Not well page (or taken over from an older version's taps as still running). */
    public static func isSick(_ b: TrainingBreak) -> Bool { b.id.hasPrefix(idPrefix) }

    /* Every break of kind Ill among the kept ones that covers `today`: it began on or before today and has not ended before it. */
    public static func covering(_ entered: [TrainingBreak], today: String) -> [TrainingBreak] {
        entered.filter { !$0.removed && $0.kind == .ill && $0.from <= today && ($0.to ?? today) >= today && parseDayKey($0.from) != nil }
            .sorted { ($0.from, $0.id) < ($1.from, $1.id) }
    }

    /*
     * The sick break Today shows: the ones that cover today, read as ONE (the earliest first day; still
     * open if any of them is, else the latest last day). Nil: he is not sick today.
     */
    public static func now(_ entered: [TrainingBreak], today: String) -> TrainingBreak? {
        let all = covering(entered, today: today)
        guard let first = all.first else { return nil }
        let open = all.contains { $0.to == nil }
        return TrainingBreak(id: first.id, kind: .ill, from: first.from, to: open ? nil : all.compactMap(\.to).max(),
                             at: all.map(\.at).max() ?? first.at)
    }

    /*
     * The days AFTER today up to a last sick day he has set (at most 60): drawn as paused on Today's
     * Tomorrow line and in the week, like the sick days behind him. Only drawn — no counted figure reads them.
     */
    public static func daysAhead(_ entered: [TrainingBreak], today: String) -> Set<String> {
        guard let to = now(entered, today: today)?.to, to > today else { return [] }
        let n = min(RuleBook.daysBetween(today, to), 60)
        return Set((1...max(1, n)).map { PlanView.addDays(today, $0) })
    }

    /* Tomorrow's line while a set last sick day reaches it. */
    public static let tomorrowWords = "Sick: training is paused"

    /* Every day inside a break of kind Ill, up to `today` — the days after which nothing is ever made lighter. */
    public static func sickDays(_ breaks: [TrainingBreak], today: String) -> Set<String> {
        Breaks253.breakDays(breaks.filter { $0.kind == .ill }, today: today)
    }

    /*
     * What the rule book is handed while he is sick: "resting since the first sick day", which keeps every
     * suggestion to train away (RuleBook.ladderStep). Not sick: nothing — whatever taps an older version left.
     */
    public static func health(_ entered: [TrainingBreak], today: String, done: RBDoneDays? = nil) -> RBHealthTaps {
        var h = RBHealthTaps()
        if let b = now(entered, today: today) { h.illSince = b.from; h.illness = .belowNeck }
        h.done = done
        return h
    }

    // MARK: Save, and I am back

    private static func stamped(_ b: TrainingBreak, over old: TrainingBreak?, now: Date) -> TrainingBreak {
        var out = b
        out.at = max(now, (old?.at ?? Date(timeIntervalSince1970: 0)).addingTimeInterval(0.001))
        out.endedBy = nil
        out.auto = 0
        return out
    }

    /*
     * The Not well page's Save. One break from `first` (never after today) to `last` (never before the first
     * day; it may lie ahead; nil: he does not know yet). Returned: the breaks to join into the kept ones —
     * the new one, and a Remove for each break in `replacing` (the ones "Change days" opened) that it takes
     * the place of. Saving the same first day twice, on one device or on two, gives one break.
     */
    public static func saved(first: String, last: String?, replacing: [TrainingBreak] = [], in entered: [TrainingBreak],
                             today: String, now: Date) -> [TrainingBreak] {
        let from = min(first, today)
        let to = last.map { max(from, $0) }
        let name = id(from: from)
        var out: [TrainingBreak] = []
        for old in replacing where old.id != name && !old.removed { out.append(Breaks253.removed(old, now: now)) }
        let have = entered.first { $0.id == name }
        out.append(stamped(TrainingBreak(id: name, kind: .ill, from: from, to: to), over: have, now: now))
        return out
    }

    /*
     * "I am back": every sick break that covers today ends yesterday. One that began today is removed, so
     * today is a training day again. Returned: the breaks to join into the kept ones.
     */
    public static func back(_ entered: [TrainingBreak], today: String, now: Date) -> [TrainingBreak] {
        let yesterday = PlanView.addDays(today, -1)
        return covering(entered, today: today).map { b in
            if b.from >= today { return Breaks253.removed(b, now: now) }
            var out = b
            out.to = yesterday
            return stamped(out, over: b, now: now)
        }
    }

    /*
     * Two devices: "I am back" on one must hold over what the other still had open (a Change days made
     * before it, which removed one break and added another). Every mark "sickback|<day>" (`said`, with the
     * moment of the tap) ends each sick break that covers that day and was last changed BEFORE the tap: the
     * day before, or removed when it began that day. A Save or Change days made after the tap stands.
     * The rewrite carries the tap's own moment, so both devices write the same. Empty: all stand right.
     */
    public static func heldBack(_ entered: [TrainingBreak], said: [String: Date]) -> [TrainingBreak] {
        var out: [String: TrainingBreak] = [:]
        for (key, at) in said.sorted(by: { $0.key < $1.key }) where key.hasPrefix(backPrefix) {
            let day = String(key.dropFirst(backPrefix.count))
            guard parseDayKey(day) != nil else { continue }
            for b in entered.map({ out[$0.id] ?? $0 }) where !b.removed && b.kind == .ill && isSick(b) && b.at < at
                && b.from <= day && (b.to ?? day) >= day {
                var x = b
                if b.from >= day { x.removed = true } else { x.to = PlanView.addDays(day, -1) }
                x.at = at; x.endedBy = nil; x.auto = 0
                out[b.id] = x
            }
        }
        return out.values.sorted { ($0.from, $0.id) < ($1.from, $1.id) }
    }

    private static let backPrefix = "sickback|"

    /*
     * Do the days away `from…to` END in sick days? Then they are sick days, not "days away": no Welcome
     * back, nothing lighter. True when fewer than four days (Breaks253.askAfterDays — what counts as days
     * away at all) lie between his last sick day in them and their end. Sick at the start of a long gap: false.
     */
    public static func endsInSickDays(from: String, to: String, sickDays: Set<String>) -> Bool {
        guard let last = sickDays.filter({ $0 >= from && $0 <= to }).max() else { return false }
        return RuleBook.daysBetween(last, to) < Breaks253.askAfterDays
    }

    /* The name "Welcome back. Your plan goes on from today." is kept under, on the day he tapped I am back. */
    public static func backKey(_ day: String) -> String { "sickback|" + day }

    /*
     * Today says once "Welcome back. Your plan goes on from today.": on the day he tapped I am back
     * (`said`), and on the day after the last sick day he had set himself. Never while he is sick.
     */
    public static func welcomesBack(_ entered: [TrainingBreak], said: Set<String>, today: String) -> Bool {
        guard now(entered, today: today) == nil else { return false }
        if said.contains(backKey(today)) { return true }
        let yesterday = PlanView.addDays(today, -1)
        return entered.contains { !$0.removed && $0.kind == .ill && $0.to == yesterday && $0.endedBy == nil && $0.id.hasPrefix(idPrefix) }
    }

    // MARK: taps made before 2.56

    /*
     * The illness taps of 2.55 and earlier (and of a device still on such a version), read once:
     *   · still ill (no well day said)   → a sick break that runs, from its first ill day;
     *   · well said (a way back ran, or
     *     is long over)                  → a break with an end, as the list of breaks showed it before —
     *                                      but never reaching today: the plan goes on in full from today;
     *   · the Stop sign                  → nothing: there is no pause any more.
     * Returned: the taps with all of that cleared (the days he trained stay), and the breaks to join into
     * the kept ones. `stamp`: when those taps were made — the break carries it, so two devices that read
     * the same taps write the same break, and anything he does himself afterwards stands over it.
     * `entered`: the breaks kept so far. Nothing to do: `add` is empty.
     */
    public static func takeOver(_ h: RBHealthTaps, stamp: Date, settings: RuleBookSettings = RuleBookSettings(),
                                entered: [TrainingBreak] = [], today: String) -> (health: RBHealthTaps, add: [TrainingBreak]) {
        var add: [TrainingBreak] = []
        if let first = RuleBook.wayBackStart(h), parseDayKey(first) != nil {
            let from = min(first, today)
            if h.symptomFreeSince == nil {
                // Never a second running break over days a SICK break already names (his own, or an earlier
                // take-over). A break of another kind over that day (Travel, Other) does not make him well.
                let named = entered.contains { $0.id == id(from: from) || (!$0.removed && $0.kind == .ill && $0.from <= from && ($0.to ?? today) >= from) }
                if !named { add.append(TrainingBreak(id: id(from: from), kind: .ill, from: from, to: nil, at: stamp)) }
            } else {
                if var b = Breaks253.illness(h, settings: settings), let to = b.to {
                    b.to = min(to, PlanView.addDays(today, -1))
                    b.at = stamp
                    if let end = b.to, end >= b.from { add.append(b) }
                }
                // An earlier take-over (he was still ill then) left "sick|<the same first day>" running. He has
                // said well on an old device since: that break goes — unless he changed it himself afterwards.
                if let open = entered.first(where: { $0.id == id(from: from) && !$0.removed && $0.to == nil }), open.at < stamp {
                    var gone = open
                    gone.removed = true
                    gone.at = stamp
                    add.append(gone)
                }
            }
        }
        var out = RBHealthTaps()
        out.done = h.done
        return (out, add)
    }

    /*
     * Old taps that say "still ill" and wait to be taken over (iCloud not met yet, or a device that may not
     * change the plan): the running sick break they will become, so he is read as sick everywhere at once —
     * the coral card, the rule book, the grey days. Nil: nothing waits, or a sick break already names the day.
     */
    public static func waiting(_ h: RBHealthTaps, stamp: Date, entered: [TrainingBreak], today: String) -> TrainingBreak? {
        guard hasOldTaps(h), h.symptomFreeSince == nil else { return nil }
        return takeOver(h, stamp: stamp, entered: entered, today: today).add.first { isSick($0) && !$0.removed && $0.to == nil }
    }

    /*
     * A device still on 2.55 ends a running sick break by itself when he trains (its own rule has no
     * exception for "sick|…": `endedBy` set, a last day, `auto` raised, `at` untouched). 2.56 puts each such
     * break back as he saved it — running — with `auto` raised once more, so it stands on every device.
     * `endedBy` stays: the old version then sees "already ended by that session" and leaves the break alone.
     * His own I am back or Change days carry a later `at` and no `endedBy`: never touched. Empty: all stand right.
     */
    public static func unended(_ entered: [TrainingBreak]) -> [TrainingBreak] {
        entered.compactMap { b in
            guard !b.removed, isSick(b), b.endedBy != nil, b.to != nil else { return nil }
            var out = b
            out.to = nil
            out.auto = b.auto + 1
            return out
        }
    }

    /* The taps hold something from before 2.56 that `takeOver` would clear. */
    public static func hasOldTaps(_ h: RBHealthTaps) -> Bool {
        var plain = h
        plain.done = nil
        return plain != RBHealthTaps()
    }

    // MARK: lighter days an older version made

    /*
     * The sets of lighter days (BackPlan253) that must not stand from today on: every set the old way back
     * made ("ill|…", "tests|…"), and a set made after days away that ended in sick days (endsInSickDays)
     * (`madeOn`: the day each set was made, BackFacts253). The app
     * takes their lines from today on back (BackPlan253.undo), so the plan's own minutes stand again.
     */
    public static func setsToTakeBack(standing: [String], madeOn: [String: String] = [:], asked: Set<String> = [],
                                      sickDays: Set<String>, today: String) -> [String] {
        standing.filter { key in
            // Never a set he asked for himself ("Make the days lighter now").
            guard !asked.contains(askedKey(key)) else { return false }
            if key.hasPrefix("ill|") || key.hasPrefix("tests|") { return true }
            guard key.hasPrefix("away|") else { return false }
            // "away|<last day trained>…": the days away began the day after it, and ended the day before the
            // set was made (or before his first session back, when the name carries it: "…|back<day>").
            let last = String(key.dropFirst(5).prefix(10))
            guard parseDayKey(last) != nil else { return false }
            let from = PlanView.addDays(last, 1)
            var end = madeOn[key] ?? today
            if let r = key.range(of: "|back") { end = min(end, String(key[r.upperBound...].prefix(10))) }
            let to = PlanView.addDays(min(end, today), -1)
            return to >= from && endsInSickDays(from: from, to: to, sickDays: sickDays)
        }
    }

    /* The name his own tap on "Make the days lighter now" is kept under, for that set. */
    public static func askedKey(_ set: String) -> String { "asked|" + set }

    /* Said once on Today when the app has taken lighter days of an older version back. */
    public static let takenBackWords = "Your plan is back in full. The lighter days from before are taken back."
    public static let couldNotSave = "Could not save. Try again."
}
