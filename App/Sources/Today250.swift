import SwiftUI
import WorkoutCore

/*
 * 2.50 Today, simpler. (T1, the Done button on today's cards, went in 2.60:
 * Mark done is on the session's page.)
 *
 * T6 — one note at a time. Today's note-like cards keep their own rules for
 * when they show; here only the most important one that IS showing stays
 * open, and the others wait under it, each as a small button with its own sign,
 * colour and name (2.75, his ask; before: one line, "3 more notes"). The order is
 * Core's (TodayCard250). The illness card and the way-back band are not notes:
 * they stand at the top of Today and are never folded.
 */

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
 * leaves the first of them (TodayCard250's order) open and folds each other
 * one to nothing until its button is tapped. `earlier` is the page's own list
 * "Earlier days, not marked".
 */
struct TodayNotes250<Earlier: View>: View {
    @ViewBuilder var earlier: () -> Earlier
    /* The notes that show something now, most important first. */
    @State private var present: [TodayCard250] = []
    /* Opened by a tap on their buttons; folded again at the next start. */
    @State private var open: Set<TodayCard250> = TodayNotes250.startOpen ? Set(TodayCard250.notes) : []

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
        let opened = !open.isDisjoint(with: waiting)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(TodayCard250.notes, id: \.self) { kind in
                slot(kind, shown: kind == first || (waiting.contains(kind) && open.contains(kind)), top: kind != first)
                if kind == first, !waiting.isEmpty {
                    FlowRow { ForEach(waiting, id: \.self) { button($0) } }
                        .padding(.top, 8)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("today-notes-waiting")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // No note at all: no room taken either (2.60: the notes bring their own gap).
        .padding(.top, present.isEmpty ? 0 : 14)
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

    /* A waiting note's button: its sign on its colour, its name, a chevron. Filled with its colour while the note is open. */
    private func button(_ kind: TodayCard250) -> some View {
        let isOpen = open.contains(kind)
        let hue = kind.hue
        return Button {
            withAnimation(.easeInOut(duration: 0.15)) { if isOpen { open.remove(kind) } else { open.insert(kind) } }
        } label: {
            HStack(spacing: 6) {
                Glyph(name: kind.icon, size: 16).foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(hue))
                    .accessibilityHidden(true)
                Text(kind.name).font(.footnote.weight(.semibold)).foregroundStyle(isOpen ? .white : Theme.text)
                Image(systemName: isOpen ? "chevron.up" : "chevron.down").font(.caption2.weight(.bold))
                    .foregroundStyle(isOpen ? .white : Theme.secondary)
            }
            .padding(.leading, 3).padding(.trailing, 8).padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(isOpen ? hue : Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(hue, lineWidth: 1))
            .contentShape(Rectangle().inset(by: -4))   // more room for the finger than for the eye
        }
        .buttonStyle(.plain)
        .accessibilityLabel(kind.name)
        .accessibilityValue(isOpen ? "open" : "closed")
        .accessibilityIdentifier("today-note-\(kind)")
    }
}

/* The sign and the colour of a waiting note: those of the part of the app it belongs to. White stands on every one. */
private extension TodayCard250 {
    var icon: String {
        switch self {
        case .health, .stillSore: return "icon-body"
        case .suggestion, .nextWeek, .newBlock: return "icon-plan"
        case .race: return "icon-race"
        case .sinceYesterday, .earlierDays: return "icon-clock"
        case .coachCheckin: return "icon-walk"           // the Coach's mark
        case .weekReview, .zones: return "icon-progress"
        case .garminOld: return "icon-sync"
        case .gear: return "icon-run"
        }
    }

    var hue: Color {
        switch self {
        case .health, .stillSore, .weekReview: return Theme.mainButton
        case .suggestion, .sinceYesterday, .nextWeek: return Theme.plan.deepHead
        case .race, .newBlock: return Theme.seasonFill
        case .coachCheckin: return Theme.coachFill
        case .zones: return Theme.progress.deepHead
        case .earlierDays, .garminOld: return Theme.settings.deepHead
        case .gear: return GearLook.fill
        }
    }
}

#if DEBUG
/*
 * Pictures only. AMSWS_NOTES=<n> turns on up to four invented notes through their own switches, in this
 * order: Since yesterday (AMSWS_SINCE), Next week's sessions (AMSWS_SUNDAY_CARD), a pair of shoes past its
 * limit (AMSWS_GEAR_LIMIT), Garmin not read (AMSWS_GARMIN_OLD=30, shows only with Garmin switched on).
 * Together with AMSWS_SUGGEST=card the suggestion is the open note and these wait as buttons under it;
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
