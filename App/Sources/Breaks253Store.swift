import SwiftUI
import WorkoutCore

/*
 * 2.53 (A1) — his breaks, the same on every device.
 *
 * `BreaksNow` is the one door other parts of the app read: the list, the days
 * a break covers (Progress leaves them out of its counts), and the label of a
 * day ("Ill · 2–23 Dec"). The list is kept by the SuggestionKeeper beside the
 * illness taps and travels in the same small iCloud note (pause.json).
 */
@MainActor
enum BreaksNow {
    /* Every break, oldest first: illnesses from his taps and the breaks he entered. */
    static var list: [TrainingBreak] { SuggestionKeeper.shared.breaks }

    /* Every day inside a break. */
    static var days: Set<String> { Breaks253.breakDays(list, today: SuggestionKeeper.shared.today) }

    /*
     * Fix round (finding 12): the list may not be whole yet (SuggestionKeeper.breaksPending). A page that
     * counts with the breaks shows `pendingLine` as one quiet line while it is not nil.
     */
    static var pending: Bool { SuggestionKeeper.shared.breaksPending }
    static let pendingWords = "Breaks from your other devices may still be on their way. These figures can change."
    static let unreadableWords = "The app\u{2019}s notes cannot be read here, so breaks are not counted on this page."
    static var pendingLine: String? {
        guard pending else { return nil }
        return SuggestionKeeper.shared.readable ? pendingWords : unreadableWords
    }

    /* "Ill · 2–23 Dec" for a day inside a break; nil otherwise. */
    static func label(on day: String) -> String? {
        let today = SuggestionKeeper.shared.today
        return Breaks253.breakOn(day, in: list, today: today)?.label(today: today)
    }
}

/* What Today shows about coming back, a waiting step and the lighter days (SuggestionKeeper.refreshBack). */
struct BackNow: Equatable {
    /* Back after four days or more with nothing recorded; nil otherwise. */
    var returned: Return253?
    /* The plan's sessions that passed in those days. */
    var passed = 0
    /* A set that is due but not made: iCloud has not caught up (`waiting`), or he took the lighter days back (`stopped`). */
    var due: BackSet253?
    var waiting = false
    /* Fix round (14b): it waits because the look at Garmin ended without an answer. */
    var garminSilent = false
    var stopped = false
    /* Fix round 2: he took the lighter days of this return back; the set is only offered ("Make the days lighter now"). */
    var offered = false
    /* The before → after lines of the lighter days still ahead, and the sets they belong to. */
    var rows: [BackRow253] = []
    var standing: [String] = []
    /* Sessions he changed himself that the lighter days left alone. */
    var kept = 0
    /* A step of the way back that waits for his first session on it. */
    var waitingStep: RBLadderState?
    var tests: TestsAgain253?
    /* The week line counts from today: open sessions to Sunday, and their planned time. Nil: the usual line. */
    var weekSessions: Int?
    var weekSeconds: Double = 0
    /* The days away nobody has named yet: he is asked what they were. */
    var gapFrom: String?
    var gapTo: String?
    var note: String?

    var lighter: Bool { rows.contains { !$0.undone } }

    #if DEBUG
    /*
     * Pictures and screen tests, every value invented:
     *   AMSWS_BACK=welcome  the Welcome back card with the question and the quiet line
     *   AMSWS_BACK=done     "Day 1 done. First session in 8 days."
     *   AMSWS_BACK=waiting  the lighter days wait for iCloud
     *   AMSWS_BACK=tests    "Your tests were dropped by the break."
     *   AMSWS_BACK=step     a step of the way back waits ("Move on")
     */
    static func sample(today: String) -> BackNow? {
        guard let mode = ProcessInfo.processInfo.environment["AMSWS_BACK"] else { return nil }
        var now = BackNow()
        let last = PlanView.addDays(today, -8)
        now.returned = Return253(lastBefore: last, firstBack: mode == "done" ? today : nil, gapDays: 7, gapTo: PlanView.addDays(today, -1))
        now.passed = 14
        now.weekSessions = 6
        now.weekSeconds = 14_580
        func row(_ n: Int, _ title: String, _ before: String, _ after: String) -> BackRow253 {
            BackRow253(id: "sample\(n)", set: "away|" + last, day: PlanView.addDays(today, n), title: title, before: before, after: after, undone: false)
        }
        now.rows = [row(0, "Steady run", "50 min", "25 min, easy"), row(0, "Strength A", "35 min", "rest"),
                    row(1, "Trainer tempo blocks", "60 min", "rest"), row(2, "Drill swim", "45 min", "25 min, easy"),
                    row(4, "Long run", "70 min", "rest"), row(5, "Long ride", "110 min", "85 min, easy")]
        now.standing = ["away|" + last]
        now.kept = 1
        switch mode {
        case "welcome": now.gapFrom = PlanView.addDays(last, 1); now.gapTo = PlanView.addDays(today, -1)
        case "waiting":
            now.rows = []; now.standing = []; now.kept = 0; now.waiting = true
            now.due = BackSet253(kind: .away, key: "away|" + last, moves: [], title: "Lighter days after 7 days away", why: "", from: today,
                                 to: PlanView.addDays(today, 6), kept: [])
        case "tests":
            now.returned = nil; now.weekSessions = nil; now.rows = []; now.standing = []; now.kept = 0; now.passed = 0
            let monday = PlanView.addDays(BackPlan253.sunday(of: today), 1)
            now.tests = TestsAgain253(key: "testsagain|sample", monday: monday, places: [
                .init(test: "a", title: "TEST — threshold run", instead: "b", insteadTitle: "Run with short Z3 reps", day: PlanView.addDays(monday, 2)),
                .init(test: "c", title: "TEST — swim time trial", instead: "d", insteadTitle: "Drill swim", day: monday)])
        case "step":
            now.returned = nil; now.passed = 0
            now.waitingStep = RBLadderState(step: .week1, from: PlanView.addDays(today, -9), to: PlanView.addDays(today, 6))
        default: break
        }
        return now
    }
    #endif
}

/*
 * "You did not train from 2 to 23 Dec. What was it?" — one break, entered or changed:
 * its kind (picked), its first and last day (picked), Cancel and Save.
 */
struct BreakEntrySheet253: View {
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @Environment(\.dismiss) private var dismiss
    /* The break being changed; nil: a new one. */
    var old: TrainingBreak?
    @State var kind: BreakKind
    @State var from: Date
    @State var to: Date
    @State var running: Bool

    init(old: TrainingBreak? = nil, kind: BreakKind = .ill, from: String, to: String?) {
        self.old = old
        _kind = State(initialValue: old?.kind ?? kind)
        _from = State(initialValue: parseDayKey(old?.from ?? from) ?? Date())
        _to = State(initialValue: parseDayKey(old?.to ?? to ?? from) ?? Date())
        _running = State(initialValue: (old?.to ?? to) == nil)
    }

    private var todayDate: Date { parseDayKey(keeper.today) ?? Date() }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("What was it?", selection: $kind) {
                        ForEach(BreakKind.allCases, id: \.self) { Text($0.word).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("break-kind")
                } header: {
                    if let f = dayKey(from) {
                        Text(Breaks253.question(from: f, to: running ? keeper.today : (dayKey(to) ?? f)))
                            .textCase(nil).font(.subheadline).foregroundStyle(Theme.text)
                            .accessibilityIdentifier("break-question")
                    }
                }
                Section {
                    DatePicker("From", selection: $from, in: ...todayDate, displayedComponents: .date)
                        .accessibilityIdentifier("break-from")
                    Toggle("Still running", isOn: $running).tint(Theme.today)
                        .accessibilityIdentifier("break-running")
                    // Fix round 2: "Still running" with a session after the first day cannot stay. The sheet says why,
                    // before he saves — never a silent change afterwards.
                    if running, let f = dayKey(from), let session = keeper.firstSession(after: f) {
                        Text(Breaks253.cannotRunWords(session: session))
                            .font(.footnote).foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("break-running-ends")
                    }
                    if !running {
                        DatePicker("To", selection: $to, in: from...todayDate, displayedComponents: .date)
                            .accessibilityIdentifier("break-to")
                    }
                } footer: {
                    Text("The days of a break are named, not counted. Nothing in them is owed.")
                }
                if let old, !old.id.hasPrefix("ill|") {
                    Section {
                        Button("Remove this break") { keeper.removeBreak(old); dismiss() }
                            .foregroundStyle(Theme.danger)
                            .accessibilityIdentifier("break-remove")
                    }
                }
            }
            .environment(\.timeZone, TimeZone(identifier: "UTC") ?? .current)
            .navigationTitle(old == nil ? "A break" : "Change the break")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("break-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.fontWeight(.semibold)
                        .disabled(!keeper.notesReadable)
                        .accessibilityIdentifier("break-save")
                }
            }
        }
        .onChange(of: from) { _, new in if to < new { to = new } }
        .accessibilityIdentifier("break-entry")
    }

    private func save() {
        guard let f = dayKey(from) else { return }
        let last = running ? nil : max(f, dayKey(to) ?? f)
        keeper.saveBreak(TrainingBreak(id: old?.id ?? UUID().uuidString, kind: kind, from: f, to: last, at: Date(), removed: false), replacing: old)
        dismiss()
    }
}
