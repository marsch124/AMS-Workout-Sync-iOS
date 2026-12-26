import SwiftUI
import WorkoutCore

/*
 * 2.53 (E4): "Plan tomorrow tonight". In Today's Tomorrow line: "When? Morning \u{00B7}
 * Midday \u{00B7} Evening". His answer is for that one day, the same on every device
 * (the shelf, `today/when253`), and gone when the day is over. The next morning
 * Today says "This morning: run 48 min" above the session.
 *
 * It is a note for him and nothing else: it changes no plan and times no
 * reminder (the reminders keep the times set in Settings \u{203A} Reminders).
 */
enum TomorrowWhenStore253 {
    @MainActor static func plan(_ shelf: ShelfStore) -> DayPartPlan253 {
        shelf.value(DayPartPlan253.self, for: DayPartPlan253.shelfKey) ?? DayPartPlan253()
    }

    /* The entry is there but this build cannot read it, or a newer build wrote it: nothing is written over it. */
    @MainActor static func locked(_ shelf: ShelfStore) -> Bool {
        if let plan = shelf.value(DayPartPlan253.self, for: DayPartPlan253.shelfKey) { return plan.isNewer }
        return shelf.has(DayPartPlan253.shelfKey)
    }

    @MainActor static func set(_ part: DayPart253?, on day: String, today: String, shelf: ShelfStore) {
        guard !locked(shelf) else { return }
        let old = plan(shelf)
        let new = old.setting(part, on: day, today: today)
        if new != old { shelf.set(new, for: DayPartPlan253.shelfKey) }
    }

    static func words(_ sessions: [Workout], _ mapping: Mapping) -> [(sport: String, seconds: Double?)] {
        sessions.map { (sport: $0.discipline.label, seconds: Plan.plannedSeconds($0, mapping)) }
    }
}

/*
 * 2.63 (his ask: "all too large … maybe only icons"): three small icons at the right of the Tomorrow heading;
 * the chosen one is filled and the heading says it ("Tomorrow morning"). Before: three wide word buttons on a row of their own.
 */
struct TomorrowWhenRow253: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared
    @ObservedObject private var keeper = SuggestionKeeper.shared
    let tomorrow: [Workout]

    var body: some View {
        let training = tomorrow.filter { $0.discipline.id != "rest" }
        // Never while he rests: a rest is not asked when it will be trained through.
        let resting = SickNow.resting(keeper)
        if !resting, let day = training.first?.dayKey, day > store.today {
            let chosen = Self.debugPart ?? TomorrowWhenStore253.plan(shelf).part(on: day)
            if !TomorrowWhenStore253.locked(shelf) {
                HStack(spacing: 4) {
                    ForEach(DayPart253.allCases, id: \.self) { part in
                        let on = chosen == part
                        Button {
                            TomorrowWhenStore253.set(on ? nil : part, on: day, today: store.today, shelf: shelf)
                        } label: {
                            // Always the same width: the word stands in the heading, so nothing moves under the finger.
                            Image(systemName: Self.icon(part)).font(.subheadline.weight(.semibold))
                            .foregroundStyle(on ? Color.white : Theme.today)
                            .frame(minWidth: 34, minHeight: 26)
                            .background(Capsule().fill(on ? Theme.mainButton : Theme.today.opacity(0.14)))
                            // The finger gets more room than the eye sees.
                            .padding(.vertical, 6).contentShape(Rectangle()).padding(.vertical, -6)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(part.word)
                        .accessibilityHint("When you will train tomorrow")
                        .accessibilityIdentifier("tomorrow-when-" + part.rawValue)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .fixedSize()
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("tomorrow-when")
            }
        }
    }

    /* Not the weather's sunrise and sunset (the times of light), and never a moon: a moon is a rest day. */
    static func icon(_ part: DayPart253) -> String {
        switch part {
        case .morning: return "cup.and.saucer.fill"
        case .midday: return "sun.max.fill"
        case .evening: return "lamp.table.fill"
        }
    }

    /* DEBUG only: AMSWS_WHEN=morning|midday|evening shows the row answered and Today's line, for a picture. */
    static var debugPart: DayPart253? {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_WHEN"].flatMap(DayPart253.init(rawValue:))
        #else
        return nil
        #endif
    }
}

/*
 * On the day itself, above today's session: "This morning: run 48 min". One hook
 * line in TodayView draws it. Only while a session of today is still to do, and
 * never while he rests. The line is a menu: another time of day, or remove the note.
 */
struct TodayWhenLine253: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared
    @ObservedObject private var keeper = SuggestionKeeper.shared
    let sessions: [Workout]
    let mapping: Mapping

    var body: some View {
        let today = store.today
        let open = sessions.filter { $0.discipline.id != "rest" && $0.state == .todo }
        let resting = SickNow.resting(keeper)
        if !resting, let part = TomorrowWhenRow253.debugPart ?? TomorrowWhenStore253.plan(shelf).part(on: today),
           let line = TomorrowWhen253.todayLine(part, sessions: TomorrowWhenStore253.words(open, mapping)) {
            Group {
                if TomorrowWhenStore253.locked(shelf) {
                    // A newer version keeps the answer: it is shown, and cannot be changed here.
                    Text(line).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.today)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Menu {
                        ForEach(DayPart253.allCases, id: \.self) { p in
                            Button(p.word + (p == part ? " (now)" : "")) { TomorrowWhenStore253.set(p, on: today, today: today, shelf: shelf) }
                        }
                        Button("Remove this note", role: .destructive) { TomorrowWhenStore253.set(nil, on: today, today: today, shelf: shelf) }
                    } label: {
                        HStack(spacing: 5) {
                            Text(line).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).accessibilityHidden(true)
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(Theme.today)
                        .contentShape(Rectangle())
                    }
                }
            }
            .padding(.horizontal, 2).padding(.bottom, -6)
            .accessibilityIdentifier("today-when-line")
            .accessibilityHint("Your note from yesterday. Opens a menu to change or remove it.")
        }
    }
}
