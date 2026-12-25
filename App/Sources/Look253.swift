import SwiftUI
import WorkoutCore

/*
 * 2.53 lane "find": how a session is drawn — one look, one meaning (Core SessionRules253.look).
 *
 *   done     full colour, green tick
 *   to do    pale (only today and later)
 *   missed   hatched, grey frame, the word "Missed" — marked missed OR its day passed without a mark.
 *            Never red: red is for alarm only.
 *   break    plain grey and the break's word ("Ill") — a day of a named break; not counted.
 */

/*
 * The days of his named breaks (ill, away), and the break's word.
 *
 * ONE wiring point: `source` (the break list and today) and `word`, set once at start. The days are
 * worked out once per change of that list and reused (Core BreakDayCache). Views take `breakDays:` with an
 * empty default and are handed `BreakDays253.days` by the pages that own them.
 */
enum BreakDays253 {
    static var source: () -> (list: [TrainingBreak], today: String) = { ([], "") }
    private static var cache = BreakDayCache()
    static var word: () -> String = { "Sick" }
    /* 2.56: the days ahead up to a last sick day he has set — drawn as paused, never counted (Sick256.daysAhead). */
    static var ahead: () -> Set<String> = { [] }

    static var days: Set<String> {
        #if DEBUG
        // Pictures: AMSWS_BREAK=2026-12-01..2026-12-20 draws those days as a break.
        if let debug = debugDays { return debug }
        #endif
        let now = source()
        return cache.days(now.list, today: now.today).union(ahead())
    }

    #if DEBUG
    private static let debugDays: Set<String>? = {
        guard let raw = ProcessInfo.processInfo.environment["AMSWS_BREAK"] else { return nil }
        let ends = raw.components(separatedBy: "..")
        guard let first = ends.first, parseDayKey(first) != nil else { return [] }
        let last = ends.count > 1 && parseDayKey(ends[1]) != nil ? ends[1] : first
        var out = Set<String>(), day = first, guardCount = 0
        while day <= last, guardCount < 400 { out.insert(day); day = PlanView.addDays(day, 1); guardCount += 1 }
        return out
    }()
    #endif
}

extension Workout {
    /* How this session is drawn now, with his breaks. */
    @MainActor func look(_ store: Store, breakDays: Set<String>? = nil) -> SessionLook {
        look(today: store.today, breakDays: breakDays ?? BreakDays253.days)
    }
}

/* One session as a bar or a block, by its look. */
struct LookFill: View {
    let sport: String
    let look: SessionLook
    var corner: CGFloat = 3

    /* The week strip on Today: one line, the look worked out here. */
    @MainActor init(workout: Workout, store: Store, corner: CGFloat = 3) {
        self.sport = workout.discipline.id
        self.look = workout.look(store)
        self.corner = corner
    }

    init(sport: String, look: SessionLook, corner: CGFloat = 3) {
        self.sport = sport; self.look = look; self.corner = corner
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        switch look {
        case .done: StateFill(sport: sport, state: .done, corner: corner)
        case .toDo: StateFill(sport: sport, state: .todo, corner: corner)
        case .missed:
            StateFill(sport: sport, state: .missed, corner: corner)
                .overlay(shape.strokeBorder(Theme.missed.opacity(0.7), lineWidth: 1))
        case .onBreak: shape.fill(Theme.onBreak)
        }
    }
}

/* The word on a missed session: grey, never red. */
struct MissedWord: View {
    var font: Font = .caption2.weight(.bold)
    var body: some View {
        Text("Missed").font(font).foregroundStyle(Theme.missed)
    }
}

/* The Mac clicks and is no phone (Core DeviceWords253). */
enum HereWords253 {
    static func here(_ text: String) -> String { DeviceWords253.words(text, mac: Device.isMac) }
}
