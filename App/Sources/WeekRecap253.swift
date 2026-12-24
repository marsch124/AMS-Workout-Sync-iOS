import SwiftUI
import WorkoutCore

/*
 * 2.53 (E3): "My week, every Sunday". A recap card on Today from Sunday 17:00
 * until Monday night, made on the device from the plan (no Claude, no network,
 * nothing stored): "Your week \u{00B7} 9\u{2013}15 Nov: 6 sessions \u{00B7} 7h 36m \u{00B7} longest: run 3h 11m \u{00B7}
 * felt Good 4 mornings. Next week: 9 sessions; the main one is Saturday's long run."
 * Every past week can be read again under Progress ("Your weeks"). The rules and
 * the words are in Core (`WeekRecapRule253`); this file reads the plan and draws.
 */
enum WeekRecaps253 {
    /* What the rule needs from the plan, read once for a card or a whole list. */
    struct Source {
        let sessions: [RecapSession253]
        let extras: [RecapExtra253]
        let feel: [String: Int]
        let breakDays: Set<String>
        let firstDay: String?
        /* Time done per week (by its Monday), for "your biggest week so far". */
        let doneByWeek: [String: Double]
    }

    @MainActor static func source(_ store: Store, diary: Diary, keeper: SuggestionKeeper) -> Source? {
        guard let view = store.view else { return nil }
        let sessions = view.plan.filter { $0.discipline.id != "rest" }.map { w -> RecapSession253 in
            RecapSession253(day: w.dayKey, sport: w.discipline.id, label: w.discipline.label, title: w.title,
                            plannedSeconds: Plan.plannedSeconds(w, view.mapping) ?? 0, done: w.logged && !w.missed,
                            actualSeconds: Stats.actualSeconds(w, view.mapping), isKey: w.isKey)
        }
        guard !sessions.isEmpty else { return nil }
        var done: [String: Double] = [:]
        for s in sessions where s.done { done[PlanView.weekStart(s.day), default: 0] += s.actualSeconds ?? s.plannedSeconds }
        return Source(sessions: sessions,
                      extras: view.extras.filter(\.isTraining).map { RecapExtra253(day: $0.dayKey, seconds: ($0.minutes ?? 0) * 60) },
                      feel: diary.feel.days, breakDays: SeasonNow253.breakDays(keeper),
                      firstDay: sessions.map(\.day).min(), doneByWeek: done)
    }

    @MainActor static func make(_ src: Source, monday: String, keeper: SuggestionKeeper, resting: Bool = false) -> WeekRecap253 {
        let before = src.doneByWeek.filter { $0.key < monday }.values.max()
        // "Biggest so far" needs a few weeks to be measured against.
        let enough = src.doneByWeek.keys.filter { $0 < monday }.count >= 3
        return WeekRecapRule253.make(monday: monday, sessions: src.sessions, extras: src.extras, feel: src.feel,
                                     breakDays: src.breakDays, breakWord: SeasonNow253.breakWord(keeper, monday: monday),
                                     resting: resting, biggestBefore: enough ? before : nil)
    }

    /* The window on Today: Sunday 17:00 until Monday night (AMSWS_RECAP=1 shows it at any hour, for a picture). */
    static func inWindow(now: Date = Date()) -> Bool {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_RECAP"] != nil { return true }
        #endif
        return WeekRecapRule253.showing(now: now)
    }
}

/* The card on Today. One hook line in TodayView draws it. */
struct WeekRecapCard253: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var diary = Diary.shared
    @ObservedObject private var keeper = SuggestionKeeper.shared
    /* The week whose card he put away, on this device. */
    @AppStorage("recap253.hiddenWeek") private var hiddenWeek = ""
    @State private var listOpen = false

    var body: some View {
        let monday = WeekRecapRule253.week(today: store.today)
        if WeekRecaps253.inWindow(), hiddenWeek != monday,
           let src = WeekRecaps253.source(store, diary: diary, keeper: keeper),
           let first = src.firstDay, PlanView.addDays(monday, 6) >= first {
            let resting = IllnessNow.status(keeper)?.0.resting == true
            let recap = WeekRecaps253.make(src, monday: monday, keeper: keeper, resting: resting)
            VStack(alignment: .leading, spacing: 6) {
                Text(recap.title).font(.headline).foregroundStyle(Theme.text)
                    .accessibilityIdentifier("recap-title")
                ForEach(Array(recap.lines.enumerated()), id: \.offset) { i, line in
                    Text(line).font(.subheadline).foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("recap-line-\(i)")
                }
                if let next = recap.next {
                    Text(next).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.today)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("recap-next")
                }
                HStack(spacing: 8) {
                    Button { listOpen = true } label: { Text("Earlier weeks").frame(maxWidth: .infinity) }
                        .accessibilityIdentifier("recap-earlier")
                    Button { withAnimation(.easeInOut(duration: 0.15)) { hiddenWeek = monday } } label: { Text("Put away").frame(maxWidth: .infinity) }
                        .accessibilityIdentifier("recap-put-away")
                }
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.bordered).controlSize(.small).tint(Theme.today)
                .padding(.top, 4)
                Text("Put away hides this card on this \(Device.word). It stays under Progress \u{203A} Your weeks.")
                    .font(.caption).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("recap-card")
            .sheet(isPresented: $listOpen) { WeekRecapList253().environmentObject(store) }
        }
    }
}

/* "Your weeks": every past week's recap, newest first. Opened from Progress and from the card. */
struct WeekRecapList253: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var diary = Diary.shared
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    if let src = WeekRecaps253.source(store, diary: diary, keeper: keeper), let first = src.firstDay {
                        let sundayEvening = Calendar.current.component(.hour, from: Date()) >= 17
                        let weeks = WeekRecapRule253.pastWeeks(firstDay: first, today: store.today, sundayEvening: sundayEvening)
                        if weeks.isEmpty {
                            none("Your first week is still running. Its recap comes on Sunday at 17:00.")
                        } else {
                            Text("One recap a week, made from your plan each Sunday at 17:00. Newest first.")
                                .font(.footnote).foregroundStyle(Theme.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            ForEach(weeks, id: \.self) { monday in row(WeekRecaps253.make(src, monday: monday, keeper: keeper)) }
                        }
                    } else {
                        none("No plan on this \(Device.word) yet. The recaps come with it.")
                    }
                }
                .padding(16).readableWidth(680)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Your weeks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("recaps-done")
                }
            }
        }
        .tint(Theme.progress)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("recaps-page")
    }

    private func none(_ text: String) -> some View {
        Text(text).font(.body).foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("recaps-none")
    }

    /* A past week: its dates and what was done. What "next week" was is not said again. */
    private func row(_ recap: WeekRecap253) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(Words253.weekDates(monday: recap.monday)).font(.headline).foregroundStyle(Theme.progress)
            ForEach(Array(recap.lines.enumerated()), id: \.offset) { _, line in
                Text(line).font(.subheadline).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("recaps-week-" + recap.monday)
    }
}

/*
 * The season lane's rows on Progress. One hook line in ProgressView draws it:
 * "Your weeks" (every week's recap) and, once a race is over, "Race results".
 */
struct SeasonLooksBack253: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared
    @State private var weeksOpen = false
    @State private var result: RaceWeekTarget?

    var body: some View {
        let races = RaceResults253.targets(store)
        if store.view != nil {
            VStack(alignment: .leading, spacing: 0) {
                link("Your weeks", "A recap of every week, newest first", id: "progress-your-weeks") { weeksOpen = true }
                ForEach(races) { race in
                    Divider().padding(.leading, 12)
                    link("Race result \u{00B7} " + race.title, RaceResults253.rowWords(race, shelf: shelf), id: "progress-race-result-" + race.day) { result = race }
                }
            }
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("progress-season-rows")
            .sheet(isPresented: $weeksOpen) { WeekRecapList253().environmentObject(store) }
            .sheet(item: $result) { race in NavigationStack { RaceResultPage253(target: race) }.environmentObject(store) }
            #if DEBUG
            .task { if ProcessInfo.processInfo.environment["AMSWS_RECAPS"] != nil { weeksOpen = true } }
            #endif
        }
    }

    private func link(_ title: String, _ sub: String, id: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.headline).foregroundStyle(Theme.text)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Text(sub).font(.footnote).foregroundStyle(Theme.secondary)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.progress)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}
