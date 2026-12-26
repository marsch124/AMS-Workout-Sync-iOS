import SwiftUI
import WorkoutCore

/*
 * 2.49 "What I did · Undo". After each of his own taps that changes something
 * (Missed, Move, Take it, Not done after all) the session's page shows a line in
 * one pattern for the rest of that day (2.60: no longer Today, but for what no page can say):
 * what the app did, then Undo — or, where no real undo exists, where he can
 * change it. The words and the rules are Core's (TodayActions); this file
 * keeps the list on this device and draws the line.
 */
@MainActor
final class TodayActionLog: ObservableObject {
    static let shared = TodayActionLog()

    @Published private(set) var actions: [TodayAction] = []
    /* An Undo is running: what it does (not done, a move back) is not a new action of his. */
    private var undoing = false
    private let key = "todayActions"

    private init() {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_RESET"] != nil { UserDefaults.standard.removeObject(forKey: key) }
        #endif
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([TodayAction].self, from: data) {
            actions = saved
        }
    }

    private func record(_ a: TodayAction) {
        guard !undoing else { return }
        actions = TodayActions.recorded(a, in: actions, today: a.day)
        save()
    }

    private func remove(_ id: String) {
        actions = TodayActions.removed(id, from: actions)
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(actions) { UserDefaults.standard.set(data, forKey: key) }
    }

    private func name(_ w: Workout) -> String { TodayActions.name(day: w.dayKey, sport: w.discipline.label) }

    // MARK: his taps

    func done(_ w: Workout, seconds: Double?, today: String, plain: Bool = false) {
        record(TodayAction(day: today, kind: .done, subject: w.key, name: name(w),
                           minutes: seconds.map { Int(($0 / 60).rounded()) }, plain: plain))
    }

    func missed(_ w: Workout, today: String) {
        record(TodayAction(day: today, kind: .missed, subject: w.key, name: name(w),
                           detail: NeighbourRules.takenBackByHim(w) ? TodayActions.closedDetail : nil))
    }

    /* `restAgain`: the session turns back into the rest day it was (a session the watch had brought back), so there is nothing to open. */
    func notDone(_ w: Workout, today: String, restAgain: Bool = false) {
        record(TodayAction(day: today, kind: .notDone, subject: w.key, name: name(w), detail: restAgain ? TodayActions.restAgainDetail : nil))
    }

    func moved(_ w: Workout, to day: String, today: String, changeID: String? = nil) {
        record(TodayAction(day: today, kind: .moved, subject: w.key, name: name(w), fromDay: w.dayKey, toDay: day, changeID: changeID))
    }

    func swapped(_ a: Workout, _ b: Workout, today: String) {
        record(TodayAction(day: today, kind: .swapped, subject: a.key, name: name(a), fromDay: a.dayKey, toDay: b.dayKey,
                           otherKey: b.key, otherName: name(b)))
    }

    func took(card id: String, headline: String, today: String) {
        record(TodayAction(day: today, kind: .took, subject: id, detail: headline))
    }

    func kept(card id: String, today: String, nextWeek: Bool = false) {
        record(TodayAction(day: today, kind: .kept, subject: id, detail: nextWeek ? TodayActions.nextWeekDetail : nil))
    }

    /* A taken card was undone somewhere else on this device (or its line can go): no line left behind. */
    func forget(subject: String) {
        guard actions.contains(where: { $0.subject == subject }) else { return }
        actions.removeAll { $0.subject == subject }
        save()
    }

    /* A week-board move taken back with the board's own Undo. */
    func forget(changeID: String) {
        guard actions.contains(where: { $0.changeID == changeID }) else { return }
        actions.removeAll { $0.changeID == changeID }
        save()
    }

    /* The sessions each card taken today changed. */
    func cards(today: String) -> [String: Set<String>] {
        var out: [String: Set<String>] = [:]
        for a in actions where a.kind == .took && a.day == today { out[a.subject] = SuggestionKeeper.shared.sessions(ofCard: a.subject) }
        return out
    }

    // MARK: Undo

    private func now(_ key: String?, _ store: Store) -> TodayActions.SessionNow? {
        guard let key, let w = store.workout(key) else { return nil }
        var minutes: Int?; var more = false
        if let mapping = store.mapping, w.logged, !w.missed {
            let a = Stats.actualsOf(w, mapping)
            minutes = Stats.actualSeconds(w, mapping).map { Int(($0 / 60).rounded()) }
            more = a.km > 0 || a.hr > 0 || a.rpe > 0
        }
        return TodayActions.SessionNow(day: w.dayKey, done: w.logged && !w.missed, missed: w.missed, minutes: minutes, more: more)
    }

    func canUndo(_ a: TodayAction, store: Store) -> Bool {
        #if DEBUG
        if a.subject.hasPrefix("sample-") { return TodayActions.hasUndo(a.kind) }
        #endif
        guard TodayActions.hasUndo(a.kind) else { return false }
        if a.kind == .took { return SuggestionKeeper.shared.changed?.id == a.subject }
        guard store.canLog else { return false }
        return TodayActions.canUndo(a, session: now(a.subject, store), other: now(a.otherKey, store))
    }

    func undo(_ a: TodayAction, store: Store) {
        guard canUndo(a, store: store) else { return }
        undoing = true
        defer { undoing = false }
        switch a.kind {
        case .done:
            guard let w = store.workout(a.subject) else { return }
            store.notDone(w)
            remove(a.id)
        case .moved:
            guard let w = store.workout(a.subject), let from = a.fromDay else { return }
            // A move made as a change to the plan goes back as that change; else the same way it came.
            if let id = a.changeID, store.canUndo(id) { store.undoChange(id) } else { store.move(w, to: from) }
            remove(a.id)
        case .swapped:
            guard let w = store.workout(a.subject), let other = a.otherKey.flatMap({ store.workout($0) }) else { return }
            store.swap(w, other)
            remove(a.id)
        case .took:
            let keeper = SuggestionKeeper.shared
            keeper.undo()
            // Still "Changed": the undo was refused, and the keeper's grey line says why.
            if keeper.changed?.id != a.subject { remove(a.id) }
        case .missed:
            guard let w = store.workout(a.subject) else { return }
            store.notMissed(w, closed: a.detail == TodayActions.closedDetail)
            remove(a.id)
        case .kept, .notDone:
            break
        }
    }

    // MARK: pictures (DEBUG)

    #if DEBUG
    /* AMSWS_ACTIONS=1: four invented lines on Today (done, moved, missed, kept), for pictures. */
    func debugSeed(today: String) {
        guard ProcessInfo.processInfo.environment["AMSWS_ACTIONS"] != nil, !actions.contains(where: { $0.subject.hasPrefix("sample-") }) else { return }
        let t = Date()
        actions = [
            TodayAction(day: today, kind: .kept, subject: "sample-4", at: t.addingTimeInterval(-40)),
            TodayAction(day: today, kind: .missed, subject: "sample-3", name: "Mon swim", at: t.addingTimeInterval(-30)),
            TodayAction(day: today, kind: .moved, subject: "sample-2", name: "Thu swim", fromDay: PlanView.addDays(today, 1),
                        toDay: PlanView.addDays(today, 2), at: t.addingTimeInterval(-20)),
            TodayAction(day: today, kind: .done, subject: "sample-1", name: TodayActions.name(day: today, sport: "run"), minutes: 45, at: t)
        ]
    }
    #endif
}

/* One line: what the app did · Undo (or where to change it). `n` is its place in the list, for the identifiers. */
struct TodayActionLine: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var log = TodayActionLog.shared
    @ObservedObject private var keeper = SuggestionKeeper.shared
    let action: TodayAction
    let n: Int
    var undone: () -> Void = {}

    var body: some View {
        let undoable = log.canUndo(action, store: store)
        let instead = TodayActions.instead(action, canUndo: undoable) ?? ""
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                (Text(TodayActions.what(action).bikeWords).fontWeight(.semibold).foregroundColor(Theme.text)
                 + Text(instead.isEmpty ? "" : " \u{00B7} " + instead.bikeWords).foregroundColor(Theme.secondary))
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(TodayActions.sentence(action, canUndo: undoable))
                    .accessibilityIdentifier("today-action-\(n)")
                if undoable {
                    Button("Undo") { log.undo(action, store: store); undone() }
                        .settingsButton(tint: Theme.plan)
                        .accessibilityIdentifier("today-action-undo-\(n)")
                }
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
    }
}

/* Today: only what no session's page can say (2.60). One hook in TodayView. */
struct TodayActionsArea: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var log = TodayActionLog.shared

    var body: some View {
        let lines = TodayActions.leftOnToday(log.actions, today: store.today, cards: log.cards(today: store.today)) { log.canUndo($0, store: store) }
        if lines.isEmpty {
            // Nothing to show: NO view at all (2.51.1). The old empty row with a top padding of −14 still
            // took two of the page's 14-point gaps, so Today had about 28 points of nothing under the session card.
            #if DEBUG
            if ProcessInfo.processInfo.environment["AMSWS_ACTIONS"] != nil {
                Color.clear.frame(height: 0).padding(.top, -14).accessibilityHidden(true)
                    .onAppear { log.debugSeed(today: store.today) }
            }
            #endif
        } else {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(lines.enumerated()), id: \.element.id) { i, a in
                    TodayActionLine(action: a, n: i)
                }
            }
        }
    }
}

/* A session's page: the line of the action made on this session today, if any. One hook in SessionView. */
struct SessionActionLine: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var log = TodayActionLog.shared
    let key: String
    /* An Undo of a card that did nothing says why, here where it was tapped. */
    @State private var said: String?

    var body: some View {
        // 2.61: "Marked missed" goes once the session is not missed any more (logged after all, here or on another device).
        let missed = store.workout(key)?.missed ?? false
        let lines = TodayActions.lines(forSession: key, in: log.actions, today: store.today, cards: log.cards(today: store.today))
            .filter { $0.kind != .missed || missed }
        ForEach(Array(lines.enumerated()), id: \.element.id) { i, a in
            TodayActionLine(action: a, n: i) { said = SuggestionKeeper.shared.takeUndoNotice() }
        }
        if let said {
            Text(said).font(.footnote).foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("session-undo-said")
        }
    }
}

/* 2.49 "What happens next": the one sentence that ends a status on Today. Grey, small, never a button. */
struct NextLine: View {
    let text: String
    let id: String

    var body: some View {
        Text(text)
            .font(.caption).foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier(id)
    }
}
