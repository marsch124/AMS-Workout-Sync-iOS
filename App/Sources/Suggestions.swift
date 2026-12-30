import Foundation
import SwiftUI
import Combine
import WorkoutCore

/*
 * The app's side of the rule book: it builds what the engine reads from the
 * plan, the morning answers and his own taps; asks for a card when Today
 * appears, after the morning answer and after a session is logged; keeps
 * every card and his answer in suggestions.json; and writes a card he takes
 * into the plan through the Store, so it lands in "Changes to the plan" with
 * a why-line and one Undo.
 *
 * The app suggests, he decides: nothing in the plan moves without his tap.
 * One card a day at most, and only once the plan lives in this app. Cards
 * are made on the iPhone only: the log is kept on each device, and two
 * devices each making their own card would make two. Stop sign and "I'm
 * ill" are shared with his other devices through iCloud (pause.json,
 * PlanCloud), so a pause tapped on the iPad or Mac quietens the iPhone.
 *
 * A log or week-cap file that cannot be read means nothing is shown — never
 * a guess — and the file is left exactly as it was.
 */
@MainActor
final class SuggestionKeeper: ObservableObject {
    static let shared = SuggestionKeeper()

    /* The words he reads when a card no longer fits, and when its notes cannot be read. */
    static let staleWords = "The plan has changed since this suggestion, so it was put away."
    static let unreadableWords = "The suggestions\u{2019} own notes could not be read, so suggestions are resting. Your plan is untouched."
    static let goneWords = "This change is no longer in your plan."
    static let changedAgainWords = "This session was changed again since, so nothing was undone."

    /* One calm grey line where the card was, for the rest of the day. */
    struct Notice: Equatable {
        let day: String
        let text: String
        let id: String
    }

    @Published private(set) var keep = SuggestionKeep()
    /* False when suggestions.json is there but cannot be read: then nothing is shown or written. */
    @Published private(set) var readable = true
    @Published private(set) var notice: Notice?
    /* 2.53: he is back, a step waits, the lighter days (BackNow), and the one line after an Undo. */
    @Published private(set) var back = BackNow()
    @Published private(set) var backNotice: String?

    private weak var store: Store?
    private var bag: Set<AnyCancellable> = []
    private var loggedToday: Int?
    /* weekCap[w] of the plan as taken in, frozen once per plan (its taken-in moment beside it). */
    private var caps: [Int: Int]?
    private var capsFor: Double?
    @Published private(set) var capsUnreadable = false
    /* The engine's view of the plan, kept per plan version: rebuilt only when the plan changes. */
    private var cached: (key: String, input: RuleBookInput)?
    /* The last check asked, so Today appearing again with nothing new runs nothing. */
    private var lastCheck: String?
    /* A tap on "Take it" being written: a second one meanwhile is ignored. */
    private var taking = false
    /* Cards he has touched ("Other choice" opened, or a tap on the card): a late answer from Claude leaves them as they are. */
    private var touchedCards: Set<String> = []

    private var supportURL: URL { FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0] }
    private var fileURL: URL { supportURL.appendingPathComponent("suggestions.json") }
    private var capsURL: URL { supportURL.appendingPathComponent("rulebook-caps.json") }

    init() {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_RESET"] != nil {
            try? FileManager.default.removeItem(at: fileURL)
            try? FileManager.default.removeItem(at: capsURL)
        }
        #endif
        if let data = try? Data(contentsOf: fileURL) {
            if let kept = try? SuggestionKeep.decoded(data) { keep = kept } else { readable = false }
            // 2.56: taps of an older version become a break only once iCloud has been met (refreshBack,
            // pauseFromICloud): this file may be stale — he may have said "well" on another device since.
        } else if FileManager.default.fileExists(atPath: fileURL.path) {
            readable = false
        }
    }

    /* Once, from the root view. */
    func attach(_ store: Store) {
        guard self.store !== store else { return }
        self.store = store
        store.$book
            .sink { [weak self] book in
                // Published before it is set: read the new value, ask a moment later.
                guard let self, let book else { return }
                let today = store.today
                let count = book.sessions.filter { $0.dayKey == today && $0.logged }.count
                let before = self.loggedToday
                self.loggedToday = count
                if let before, count > before {
                    DispatchQueue.main.async { self.check(.afterSession) }
                } else if before == nil {
                    // The plan has just been read: Today is on screen.
                    DispatchQueue.main.async { self.todayAppeared() }
                }
                // 2.53: coming back, the way back, the lighter days: looked at again with every change of the plan.
                DispatchQueue.main.async { self.refreshBack() }
            }
            .store(in: &bag)
        Diary.shared.$feel
            .dropFirst()
            .sink { [weak self] feel in
                guard let self, let store = self.store, feel.answer(on: store.today) != nil else { return }
                DispatchQueue.main.async { self.check(.morning) }
            }
            .store(in: &bag)
        // Back to the front in the morning with Today already open: it does not "appear" again.
        NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in self?.todayAppeared() }
            .store(in: &bag)
        // 2.53: the lighter days are made once iCloud has caught up.
        store.cloud.$status.removeDuplicates().map { _ in () }
            .merge(with: store.cloud.$planState.removeDuplicates().map { _ in () })
            .sink { [weak self] _ in DispatchQueue.main.async { self?.refreshBack() } }
            .store(in: &bag)
    }

    var today: String { store?.today ?? PlanView.todayKey() }

    /* The notes read, both of them. */
    var notesReadable: Bool { readable && !capsUnreadable }

    // MARK: when a card may be made and shown

    /* The plan lives here, the switch is on, the file reads. */
    var planReady: Bool {
        guard readable, keep.isOn, let store else { return false }
        return store.canChangePlan
    }

    /* Cards: the same, and on the iPhone. */
    var cardsOn: Bool {
        #if DEBUG
        if debugMode != nil { return readable }
        #endif
        return planReady && Device.isPhone
    }

    /* No card at all while he is sick. */
    private var quiet: Bool { ladder.step != .none }

    /* The card waiting for his answer. */
    var card: SuggestionEntry? { cardsOn && !quiet ? keep.openEntry(on: today) : nil }

    /* A card taken today: its line with Undo (TodayActionLine) shows until the day ends. */
    var changed: SuggestionEntry? { cardsOn ? keep.changedEntry(on: today) : nil }

    /* 2.60: the sessions a card taken today changed, only those with a page to open (there, and no rest day). */
    func sessions(ofCard id: String) -> Set<String> {
        guard let entry = keep.entries.last(where: { $0.id == id }), let store, let book = store.book else { return [] }
        let ids = Set(entry.changeIDs)
        return Set(book.changes.filter { ids.contains($0.id) }.map(\.key).filter { k in
            store.workout(k).map { $0.discipline.id != "rest" } ?? false
        })
    }

    /* Why an Undo tapped on a session's page did nothing: said there, so it is taken away from Today. */
    func takeUndoNotice() -> String? {
        guard let n = todaysNotice, n.id == "suggestion-gone" || n.id == "suggestion-undo-refused" else { return nil }
        notice = nil
        return n.text
    }

    /* The calm line where a card was put away or could not be undone, today only. */
    var todaysNotice: Notice? { notice.flatMap { $0.day == today ? $0 : nil } }

    /* Today appeared: the morning check runs once he has answered, or from 07:00; Sunday evening is the plan review's. */
    func todayAppeared() {
        #if DEBUG
        debugSeed()
        #endif
        refreshBack()
        let hour = Calendar.current.component(.hour, from: Date())
        let sunday = utc.component(.weekday, from: parseDayKey(today) ?? Date()) == 1
        if sunday && hour >= 18 {
            check(.evening)
        } else if Diary.shared.feel.answer(on: today) != nil || hour >= 7 {
            check(.morning)
        } else {
            revalidate()
        }
    }

    /* A version of the plan that changes with every change and every log (the book's own marks). */
    private func version(_ book: PlanBook) -> String {
        let newest = book.stamps.values.max()?.timeIntervalSince1970 ?? 0
        return "\(book.origin.takenAt.timeIntervalSince1970)|\(book.changes.count)|\(book.stamps.count)|\(newest)|\(book.sessions.count)|\(book.extras.count)"
    }

    func check(_ moment: RBMoment) {
        guard cardsOn, planReady, let store, let book = store.book else { return }
        let key = [moment.rawValue, today, version(book), String(describing: Diary.shared.feel.answer(on: today)),
                   String(describing: sick), "\(keep.hurtDays.count)|\(keep.entries.count)|\(keep.isOn)",
                   String(describing: keep.settings), "\(Diary.shared.found.count)",
                   String(describing: AwayStore.current(today: today)),
                   String(describing: keep.hurtStill[today])].joined(separator: "#")
        guard key != lastCheck else { return }
        lastCheck = key
        let was = keep
        belongToPlan(book)
        keep.closeStale(today: today)
        revalidate(save: false)
        if keep.openEntry(on: today) == nil, keep.mayShowNew(on: today),
           let input = input(moment), let s = RuleBook.suggest(input) {
            if keep.add(SuggestionEntry(s, input: input), today: today) { askClaude(s, input: input) }
        }
        if keep != was { save() }
    }

    // MARK: Claude's pick (Settings → Claude)

    /*
     * Right after the rule book has made a card, and only when Claude is on and
     * has a key: ask it to pick from that SAME menu. The card is shown at once
     * with the rule book's own pick; the answer, if a valid one comes back while
     * the card is still open and unchanged, replaces it. Any failure leaves the
     * card as it is. The ask is written into Claude's own log by the client.
     */
    private func askClaude(_ s: Suggestion, input: RuleBookInput) {
        let client = ClaudeClient.shared
        guard client.isOn, s.review == nil, !quiet, let book = store?.book,
              let asked = keep.askable(on: today, ladder: ladder.step), asked.id == s.record.id,
              asked.record.choices == s.record.choices else { return }
        keep.markAsked(asked.id)
        let context = ClaudeContext.make(from: input)
        let planVersion = version(book) + "|\(store?.bookVersion ?? 0)"
        let askedAt = Date()
        // Started on the main actor, so the answer is handled there too.
        Task { @MainActor [weak self] in
            let answer = await client.pick(for: s, context: context)
            self?.claudeAnswered(answer, to: asked, planVersion: planVersion, askedAt: askedAt)
        }
    }

    /* He opened "Other choice" or tapped the card: from now on Claude's answer may not change it. */
    func touched(_ id: String) {
        touchedCards.insert(id)
    }

    /* Used only if nothing moved meanwhile: same day, same plan, same card, no pause, not touched, not late. */
    private func claudeAnswered(_ answer: ClaudeAnswer?, to asked: SuggestionEntry, planVersion: String, askedAt: Date) {
        guard ClaudePick.mayUse(askedAt: askedAt, now: Date(), touched: touchedCards.contains(asked.id)) else { return }
        guard readable, cardsOn, !quiet, ladder.step == .none, let answer, let book = store?.book,
              version(book) + "|\(store?.bookVersion ?? 0)" == planVersion, let input = input(.afterSession) else { return }
        if keep.applyClaude(answer, to: asked, on: today, input: input) { save() }
    }

    /* A new plan taken in: these notes start a fresh log (his answers and taps stay). */
    private func belongToPlan(_ book: PlanBook) {
        if keep.belong(to: book.origin.takenAt.timeIntervalSince1970) { cached = nil }
    }

    /*
     * The open card, checked against the plan as it is now (app back to the
     * front, the plan changed): one that no longer fits is put away quietly.
     */
    func revalidate(save shouldSave: Bool = true) {
        guard readable, let entry = keep.openEntry(on: today), !entry.isReview, entry.record.choice(0)?.isEmpty == false,
              let input = input(.afterSession) else { return }
        guard !SuggestionApply.fits(entry, choice: 0, input: input) else { return }
        keep.putAway(entry.id, .planChanged, on: today)
        if shouldSave { save() }
    }

    // MARK: what the engine reads

    func input(_ moment: RBMoment) -> RuleBookInput? {
        guard let store, let book = store.book, store.canChangePlan else { return nil }
        let key = version(book) + "|\(store.bookVersion)|" + store.today + "|" + String(describing: keep.settings) + "|\(Diary.shared.found.count)"
        var base: RuleBookInput
        if let cached, cached.key == key {
            base = cached.input
        } else {
            guard let frozen = frozenCaps(book, today: store.today) else { return nil }
            base = RuleBook.input(book: book, extras: watchHikes(book), today: store.today,
                                  weekCaps: RuleBook.weekCaps(frozen: frozen, book: book, today: store.today),
                                  importDay: PlanView.todayKey(book.origin.takenAt), settings: keep.settings)
            cached = (key, base)
        }
        base.feel = Diary.shared.feel
        base.moment = moment
        base.log = keep.log
        // 2.56: the rule book is told one thing about his health — sick today, or not (Sick256.health).
        base.health = Sick256.health(sickEntered, today: store.today, done: keep.health.done)
        base.sickDays = Sick256.sickDays(breaks, today: store.today)
        base.hurtDays = keep.hurtDays
        base.away = AwayStore.current(today: store.today)
        base.stillSore = keep.stillSore(on: store.today)
        // 2.53: the days after days away are made lighter by the app itself, so the "back after a break" card rests.
        base.backByItself = true
        return base
    }

    /*
     * Hikes and walks of 30 minutes or more from the watch, as the Load card
     * already keeps them, so a hiking week is not read as days off. One he
     * wrote in as an extra that day already counts and is not counted twice.
     * Fix round (finding 5): handed in as NOT entered as training. The load rules count a hike all the
     * same (RuleBookInput.countsExtra), but a walk the watch saw no longer ends the days away or moves a
     * step of the way back on (BackPlan253.doneDays).
     */
    private func watchHikes(_ book: PlanBook) -> [RBExtra] {
        let written = Set(book.extras.filter { ["hike", "walk"].contains($0.activity) }
            .compactMap { parseDayKey($0.date).flatMap(dayKey) })
        return Diary.shared.found.filter { ["hike", "walk"].contains($0.sport) && $0.minutes >= 30 && !written.contains($0.dayKey) }
            .map { RBExtra(day: $0.dayKey, activity: "hike", minutes: Int($0.minutes.rounded()), countsAsTraining: false) }
    }

    private struct CapsFile: Codable {
        var takenAt: Double
        var caps: [String: Int]
    }

    /* The caps of the plan as taken in, frozen once per plan; a new plan freezes afresh. */
    private func frozenCaps(_ book: PlanBook, today: String) -> [Int: Int]? {
        let stamp = book.origin.takenAt.timeIntervalSince1970
        if let caps, capsFor == stamp { return caps }
        if capsUnreadable { return nil }
        if let data = try? Data(contentsOf: capsURL) {
            if let file = try? JSONDecoder().decode(CapsFile.self, from: data) {
                if file.takenAt == stamp {
                    caps = Dictionary(uniqueKeysWithValues: file.caps.compactMap { k, v in Int(k).map { ($0, v) } })
                    capsFor = stamp
                    return caps
                }
                // Another plan's caps: freeze this one's below.
            } else if (try? JSONDecoder().decode([String: Int].self, from: data)) == nil {
                capsUnreadable = true
                return nil
            }
        } else if FileManager.default.fileExists(atPath: capsURL.path) {
            capsUnreadable = true
            return nil
        }
        let fresh = RuleBook.takenInCaps(book, today: today)
        let file = CapsFile(takenAt: stamp, caps: Dictionary(uniqueKeysWithValues: fresh.map { (String($0.key), $0.value) }))
        do {
            try FileManager.default.createDirectory(at: supportURL, withIntermediateDirectories: true)
            try JSONEncoder().encode(file).write(to: capsURL, options: .atomic)
        } catch {
            return nil
        }
        caps = fresh
        capsFor = stamp
        return fresh
    }

    @discardableResult
    private func save() -> Bool {
        guard readable, let data = try? keep.encoded() else { return false }
        do {
            try FileManager.default.createDirectory(at: supportURL, withIntermediateDirectories: true)
            try data.write(to: fileURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    // MARK: his answer

    /* "Take it" (0) or one of the other choices (1, 2). */
    func take(_ index: Int) {
        guard !taking, readable, let entry = card, let moves = entry.record.choice(index), let store, let book = store.book else { return }
        taking = true
        defer { taking = false }
        guard !moves.isEmpty else {
            keep.answer(entry.id, .took(index), on: today)
            save()
            TodayActionLog.shared.took(card: entry.id, headline: headline(entry, index), today: today)
            return
        }
        let line = headline(entry, index)
        guard let input = input(.afterSession), SuggestionApply.fits(entry, choice: index, input: input),
              !SuggestionApply.alreadyInPlan(entry, headline: line, book: book) else {
            putAway(entry)
            return
        }
        let before = keep
        var logged = false
        let made = store.applySuggestion(moves, input: input, why: SuggestionApply.why(line)) { ids in
            // The log first: a plan changed by a card the log does not know of could be taken again.
            keep.answer(entry.id, .took(index), on: today, changeIDs: ids)
            logged = save()
            if !logged { keep = before }
            return logged
        }
        if made == nil, logged {
            // The plan could not be saved: the card is open again, as it was.
            keep.unanswer(entry.id)
            save()
        } else if made?.isEmpty == true {
            putAway(entry)
        } else if made != nil {
            // 2.49: "Changed your plan: … · Undo" on Today for the rest of the day.
            TodayActionLog.shared.took(card: entry.id, headline: line, today: today)
        }
    }

    /* Nothing written: the card goes, with one calm grey line in its place. */
    private func putAway(_ entry: SuggestionEntry) {
        keep.putAway(entry.id, .planChanged, on: today)
        save()
        notice = Notice(day: today, text: Self.staleWords, id: "suggestion-stale")
    }

    func keepPlan() {
        guard readable, let entry = card else { return }
        keep.answer(entry.id, .keptPlan, on: today)
        save()
        // 2.49: one line where the card was, so the tap leaves something behind.
        TodayActionLog.shared.kept(card: entry.id, today: today)
    }

    func undo() {
        guard readable, let entry = changed, let store else { return }
        if !entry.changeIDs.isEmpty {
            guard let book = store.book else { return }
            let live = SuggestionApply.liveIDs(entry.changeIDs, in: book)
            if live.isEmpty {
                // Put back already (Changes to the plan, a safety copy, another device): nothing to undo.
                keep.undo(entry.id)
                save()
                notice = Notice(day: today, text: Self.goneWords, id: "suggestion-gone")
                return
            }
            guard live.count == entry.changeIDs.count, live.allSatisfy({ book.canUndo($0) }),
                  store.undoSuggestion(entry.changeIDs) else {
                notice = Notice(day: today, text: Self.changedAgainWords, id: "suggestion-undo-refused")
                return
            }
        }
        keep.undo(entry.id)
        save()
        TodayActionLog.shared.forget(subject: entry.id)
    }

    func headline(_ e: SuggestionEntry, _ index: Int) -> String {
        index == 0 ? e.headline : (e.otherHeadlines.indices.contains(index - 1) ? e.otherHeadlines[index - 1] : e.headline)
    }

    // MARK: sick (2.56) — which days, and when he is back

    /* The kept breaks the sick card reads (AMSWS_SICK=<day number> invents a running one for a picture). */
    var sickEntered: [TrainingBreak] {
        #if DEBUG
        if let n = ProcessInfo.processInfo.environment["AMSWS_SICK"].flatMap({ Int($0) }) {
            let from = PlanView.addDays(today, -(max(1, n) - 1))
            return [TrainingBreak(id: Sick256.id(from: from), kind: .ill, from: from, to: nil)]
        }
        #endif
        guard readable else { return [] }
        // Old "still ill" taps that wait for iCloud read as sick at once (Sick256.waiting).
        if let w = Sick256.waiting(keep.health, stamp: keep.illStamp.at, entered: keep.breaks, today: today) { return keep.breaks + [w] }
        return keep.breaks
    }

    /* The sick break that covers today (Today's coral card); nil: he is not sick. */
    var sick: TrainingBreak? { Sick256.now(sickEntered, today: today) }

    /* The days after today up to the last sick day he has set: drawn as paused (Today's Tomorrow line, the week, Sessions). */
    var sickDaysAhead: Set<String> { Sick256.daysAhead(sickEntered, today: today) }

    /* Sick today or not, as the rule book reads it: while sick there is no card and no suggestion to train. */
    var ladder: RBLadderState {
        RuleBook.ladderStep(RuleBookInput(sessions: [], weeks: [], planStart: today, weekCaps: [:], today: today,
                                          health: Sick256.health(sickEntered, today: today), settings: keep.settings))
    }

    /* "Welcome back. Your plan goes on from today.": on the day he tapped I am back, or the day after his last sick day. */
    var welcomesBack: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_SICK"] == "back" { return true }
        #endif
        return readable && Sick256.welcomesBack(sickEntered, said: Set(keep.said.keys), today: today)
    }

    /*
     * The Not well page's Save: sick from `first` to `last` (nil: he does not know yet). `changing`: the
     * break the page was opened on (the card's Change days, or a row of the Breaks page) — it and every
     * sick break that shares a day with it are replaced. Kept beside his other breaks and shared with his
     * devices. An open card is put away. False: it could not be written — nothing changed, the page says so.
     */
    @discardableResult
    func saveSick(first: String, last: String?, changing: TrainingBreak? = nil) -> Bool {
        guard readable else { return false }
        let before = keep
        // His own tap is newer than any file still on its way: old taps are taken over right now.
        takeOverOldTaps()
        var replacing: [TrainingBreak] = []
        if let c = changing {
            let end = c.to ?? "9999-12-31"
            replacing = keep.breaks.filter { !$0.removed && $0.kind == .ill && Sick256.isSick($0) && $0.from <= end && ($0.to ?? "9999-12-31") >= c.from }
        }
        keep.breaks = Breaks253.join(keep.breaks, Sick256.saved(first: first, last: last, replacing: replacing, in: keep.breaks,
                                                               today: today, now: Date()))
        if sick != nil { keep.putAwayOpen(.paused, on: today) }
        guard save() else { keep = before; return false }
        sickChanged()
        return true
    }

    /*
     * "I am back": every sick break that covers today ends yesterday (one that began today is removed). The
     * plan goes on in full from today. False: it could not be written — he is still shown as sick, with a line.
     */
    @discardableResult
    func iAmBack() -> Bool {
        guard readable, sick != nil else { return false }
        let before = keep
        takeOverOldTaps()   // his own tap: old taps become the break right now, and are cleared
        let now = Date()
        keep.breaks = Breaks253.join(keep.breaks, Sick256.back(keep.breaks, today: today, now: now))
        // The mark carries a later moment than the breaks it ended: at a join it holds over what another
        // device still had open (Sick256.heldBack).
        keep.said[Sick256.backKey(today)] = now.addingTimeInterval(1)
        for e in keep.entries where e.record.answer == .paused && e.record.answeredOn == today { keep.unanswer(e.id) }
        guard save() else { keep = before; return false }
        sickChanged()
        return true
    }

    /* After a join: "I am back" holds over a sick break last changed before it. True when something was rewritten. */
    private func holdBack() -> Bool {
        guard readable else { return false }
        let held = Sick256.heldBack(keep.breaks, said: keep.said)
        if !held.isEmpty { keep.breaks = Breaks253.join(keep.breaks, held) }
        // An end a device on 2.55 made by itself on a sick break is undone (Sick256.unended).
        let open = Sick256.unended(keep.breaks)
        if !open.isEmpty { keep.breaks = Breaks253.join(keep.breaks, open) }
        return !held.isEmpty || !open.isEmpty
    }

    private func sickChanged() {
        shareNotes()
        lastCheck = nil
        check(.morning)
        refreshBack()
    }

    /*
     * Taps made before 2.56, or by a device still on an older version: read once iCloud has been met (the
     * callers see to that), turned into a break
     * (Sick256.takeOver), and cleared with the stamp that tells the other devices so. True when something
     * was taken over (the caller saves and shares).
     */
    @discardableResult
    private func takeOverOldTaps() -> Bool {
        guard readable, Sick256.hasOldTaps(keep.health) else { return false }
        let was = keep.pause
        let took = Sick256.takeOver(keep.health, stamp: keep.illStamp.at, settings: keep.settings, entered: keep.breaks, today: today)
        keep.breaks = Breaks253.join(keep.breaks, took.add)
        keep.health = took.health
        keep.stampPause(from: was)
        return true
    }

    // MARK: 2.53 — breaks, answers, and the lighter days the app makes itself

    /* Every break, oldest first: his sick days, the ones he entered (Ill, Travel, Other), and illnesses from before 2.56. */
    var breaks: [TrainingBreak] {
        guard readable else { return [] }
        return Breaks253.list(health: keep.health, past: keep.pastIllness, settings: keep.settings, entered: sickEntered, today: today)
    }

    /* A break he entered or changed; `old` is the one it replaces. Shared with his other devices. */
    func saveBreak(_ b: TrainingBreak, replacing old: TrainingBreak? = nil) {
        guard readable else { return }
        let saved = Breaks253.entered(b, replacing: old, today: today, now: Date())
        keep.breaks = Breaks253.join(keep.breaks, [saved])
        // Fix round 2: saved as "Still running" with a session after its first day. The sheet has just told him
        // why it ends (Breaks253.cannotRunWords), so Today does not say it a second time.
        if saved.to == nil, let first = firstSession(after: saved.from) {
            keep.said["breakend|\(saved.id)|\(first)"] = Date(timeIntervalSince1970: 1)
        }
        shareNotes()
        refreshBack()
    }

    /* His first counted session after `day`, as far as this device knows (the break's sheet says why "Still running" will not stay). */
    func firstSession(after day: String) -> String? {
        guard readable, let done = keep.health.done else { return nil }
        return Breaks253.firstSession(after: day, done: done.days, today: today)
    }

    /*
     * Fix round 2 (second reviewer, finding 4): a break ended by itself. ONE quiet line on Today, on the day
     * the app saw it and the day after (a device he opens only the next morning still says it), with
     * "Change" (the Breaks page). The moment is kept in the shared notes, so every device counts from the
     * same day and the line never comes back later.
     */
    var breakEndedNote: String? {
        #if DEBUG
        // AMSWS_BREAK_ENDED=1: the line with an invented day, for the picture.
        if ProcessInfo.processInfo.environment["AMSWS_BREAK_ENDED"] != nil {
            return Breaks253.endedWords(TrainingBreak(id: "sample", kind: .ill, from: PlanView.addDays(today, -4), to: PlanView.addDays(today, -1), endedBy: today))
        }
        #endif
        guard readable else { return nil }
        let t = today
        return keep.breaks.sorted { ($0.to ?? "", $0.id) > ($1.to ?? "", $1.id) }.lazy.compactMap { b -> String? in
            guard let key = Breaks253.endedKey(b), let at = self.keep.said[key] else { return nil }
            let told = PlanView.todayKey(at)
            guard told == t || PlanView.addDays(told, 1) == t else { return nil }
            return Breaks253.endedWords(b)
        }.first
    }

    /*
     * Fix round (finding 8): the breaks he entered himself, newest first — each as HE entered it. The list
     * above joins breaks that touch; a row to change or remove must show and save his own dates.
     */
    var enteredBreaks: [TrainingBreak] {
        #if DEBUG
        // AMSWS_BREAKS_PAGE: two invented breaks for the picture of the Breaks page.
        if ProcessInfo.processInfo.environment["AMSWS_BREAKS_PAGE"] != nil {
            return [TrainingBreak(id: "sample-1", kind: .travel, from: PlanView.addDays(today, -19), to: PlanView.addDays(today, -13)),
                    TrainingBreak(id: "sample-2", kind: .other, from: PlanView.addDays(today, -52), to: PlanView.addDays(today, -49))]
        }
        #endif
        guard readable else { return [] }
        return keep.breaks.filter { !$0.removed && Breaks253.isHisOwn($0) }.sorted { ($0.from, $0.id) > ($1.from, $1.id) }
    }

    /* The breaks that come from his Not well taps (never changed on the Breaks page), newest first. */
    var illnessBreaks: [TrainingBreak] {
        guard readable else { return [] }
        return Breaks253.list(health: keep.health, past: keep.pastIllness, settings: keep.settings,
                              entered: keep.breaks.filter { !Breaks253.isHisOwn($0) }, today: today).reversed()
    }

    /*
     * Fix round (finding 12): the list may not be whole yet — this device's notes cannot be read, or iCloud
     * is in use and has not been met since the app started (a break from another device is still on its
     * way). Pages that count with the breaks say so in one line (BreaksNow.pendingLine).
     */
    var breaksPending: Bool {
        guard readable else { return true }
        guard let cloud = store?.cloud else { return false }
        return cloud.planState != .off && cloud.lastMet == nil
    }

    /*
     * Fix round (finding 12): every illness that is over is kept as a break in the shared note (pause.json),
     * so a device that never held it as "past" lists it too. Only what the note does not hold yet is added.
     * True when something was added (the caller saves and shares).
     */
    @discardableResult
    private func keepOldIllnesses() -> Bool {
        let records = Breaks253.records(past: keep.pastIllness, health: keep.health, settings: keep.settings, at: Date())
        let fresh = Breaks253.missing(records, in: keep.breaks)
        guard !fresh.isEmpty else { return false }
        keep.breaks = Breaks253.join(keep.breaks, fresh)
        return true
    }

    func removeBreak(_ b: TrainingBreak) {
        guard readable else { return }
        // Fix round 2: stamped later than the version it replaces also with this clock behind, and marked as his own hand.
        keep.breaks = Breaks253.join(keep.breaks, [Breaks253.removed(b, now: Date())])
        shareNotes()
        refreshBack()
    }

    /* An answer every device must agree on: kept once, with its moment. */
    func say(_ key: String) {
        guard readable, keep.said[key] == nil else { return }
        keep.said[key] = Date()
        shareNotes()
    }

    /* 2.64: tried again while Today says it is not saved. */
    func saveAgain() { SaveTrouble264.shared.report("your breaks and answers", saved: save()) }

    func said(_ key: String) -> Bool { keep.said[key] != nil }

    private func shareNotes() {
        SaveTrouble264.shared.report("your breaks and answers", saved: save())
        store?.cloud.localChanged()
    }

    /* The plan here and in iCloud are the same (or iCloud is off): only then is the plan changed by the app itself. */
    private var cloudCaughtUp: Bool {
        guard let cloud = store?.cloud else { return false }
        switch cloud.status {
        case .same, .noted: return true
        // "Off" is also what the state reads before iCloud has been looked for: only a real "off" counts.
        case .off: return cloud.planState == .off
        default: return false
        }
    }

    /*
     * Looked at with every change of the plan, of his taps, and when iCloud has caught up:
     * is he back after days away, does a step wait, and is a set of lighter days due?
     * A due set is made here, by itself, once — on whichever device sees it first.
     */
    func refreshBack() {
        #if DEBUG
        if let sample = BackNow.sample(today: today) {
            if back != sample { back = sample }
            return
        }
        #endif
        guard readable, let store, let book = store.book, store.canChangePlan, var input = input(.morning) else {
            if back != BackNow() { back = BackNow() }
            return
        }
        let today = store.today
        // 2.56: taps of an older version are taken over before anything is counted — only once iCloud has
        // caught up (or is off for good), so a stale file here never makes him sick again.
        if cloudCaughtUp, takeOverOldTaps() { shareNotes(); input = self.input(.morning) ?? input }
        if holdBack() { shareNotes(); input = self.input(.morning) ?? input }
        // 2.56: lighter days the old way back made, or made after days that ended in sick days, do not stand
        // from today on: the plan's own minutes are put back (the same path as his own Undo). Only with
        // iCloud caught up, never a set he asked for himself.
        if cloudCaughtUp {
            let oldSets = Sick256.setsToTakeBack(standing: BackPlan253.standing(book, today: today), madeOn: BackPlan253.facts(book).madeOn,
                                                 asked: Set(keep.said.keys.filter { $0.hasPrefix("asked|") }),
                                                 sickDays: input.sickDays, today: today)
            if !oldSets.isEmpty, store.changeByTheApp({ book in BackPlan253.undo(oldSets, in: &book, from: today).undone > 0 }) {
                // 2.57 (his ask): no words about it on Today.
                return
            }
        }
        let done = RBDoneDays(days: BackPlan253.doneDays(input), asOf: today)
        if keep.health.done != done { keep.health.done = done }
        // Fix round 2 (5c): two devices each brought a rested session back before they met, and he said "not done"
        // on one of them. The join can leave it open; it is laid at rest again here, on whichever device sees it.
        let open = GarminMark.standingOpenAfterTakenBack(in: book).filter { !store.isWaiting($0) }
        if !open.isEmpty, store.changeByTheApp({ book in
            var changed = false
            for key in open where GarminMark.restAgain(key, in: &book) { changed = true }
            return changed
        }) { return }   // the plan changed: this is looked at again with it
        // A break entered as "Still running" ends the day before his first session after it began (fix round 1, finding 8).
        // Fix round 2: the end is the app's own and never stands over his hand; when that session is taken back the
        // break runs again (Breaks253.settled). Said once, on the day it ended (breakEndedNote).
        let ended = Breaks253.settled(keep.breaks, done: done.days, today: today, caughtUp: cloudCaughtUp)
        if !ended.isEmpty {
            keep.breaks = Breaks253.join(keep.breaks, ended)
            for b in ended { if let key = Breaks253.endedKey(b), keep.said[key] == nil { keep.said[key] = Date() } }
        }
        // Fix round (finding 12): illnesses that are over, kept before this version on this device only, go into the shared note.
        if keepOldIllnesses() || !ended.isEmpty { shareNotes() }
        var now = BackNow()
        let r = BackPlan253.returned(input)
        now.returned = r
        now.passed = r.map { BackPlan253.passed($0, input).count } ?? 0
        let seen = Set(keep.said.keys)
        var plan = book
        // Fix round (14b): the look at Garmin ended without an answer. The lighter days are then not made by
        // themselves (what he trained while away may still be unmarked); the card says so, with his own button.
        // Fix round 2: only while a Garmin key is saved here, and only until a look is answered (silentForBack).
        let garminSilent = GarminStrengthTick.settledForBack && GarminStrengthTick.silentForBack
        if keep.isOn, let set = BackPlan253.due(input, facts: BackPlan253.facts(book), seen: seen) {
            if set.moves.isEmpty {
                // Nothing to change: remembered, so the same days are not looked at again tomorrow.
                // Fix round 4 (finding 3): not while he is still away — an empty look on a day he opened the
                // app would otherwise leave the day he really trains again with nothing.
                if set.kind != .away || r?.firstBack != nil { say(set.key) }
            } else if set.offered {
                // Fix round 2 (finding 6): he took the lighter days of this very return back. Never by itself again;
                // the card offers "Make the days lighter now".
                now.due = set
                now.offered = true
            } else if !cloudCaughtUp || !GarminStrengthTick.settledForBack || garminSilent {
                // Also waits for the watch: what he trained while away is marked first (GarminStrengthTick.settledForBack).
                now.due = set
                now.waiting = true
                now.garminSilent = garminSilent
                // Asked again (once a minute at most), so the wait ends by itself when Garmin answers.
                if !GarminStrengthTick.settledForBack || garminSilent { GarminStrengthTick.kick(store) }
            } else if make(set, input: input), let after = store.book {
                plan = after
                input = self.input(.morning) ?? input
            } else {
                now.due = set
                now.note = "The lighter days could not be written into your plan. Nothing changed."
            }
        }
        now.rows = BackPlan253.rows(plan, from: today)
        now.standing = BackPlan253.standing(plan, today: today)
        now.kept = now.standing.reduce(0) { sum, set in
            sum + (keep.said.keys.first { $0.hasPrefix("kept") && $0.hasSuffix("|" + set) }
                .flatMap { Int($0.dropFirst(4).prefix { $0.isNumber }) } ?? 0)
        }
        if keep.isOn { now.tests = BackPlan253.testsAgain(input, book: plan, seen: seen) }
        if r != nil {
            let sunday = BackPlan253.sunday(of: today)
            let open = input.sessions.filter { $0.day >= today && $0.day <= sunday && $0.counts && $0.status == .open }
            now.weekSessions = open.count
            now.weekSeconds = Double(open.reduce(0) { $0 + $1.plannedMin }) * 60
        }
        // The question "What was it?" also waits for the watch: the days may turn out trained.
        if let r, !said("gapask|" + r.gapFrom), GarminStrengthTick.settledForBack {
            let named = Breaks253.breakDays(breaks, today: today)
            if !named.contains(r.gapFrom) || !named.contains(r.gapTo) { now.gapFrom = r.gapFrom; now.gapTo = r.gapTo }
        }
        if back != now { back = now }
    }

    /* The set written into the plan (one save), then told to every device. */
    private func make(_ set: BackSet253, input: RuleBookInput) -> Bool {
        guard let store else { return false }
        let ok = store.changeByTheApp { book in try !BackPlan253.apply(set, input: input, to: &book).isEmpty }
        guard ok else { return false }
        keep.said[set.key] = Date()
        if !set.kept.isEmpty { keep.said["kept\(set.kept.count)|" + set.key] = Date() }
        shareNotes()
        return true
    }

    /* ONE Undo: every lighter day still ahead goes back. */
    func undoBack() {
        guard readable, let store, !back.standing.isEmpty else { return }
        let sets = back.standing
        var result = (undone: 0, kept: 0)
        _ = store.changeByTheApp { book in
            // Fix round (10a): only the days from today on; a day that has passed stays as he lived it.
            result = BackPlan253.undo(sets, in: &book, from: store.today)
            return result.undone > 0
        }
        backNotice = result.undone + result.kept > 0 ? BackPlan253.undoLine(undone: result.undone, kept: result.kept)
            : "Nothing could be taken back. Your plan is unchanged."
        refreshBack()
    }

    /* His own tap on "Make the days lighter now": the set that waits (for iCloud, or after his Undo) is made. */
    func lightenNow() {
        guard readable, let set = back.due, let input = input(.morning) else { return }
        // His own ask: such a set is never taken back by the app (Sick256.setsToTakeBack).
        keep.said[Sick256.askedKey(set.key)] = Date()
        backNotice = make(set, input: input) ? nil : "The lighter days could not be written into your plan. Nothing changed."
        refreshBack()
    }

    /* "Your tests were dropped by the break. Do them in the week of …?" */
    func answerTests(_ yes: Bool) {
        guard readable, let offer = back.tests, let store else { return }
        if yes, !store.changeByTheApp({ book in try !BackPlan253.putTestsBack(offer, in: &book).isEmpty }) {
            backNotice = "The tests could not be put back. Your plan is unchanged."
            return
        }
        say(offer.key)
        refreshBack()
    }

    /* He was asked what the days away were and said "Not now". */
    func skipGapQuestion() {
        guard let from = back.gapFrom else { return }
        say("gapask|" + from)
        refreshBack()
    }

    func clearBackNotice() { backNotice = nil }

    // MARK: the same pause on all his devices (pause.json in iCloud, PlanCloud)

    /* A tap here: stamped, kept, and sent to his other devices at once (when iCloud is on). */
    private func tapsChanged(from was: PauseShare) {
        keep.stampPause(from: was)
        save()
        store?.cloud.localChanged()
    }

    /* The taps as they go to iCloud; nil while the notes cannot be read (then nothing is read or written). */
    var sharedPause: PauseShare? { readable ? keep.pause : nil }

    /*
     * The taps joined with his other devices' (PauseShare.join). Joined once more with
     * the taps as they are now, so a tap made while iCloud was being read is never lost.
     * A pause or an illness that arrives puts away the open card. Returns what is kept.
     */
    @discardableResult
    func pauseFromICloud(_ joined: PauseShare) -> PauseShare? {
        guard readable else { return nil }
        let was = keep.pause
        let now = PauseShare.join(was, joined)
        guard now != was else { return was }
        let quietBefore = quiet
        keep.takePause(now)
        keep.health.done = was.health.done
        // 2.56: an illness tapped on a device still on an older version becomes a break here; a way back never returns.
        var tookOver = takeOverOldTaps()
        // "I am back" on another device holds over a break this one still had open.
        if holdBack() { tookOver = true }
        if !quietBefore && quiet { keep.putAwayOpen(.paused, on: today) }
        // Fix round (finding 12): an illness that is over is kept as a break in the shared note, and written back with it.
        var kept = now
        if keepOldIllnesses() { kept.breaks = keep.breaks }
        // What goes back to iCloud: the cleared taps with their stamp, and the break they became.
        if tookOver { kept = keep.pause }
        // Held here even if the file cannot be written just now: a pause from another device is never dropped.
        save()
        lastCheck = nil
        DispatchQueue.main.async { [weak self] in self?.refreshBack() }
        return kept
    }

    // MARK: Ache or pain (2.84: the note does what the "Something hurts?" panel did)

    /*
     * He saved, changed or removed the ache or pain of a session. It marks only for a session of today or yesterday, and
     * only while the switch in Suggestions is on; calf, Achilles and knee may bring a card and the question next morning.
     * A mark is taken back at any time.
     */
    func ache(_ now: NiggleNote?, on w: Workout) {
        let marks = planReady && keep.settings.somethingHurtsTap && w.discipline.id != "rest"
            && w.dayKey <= today && w.dayKey >= PlanView.addDays(today, -1)
        guard readable, keep.ache(now?.place, session: w.key, on: today, marks: marks) else { return }
        save()
        if marks, let now, SuggestionKeep.markingPlaces.contains(now.place.lowercased()) { check(.afterSession) }
    }

    // MARK: 2.49 "Is your … still sore?" — the two mornings after a "Something hurts" tap

    /* The question on Today, or his answer's lines for the rest of the day. Not while paused or resting after an illness. */
    var hurtFollowUp: HurtFollowUp.Now? {
        #if DEBUG
        // AMSWS_HURT_FOLLOW=ask|yes|twice|no: the question or one of its replies, with an invented knee.
        if let flag = ProcessInfo.processInfo.environment["AMSWS_HURT_FOLLOW"] {
            let y = PlanView.addDays(today, -1), b = PlanView.addDays(today, -2)
            switch flag {
            case "yes": return HurtFollowUp.now(taps: [y], places: [y: "knee"], answers: [today: true], today: today)
            case "twice": return HurtFollowUp.now(taps: [b], places: [b: "knee"], answers: [y: true, today: true], today: today)
            case "no": return HurtFollowUp.now(taps: [y], places: [y: "knee"], answers: [today: false], today: today)
            default: return .ask(place: "knee")
            }
        }
        #endif
        guard planReady, !quiet else { return nil }
        return keep.hurtFollowUp(on: today)
    }

    /* Yes or No. Two Yes in a row let the rule book offer its card (the calm rules still hold). */
    func stillSore(_ yes: Bool) {
        guard readable, keep.answerStillSore(yes, on: today) else { return }
        save()
        if yes { check(.morning) }
    }

    // MARK: the grey line for his own changes

    /* His own move of a session to another day: one calm statement, or nil. The week board may call this too. */
    func note(forMoving key: String, to day: String) -> String? {
        guard planReady, let input = input(.afterSession) else { return nil }
        return SuggestionApply.note(moving: key, to: day, input: input)
    }

    /* His own change on the Change page (key nil: a new session). */
    func note(forChanging key: String?, to draft: SessionDraft) -> String? {
        guard planReady, let input = input(.afterSession) else { return nil }
        return SuggestionApply.note(changing: key, to: draft, input: input)
    }

    // MARK: Settings

    func set(on: Bool, settings: RuleBookSettings) {
        guard readable else { return }
        keep.on = on
        keep.settings = settings
        save()
    }

    /*
     * "Start the notes afresh", after he said yes: the unreadable notes are
     * put aside (never deleted) and new ones begun. The plan is not touched.
     */
    func startAfresh() {
        let stamp = Int(Date().timeIntervalSince1970)
        let fm = FileManager.default
        for (url, damaged) in [(fileURL, !readable), (capsURL, capsUnreadable)] where damaged && fm.fileExists(atPath: url.path) {
            let aside = url.deletingPathExtension().appendingPathExtension("unreadable-\(stamp).json")
            try? fm.moveItem(at: url, to: aside)
        }
        if !readable { keep = SuggestionKeep() }
        readable = true
        capsUnreadable = false
        caps = nil; capsFor = nil; cached = nil; lastCheck = nil
        save()
    }

    // MARK: pictures (DEBUG)

    #if DEBUG
    var debugMode: String? { ProcessInfo.processInfo.environment["AMSWS_SUGGEST"] }
    var debugShowsOthers: Bool { debugMode == "other" }
    private var debugSeeded = false

    /*
     * AMSWS_SUGGEST=card|other|changed: a card on Today, made by the real
     * engine from an invented situation (two poor mornings on the plan as it
     * is); a fixed sample when the engine stays silent.
     */
    private func debugSeed() {
        guard !debugSeeded, let mode = debugMode, let store, store.book != nil else { return }
        debugSeeded = true
        keep.entries.removeAll { $0.record.day == today }
        var entry: SuggestionEntry?
        if var input = input(.morning) {
            input.feel.set(.tired, on: PlanView.addDays(today, -1))
            input.feel.set(.bad, on: today)
            input.log = []
            if let s = RuleBook.suggest(input) { entry = SuggestionEntry(s, input: input) }
        }
        // AMSWS_SUGGEST=jump: the 2.49 week-jump card, invented.
        if mode == "jump" {
            let v = WeekJump.Verdict(planned: 390, mean: 250, weeks: 3)
            entry = SuggestionEntry(record: SuggestionRecord(day: today, trigger: .weekJump, step: 0, key: "sample",
                headline: "Long sessions at 80 %: Sat run 100 \u{2192} 80 min, Sun bike 150 \u{2192} 120 min", why: WeekJump.why(v),
                choices: [[], [], []], tried: [], sessions: [], closesOn: today),
                otherHeadlines: ["Sat run: 100 \u{2192} 80 min", "Sun bike: 150 \u{2192} 120 min"])
        }
        // AMSWS_SUGGEST=real: a card that really changes a session, today's run 10 minutes shorter (2.60: its Undo is on that page).
        if mode == "real", let input = input(.morning), let run = input.sessions.first(where: { $0.day == today && $0.sport == .run }) {
            let moves: [Move] = [.shorten(session: run.id, minutes: run.plannedMin - 10)]
            entry = SuggestionEntry(record: SuggestionRecord(day: today, trigger: .t1, step: 1, key: "sample-real",
                headline: "Wed run: \(run.plannedMin) \u{2192} \(run.plannedMin - 10) min", why: RuleBookWords.whyPoorMornings,
                choices: [moves], tried: [], sessions: [run.id], closesOn: today),
                before: [SuggestionApply.touched(moves, input: input)?.map(RBBefore.init) ?? []])
        }
        let card = entry ?? Self.sample(today)
        keep.add(card, today: today)
        save()
        if mode == "changed" { take(0) }
    }

    static func sample(_ day: String) -> SuggestionEntry {
        let record = SuggestionRecord(day: day, trigger: .t1, step: 1, key: "sample", headline: "Thu run: 40 → 30 min, easy",
                                      why: RuleBookWords.whyPoorMornings, choices: [[], [], []], tried: [], sessions: [],
                                      closesOn: day)
        return SuggestionEntry(record: record, otherHeadlines: ["Thu run → easy", "Thu run: 40 min → rest"])
    }

    /* AMSWS_SUGGEST_LOG=1: three invented rows for the Settings page. */
    func debugSeedLog() {
        guard !keep.entries.contains(where: { $0.record.key.hasPrefix("sample-log") }) else { return }
        func row(_ back: Int, _ headline: String, _ why: String, _ others: [String], _ answer: RBAnswer?) -> SuggestionEntry {
            let day = PlanView.addDays(today, -back)
            let record = SuggestionRecord(day: day, trigger: .t1, step: 1, key: "sample-log-\(back)", headline: headline, why: why,
                                          choices: Array(repeating: [], count: others.count + 1), tried: [], sessions: [],
                                          closesOn: day, answer: answer, answeredOn: answer == nil ? nil : day)
            return SuggestionEntry(record: record, otherHeadlines: others)
        }
        keep.entries.insert(contentsOf: [
            row(12, "Mon swim: 45 → 30 min, easy", RuleBookWords.whyBigWeek(ratio: 1.5), [], .keptPlan),
            row(8, "Wed run: 55 min → rest", RuleBookWords.whyPoorMornings, ["Wed run: 55 → 40 min, easy"], .took(1)),
            row(3, "Thu run → row, same minutes, easy", RuleBookWords.whyHurts, [], .took(0))
        ], at: 0)
    }
    #endif
}
