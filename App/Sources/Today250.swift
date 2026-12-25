import SwiftUI
import WorkoutCore

/*
 * 2.50 Today, simpler. Two pieces of the page:
 *
 * T1 — the Done button under each of today's session cards: the same one tap
 * as "Done · 45m" on the session's page (Store.logAsPlanned), so the same
 * "Marked done … · Undo" line follows it.
 *
 * T6 — one note at a time. Today's note-like cards keep their own rules for
 * when they show; here only the most important one that IS showing stays
 * open, and the others wait behind one line, "3 more notes". The order is
 * Core's (TodayCard250). The illness card and the way-back band are not notes:
 * they stand at the top of Today and are never folded.
 */

/* Under a session card of today that is still to do. Nothing while it is done, missed, or cannot be logged here. */
struct TodayDoneButton250: View {
    @EnvironmentObject var store: Store
    let workout: Workout
    let mapping: Mapping
    /* 2.50.1: in the session card's bottom corner, a little smaller, no row of its own. */
    var inCard = false
    /* 2.55: on a card in the sport's full colour the button is white with the sport's words. */
    var onFill = false

    static func shows(_ store: Store, _ workout: Workout, _ mapping: Mapping) -> Bool {
        guard store.canLog, workout.state == .todo, workout.discipline.id != "rest", !store.isWaiting(workout.key),
              let planned = Plan.plannedSeconds(workout, mapping) else { return false }
        return planned > 0
    }

    var body: some View {
        if Self.shows(store, workout, mapping), let planned = Plan.plannedSeconds(workout, mapping) {
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                Button { store.logAsPlanned(workout) } label: {
                    // 2.53 lane find: "Mark done · 35m", no tick — a tick before "Done" read as a status ("it is done already").
                    // The planned length stays on it, as on the session's page: nothing is invented.
                    Text("Mark done \u{00B7} \(formatDuration(planned))")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(onFill ? Theme.sportDeep(workout.discipline.id) : .white)
                    .padding(.horizontal, inCard ? 14 : 18)
                    .frame(minHeight: inCard ? 34 : 38)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(onFill ? .white : Theme.today))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("today-done-\(workout.dayKey)-\(workout.discipline.id)")
            }
            // It belongs to the card above it (the page spaces its rows 14 apart).
            .padding(.top, inCard ? 0 : -8)
        }
    }
}

/* How tall each note is just now; a note that shows nothing is not there. */
private struct NoteHeights250: PreferenceKey {
    static let defaultValue: [TodayCard250: CGFloat] = [:]
    static func reduce(value: inout [TodayCard250: CGFloat], nextValue: () -> [TodayCard250: CGFloat]) {
        value.merge(nextValue()) { _, new in new }
    }
}

/*
 * Today's notes. Every note is built once and keeps deciding for itself
 * whether it has something to show; this view only measures which ones do,
 * leaves the first of them (TodayCard250's order) open and folds the rest
 * to nothing until "3 more notes" is tapped. `earlier` is the page's own list
 * "Earlier days, not marked".
 */
struct TodayNotes250<Earlier: View>: View {
    @ViewBuilder var earlier: () -> Earlier
    /* The notes that show something now, most important first. */
    @State private var present: [TodayCard250] = []
    /* Opened by a tap; folded again at the next start. */
    @State private var open = TodayNotes250.startOpen

    /* DEBUG only: AMSWS_NOTES_OPEN=1 starts with the notes opened, for a picture. */
    private static var startOpen: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_NOTES_OPEN"] != nil
        #else
        return false
        #endif
    }

    var body: some View {
        let first = TodayCard250.first(present)
        let waiting = TodayCard250.waiting(present)
        let opened = open && !waiting.isEmpty
        VStack(alignment: .leading, spacing: 0) {
            ForEach(TodayCard250.notes, id: \.self) { kind in
                slot(kind, shown: kind == first || (opened && waiting.contains(kind)), top: kind != first)
                if kind == first, !opened, let words = TodayCard250.moreWords(waiting.count) {
                    foldLine(words, up: false, id: "today-more-notes")
                }
            }
            if opened { foldLine(TodayCard250.fewerWords, up: true, id: "today-notes-fewer") }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // No note at all: no room taken either (the page spaces its rows 14 apart).
        .padding(.top, present.isEmpty ? -14 : 0)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(opened ? "today-notes-open" : "today-notes")
        .onPreferenceChange(NoteHeights250.self) { heights in
            let now = TodayCard250.order(heights.filter { $0.value > 1 }.map(\.key))
            if now != present { present = now }
        }
    }

    /* One note, built whether it is shown or not: folded, it takes no room, cannot be tapped and is not read out. */
    private func slot(_ kind: TodayCard250, shown: Bool, top: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) { card(kind) }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .background(GeometryReader { geo in
                Color.clear.preference(key: NoteHeights250.self, value: [kind: geo.size.height])
            })
            .padding(.top, shown && top ? 14 : 0)
            .frame(height: shown ? nil : 0, alignment: .top)
            .opacity(shown ? 1 : 0)
            .allowsHitTesting(shown)
            .disabled(!shown)                     // nor reached with the Tab key (reviewer, 2.50)
            .accessibilityHidden(!shown)
            .environment(\.noteShown250, shown)
    }

    @ViewBuilder
    private func card(_ kind: TodayCard250) -> some View {
        switch kind {
        case .health: EmptyView()                    // at the top of Today, by its own rules
        case .stillSore: HurtFollowUpArea()          // "Is your … still sore?"
        case .suggestion: SuggestionArea()           // the rule book's one card of the day
        case .race: RaceTodayCards()                 // tune-up question, race week, race report
        case .sinceYesterday: SinceYesterdayCard()   // what the app did by itself since he last looked
        case .coachCheckin: NextWeekPairArea()       // "Next week": the rules' offer and the Coach's check-in card
        case .nextWeek: SundayCardArea()             // Sunday evening: next week's sessions
        case .weekReview: ClaudeReviewCard()         // "Your week with Claude"
        case .newBlock: BlockIntroCard()             // the first three days of a block
        case .zones: StrongerZonesArea()             // "Zones from your sessions"
        case .garminOld: GarminOldLine()             // "Garmin not read since Thursday. Tap to see why."
        case .gear: GearLimitCard()                  // shoes or a bike past the limit
        case .earlierDays: earlier()                 // "Earlier days, not marked"
        }
    }

    /* A chevron and a word, in Today's green: it opens the waiting notes in place, or folds them again. */
    private func foldLine(_ words: String, up: Bool, id: String) -> some View {
        Button { withAnimation(.easeInOut(duration: 0.15)) { open = !up } } label: {
            HStack(spacing: 5) {
                Image(systemName: up ? "chevron.up" : "chevron.down").font(.footnote.weight(.semibold))
                Text(words).font(.footnote.weight(.semibold))
                Spacer(minLength: 0)
            }
            .foregroundStyle(Theme.today)
            .padding(.horizontal, 2).padding(.top, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

#if DEBUG
/*
 * Pictures only. AMSWS_NOTES=<n> turns on up to four invented notes through their own switches, in this
 * order: Since yesterday (AMSWS_SINCE), Next week's sessions (AMSWS_SUNDAY_CARD), a pair of shoes past its
 * limit (AMSWS_GEAR_LIMIT), Garmin not read (AMSWS_GARMIN_OLD=30, shows only with Garmin switched on).
 * Together with AMSWS_SUGGEST=card the suggestion is the open note and these wait behind "n more notes";
 * AMSWS_NOTES_OPEN=1 shows them opened. Set before anything reads the switches (the app's init).
 */
enum Today250Debug {
    static func apply() {
        let env = ProcessInfo.processInfo.environment
        // A fresh start (screen tests, pictures) begins with the week card folded, whatever the last run left.
        if env["AMSWS_RESET"] != nil { UserDefaults.standard.removeObject(forKey: "today250.sportsOpen") }
        guard let n = env["AMSWS_NOTES"].flatMap({ Int($0) }), n > 0 else { return }
        let on = [("AMSWS_SINCE", "1"), ("AMSWS_SUNDAY_CARD", "1"), ("AMSWS_GEAR_LIMIT", "1"), ("AMSWS_GARMIN_OLD", "30")]
        for (key, value) in on.prefix(n) where env[key] == nil { setenv(key, value, 1) }
    }
}
#endif

/* 2.50: whether a note on Today is open or waits folded — a folded "Since yesterday" must not count as looked at. */
private struct NoteShown250Key: EnvironmentKey { static let defaultValue = true }
extension EnvironmentValues {
    var noteShown250: Bool {
        get { self[NoteShown250Key.self] }
        set { self[NoteShown250Key.self] = newValue }
    }
}
