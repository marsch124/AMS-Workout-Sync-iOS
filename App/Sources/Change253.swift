import SwiftUI
import WorkoutCore

/*
 * 2.53 lane "find" (his pick, 24 Dec 2026: "One Change button"). ONE place to change a session
 * that is today or later: Move · Swap · Shorten · Rest day — the same sheet on the iPhone and the
 * Mac, opened by a button named "Change" on the session's page, on its card in the Sessions list,
 * on its row in the Week and on its card on the wide week board.
 *
 * Nothing new underneath: Move and Swap are the store's own move and swap (with their "· Undo"
 * line on Today and on the session's page), Shorten and Rest day are ordinary changes to the plan
 * (each with its Undo, also under Settings › Changes to the plan).
 *
 * The rule who may be changed is ONE Core function (SessionRules253.canChange): today or later,
 * not done, not missed, not a rest day. A missed session is gone: this sheet never opens for one,
 * the day wheel starts today, and the swap list holds sessions of today and later only.
 */
enum ChangeKind253: String, CaseIterable, Identifiable {
    case move, swap, shorten, rest
    var id: String { rawValue }
    var word: String {
        switch self {
        case .move: return "Move"
        case .swap: return "Swap"
        case .shorten: return "Shorten"
        case .rest: return "Rest day"
        }
    }
}

extension Store {
    /* "Change" is offered for this session (the one rule), and this device can change anything at all. */
    func offersChange(_ w: Workout) -> Bool { canLog && w.canChange(today: today) }
}

/*
 * The door between a page and its Change sheet. The sheet hangs on the PAGE, once: a row that moves to another
 * day or becomes a rest day takes its button with it, and a sheet on that button would close before he had
 * read the result or could press Undo. The page also knows from here that its Key is open.
 */
@MainActor
final class PageDoor253: ObservableObject {
    @Published var asked: Workout?
    @Published var keyOpen = false
    /* Neither the Change sheet nor the Key is open. */
    var isQuiet: Bool { asked == nil && !keyOpen }
}

private struct PageDoorKey253: EnvironmentKey { static let defaultValue: PageDoor253? = nil }

extension EnvironmentValues {
    /* The nearest page's door. */
    var pageDoor253: PageDoor253? {
        get { self[PageDoorKey253.self] }
        set { self[PageDoorKey253.self] = newValue }
    }
}

private struct ChangeSheetOn253: ViewModifier {
    @EnvironmentObject var store: Store
    @ObservedObject var door: PageDoor253
    func body(content: Content) -> some View {
        content
            .environment(\.pageDoor253, door)
            .sheet(item: $door.asked) { w in ChangeSheet253(workout: w).environmentObject(store) }
    }
}

/* The same for a page that need not look at the door itself. */
private struct ChangeSheetHere253: ViewModifier {
    @StateObject private var door = PageDoor253()
    func body(content: Content) -> some View { content.changeSheet253(door) }
}

extension View {
    func changeSheet253(_ door: PageDoor253) -> some View { modifier(ChangeSheetOn253(door: door)) }
    func changeSheetHere253() -> some View { modifier(ChangeSheetHere253()) }
}

/* The button, in the look its place asks for; always the word "Change". */
struct ChangeButton253: View {
    enum Style {
        /* A small blue bordered button: on a card in the Sessions list and on a row of the Week. */
        case pill
        /* An equal half of a button row: on the session's page, beside More. */
        case half
        /* The plain blue word: under a card on the wide week board, like its "+ Add". */
        case word
    }

    @EnvironmentObject var store: Store
    let workout: Workout
    var style: Style = .pill
    /* Every page with this button carries .changeSheet253 or .changeSheetHere253. */
    @Environment(\.pageDoor253) private var door
    private func open() { door?.asked = workout }

    var body: some View {
        if store.offersChange(workout) {
            Group {
                switch style {
                case .pill:
                    Button("Change") { open() }
                        .font(.footnote.weight(.semibold))
                        .buttonStyle(.bordered).controlSize(.small).tint(Theme.plan)
                case .half:
                    Button { open() } label: {
                        Text("Change").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 30)
                    }
                    .buttonStyle(.bordered).tint(Theme.plan)
                case .word:
                    Button("Change") { open() }
                        .font(.caption.weight(.semibold)).foregroundStyle(Theme.plan)
                        .buttonStyle(.plain)
                        .padding(.vertical, 2).padding(.horizontal, 4)
                        .contentShape(Rectangle())
                }
            }
            .accessibilityIdentifier("change-open-\(workout.dayKey)-\(workout.discipline.id)")
        }
    }
}

struct ChangeSheet253: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let workout: Workout
    var start: ChangeKind253 = .move

    @State private var kind: ChangeKind253 = .move
    @State private var day: Date
    @State private var swapWith: String?
    @State private var shorterTo: Int?
    @State private var outcome: Outcome?
    @State private var ownNote: String?
    /* What is still missing, said under the main button after a press that came too early. */
    @State private var missingHint: String?
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @ObservedObject private var log = TodayActionLog.shared

    /* What was just done, and how it is taken back. */
    struct Outcome {
        let words: String
        /* A change to the plan (Shorten, Rest day): its id. Nil for a move or a swap (the action log undoes those). */
        var changeID: String? = nil
    }

    init(workout: Workout, start: ChangeKind253 = .move) {
        self.workout = workout
        self.start = start
        _kind = State(initialValue: start)
        _day = State(initialValue: parseDayKey(workout.dayKey) ?? Date())
    }

    private var today: String { store.today }
    private var tomorrow: String { PlanView.addDays(today, 1) }
    private var chosenKey: String { dayKey(day) ?? workout.dayKey }
    private var firstDay: Date { parseDayKey(today) ?? Date() }
    private var kinds: [ChangeKind253] { store.canChangePlan ? ChangeKind253.allCases : [.move, .swap] }
    private var candidates: [(workout: Workout, gap: Int)] { Sync.swapCandidates(for: workout, in: store.displayed, today: today) }
    private var plannedMinutes: Int {
        guard let mapping = store.mapping, let s = Plan.plannedSeconds(workout, mapping) else { return 0 }
        return Int((s / 60).rounded())
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let mapping = store.mapping {
                        SessionCard(workout: store.workout(workout.key) ?? workout, mapping: mapping, showDay: true)
                    }
                    if let outcome {
                        result(outcome)
                    } else if !workout.canChange(today: today) {
                        // Opened for a session that can no longer be changed (the day turned while the sheet was open).
                        Text(SessionRules253.whyNot(day: workout.dayKey, today: today, logged: workout.logged, missed: workout.missed,
                                                    isRest: workout.discipline.id == "rest") ?? "")
                            .font(.subheadline).foregroundStyle(Theme.secondary)
                            .accessibilityIdentifier("change-not-possible")
                    } else {
                        picker
                        switch kind {
                        case .move: movePanel
                        case .swap: swapPanel
                        case .shorten: shortenPanel
                        case .rest: restPanel
                        }
                    }
                }
                .padding(16)
                .readableWidth(560)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Change")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if outcome == nil {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                            .accessibilityIdentifier("change-cancel")
                    }
                } else {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
                            .accessibilityIdentifier("change-done")
                    }
                }
            }
        }
        .tint(Theme.plan)
        .accessibilityIdentifier("change-sheet")
    }

    // MARK: the four choices, side by side, equally wide

    private var picker: some View {
        HStack(spacing: 6) {
            ForEach(kinds) { k in
                let on = k == kind
                Button { kind = k } label: {
                    Text(k.word).font(.subheadline.weight(.semibold))
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .foregroundStyle(on ? Color.white : Theme.plan)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(on ? Theme.plan : Theme.plan.opacity(0.12)))
                        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("change-pick-" + k.rawValue)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("change-picker")
    }

    /*
     * The main button is full colour and can always be pressed, never grey. Pressed before it can act
     * (`missing` says what is not chosen yet) it changes nothing and says that under itself.
     */
    private func mainButton(_ words: String, id: String, missing: String? = nil, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                if let missing { missingHint = missing } else { missingHint = nil; action() }
            } label: {
                Text(words).font(.headline).frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent).tint(Theme.plan)
            .accessibilityIdentifier(id)
            // Only under the button he pressed: the words are this choice's own (another choice has other words).
            if let hint = missingHint, hint == missing {
                Text(hint).font(.footnote.weight(.semibold)).foregroundStyle(Theme.plan)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("change-missing")
            }
        }
    }

    private func line(_ words: String) -> some View {
        Text(words).font(.footnote).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Move

    private var movePanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Text("New day").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                // From today on: a session never lands on a day that has passed.
                DatePicker("New day", selection: $day, in: firstDay..., displayedComponents: .date)
                    .labelsHidden()
                    .environment(\.timeZone, TimeZone(identifier: "UTC") ?? .current)
                    .accessibilityIdentifier("change-move-day")
                Spacer(minLength: 0)
                if tomorrow != workout.dayKey {
                    Button("Tomorrow") { apply(move: tomorrow) }
                        .font(.footnote.weight(.semibold))
                        .buttonStyle(.bordered).controlSize(.small).tint(Theme.plan)
                        .accessibilityIdentifier("move-tomorrow")
                }
            }
            line(chosenKey == workout.dayKey ? "Pick another day first. Only the day changes; the session stays as it is."
                                             : "Only the day changes; the session stays as it is.")
                .task(id: chosenKey) {
                    ownNote = nil
                    try? await Task.sleep(nanoseconds: 300_000_000)
                    guard !Task.isCancelled, chosenKey != workout.dayKey else { return }
                    ownNote = keeper.note(forMoving: workout.key, to: chosenKey)
                }
            // His own move against the rule book: one grey line, never a block.
            OwnEditNote(text: chosenKey == workout.dayKey ? nil : ownNote)
            mainButton(chosenKey == workout.dayKey ? "Move the session" : "Move to " + Dates.short(chosenKey), id: "change-move-go",
                       missing: chosenKey == workout.dayKey ? "Pick another day first."
                              : !SessionRules253.canLand(on: chosenKey, today: today) ? "That day has passed. Pick today or a later day." : nil) {
                apply(move: chosenKey)
            }
        }
    }

    private func apply(move to: String) {
        guard to != workout.dayKey, SessionRules253.canLand(on: to, today: today), store.offersChange(workout) else { return }
        store.move(workout, to: to)
        outcome = Outcome(words: "Moved to \(Dates.long(to)).")
    }

    // MARK: Swap

    private var swapPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            if candidates.isEmpty {
                line("No other session of today or later is near enough to swap with.")
                    .accessibilityIdentifier("change-swap-none")
            } else {
                line("The two sessions change days. Only sessions of today and later are offered.")
                ForEach(candidates, id: \.workout.key) { c in
                    let on = swapWith == c.workout.key
                    Button { swapWith = c.workout.key } label: {
                        HStack(spacing: 12) {
                            SportBadge(discipline: c.workout.discipline, size: 36)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(c.workout.title.bikeWords).font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Theme.text).lineLimit(2).multilineTextAlignment(.leading)
                                Text(Dates.short(c.workout.dayKey) + " \u{00B7} " + gapText(c.gap))
                                    .font(.footnote).foregroundStyle(Theme.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Theme.plan, lineWidth: on ? 2 : 0))
                        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityIdentifier("change-swap-\(c.workout.dayKey)-\(c.workout.discipline.id)")
                }
                mainButton("Swap these two", id: "change-swap-go", missing: swapWith == nil ? HereWords253.here("Tap the session to swap with first.") : nil) {
                    guard let key = swapWith, let other = store.workout(key), store.offersChange(workout), other.canChange(today: today) else { return }
                    store.swap(workout, other)
                    outcome = Outcome(words: "Swapped: \(workout.discipline.label) is on \(Dates.short(other.dayKey)), \(other.discipline.label) on \(Dates.short(workout.dayKey)).")
                }
            }
        }
    }

    private func gapText(_ gap: Int) -> String {
        if gap == 0 { return "same day" }
        return "in \(gap) day\(gap == 1 ? "" : "s")"
    }

    // MARK: Shorten

    private var shortenPanel: some View {
        let choices = Shorten253.choices(planned: plannedMinutes)
        return VStack(alignment: .leading, spacing: 12) {
            if choices.isEmpty {
                line(plannedMinutes > 0 ? "At \(formatDuration(Double(plannedMinutes) * 60)) this session is as short as it gets."
                                        : "This session has no planned length to shorten.")
                    .accessibilityIdentifier("change-shorten-none")
            } else {
                line("Planned: \(formatDuration(Double(plannedMinutes) * 60)). Pick the new length; everything else stays.")
                HStack(spacing: 6) {
                    ForEach(choices, id: \.self) { m in
                        let on = shorterTo == m
                        Button { shorterTo = m } label: {
                            Text(formatDuration(Double(m) * 60)).font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(on ? Color.white : Theme.plan)
                                .frame(maxWidth: .infinity, minHeight: 38)
                                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(on ? Theme.plan : Theme.plan.opacity(0.12)))
                                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                        .accessibilityIdentifier("change-shorten-\(m)")
                    }
                }
                mainButton(shorterTo.map { "Shorten to " + formatDuration(Double($0) * 60) } ?? "Shorten", id: "change-shorten-go",
                           missing: shorterTo == nil ? "Pick the new length first." : nil) {
                    guard let m = shorterTo, m < plannedMinutes, store.offersChange(workout), var draft = store.draft(of: workout.key) else { return }
                    draft.minutes = Double(m)
                    if let change = store.changeSession(workout.key, to: draft) {
                        outcome = Outcome(words: "Shortened from \(formatDuration(Double(plannedMinutes) * 60)) to \(formatDuration(Double(m) * 60)).",
                                          changeID: change.id)
                    }
                }
            }
            problem
        }
    }

    // MARK: Rest day

    private var restPanel: some View {
        let others = store.displayed.filter { $0.dayKey == workout.dayKey && $0.key != workout.key && $0.canChange(today: today) }
        return VStack(alignment: .leading, spacing: 12) {
            line("This session leaves the plan and \(Dates.long(workout.dayKey)) becomes a rest day. Nothing is owed for it.")
            if !others.isEmpty {
                line("The other session of that day stays. Change it the same way if you want the whole day free.")
            }
            mainButton("Make it a rest day", id: "change-rest-go") {
                guard store.offersChange(workout), let draft = store.draft(of: workout.key) else { return }
                if let change = store.changeSession(workout.key, to: SuggestionApply.restDraft(from: draft)) {
                    outcome = Outcome(words: "\(Dates.long(workout.dayKey)) is a rest day now.", changeID: change.id)
                }
            }
            problem
        }
    }

    /* A change the plan refused says why, in the store's own words — never silently nothing. */
    @ViewBuilder private var problem: some View {
        if let why = store.lastProblem {
            Text(why).font(.footnote).foregroundStyle(Theme.danger)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("change-problem")
        }
    }

    // MARK: what was done, with Undo

    private func result(_ o: Outcome) -> some View {
        let action = o.changeID == nil ? log.actions.last(where: { ($0.kind == .moved || $0.kind == .swapped) && $0.subject == workout.key }) : nil
        let canUndo = o.changeID.map { store.canUndo($0) } ?? (action.map { log.canUndo($0, store: store) } ?? false)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(o.words).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("change-result")
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                if canUndo {
                    Button {
                        if let id = o.changeID { store.undoChange(id) } else if let action { log.undo(action, store: store) }
                        outcome = nil
                    } label: {
                        Text("Undo").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered).tint(Theme.plan)
                    .accessibilityIdentifier("change-undo")
                }
                Button { dismiss() } label: {
                    Text("Done").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent).tint(Theme.plan)
                .accessibilityIdentifier("change-done-main")
            }
            line(o.changeID == nil ? "Undo stays on Today and on the session\u{2019}s page for the rest of the day."
                                   : "Undo also stays under Settings \u{203A} Changes to the plan.")
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
    }
}

/*
 * A drag that the one rule refuses says why (never silently nothing): a session whose day has passed
 * does not lift at all, and a drop on a day that has passed gets this line for a few seconds.
 */
struct RefusedLine253: View {
    @Binding var words: String?
    var body: some View {
        if let w = words {
            Text(w).font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.surface))
                .accessibilityIdentifier("week-refused")
                .task(id: w) {
                    try? await Task.sleep(nanoseconds: 6_000_000_000)
                    if words == w { words = nil }
                }
        }
    }
}
