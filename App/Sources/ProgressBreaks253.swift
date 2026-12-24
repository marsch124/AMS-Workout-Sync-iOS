import SwiftUI
import WorkoutCore

/*
 * 2.53 "A named break, not counted" on the look-back pages (Progress, the
 * month, the wide Plan page's numbers).
 *
 * THE SEAM. `ProgressBreaks.list` is the ONE place these pages get the breaks
 * from. Lane `back` keeps the real list (his illness taps and the breaks he
 * enters, shared between his devices); its page-side reader `BreaksNow.list`
 * arrives with that lane. Until the two are joined this returns no break, so
 * every figure counts as it did before — and the one line to change is marked
 * below. Every count itself lives in Core (LookBack253) and takes the days.
 */
enum ProgressBreaks {
    @MainActor static func list(today: String) -> [TrainingBreak] {
        #if DEBUG
        // Pictures and screen tests: AMSWS_BREAK253="ill:2026-09-14:2026-09-20" (kind:first:last; several with a comma; no last day = still running).
        if let raw = ProcessInfo.processInfo.environment["AMSWS_BREAK253"] { return parse(raw) }
        #endif
        return BreaksNow.list   // joined at the merge: lane back's shared list (Breaks253Store.swift)
    }

    /* The days inside any break, up to today: what every count is handed. */
    @MainActor static func days(today: String) -> Set<String> { Breaks253.breakDays(list(today: today), today: today) }

    static func parse(_ raw: String) -> [TrainingBreak] {
        raw.split(separator: ",").compactMap { one -> TrainingBreak? in
            let p = one.split(separator: ":").map(String.init)
            guard p.count >= 2, let kind = BreakKind(rawValue: p[0]), parseDayKey(p[1]) != nil else { return nil }
            return TrainingBreak(id: "debug|" + p[1], kind: kind, from: p[1], to: p.count > 2 ? p[2] : nil)
        }
    }
}

/* The breaks as one page uses them: the days to leave out, and the names to write on what is drawn grey. */
struct BreakInfo {
    let list: [TrainingBreak]
    let today: String
    let days: Set<String>

    init(list: [TrainingBreak], today: String) {
        self.list = list
        self.today = today
        self.days = Breaks253.breakDays(list, today: today)
    }

    @MainActor static func now(_ store: Store) -> BreakInfo {
        BreakInfo(list: ProgressBreaks.list(today: store.today), today: store.today)
    }

    var any: Bool { !days.isEmpty }

    /* The breaks that touch a stretch of days, oldest first. */
    func touching(from: String, to: String) -> [TrainingBreak] {
        list.filter { !$0.removed && $0.from <= to && $0.lastDay(today: today) >= from && $0.from <= today }
    }

    /* "Ill · 2–23 Dec", or several joined with a comma; nil when none touches the stretch. */
    func names(from: String, to: String) -> String? {
        let all = touching(from: from, to: to).map { $0.label(today: today) }
        return all.isEmpty ? nil : all.joined(separator: ", ")
    }

    /* Every break by its name. */
    var allNames: String? { list.isEmpty ? nil : list.filter { !$0.removed }.map { $0.label(today: today) }.joined(separator: ", ") }

    /* "ill", "away" or "on a break" for the breaks that touch the stretch. */
    func away(from: String, to: String) -> String { LookBack.awayWord(touching(from: from, to: to).map(\.kind)) }
    var awayAll: String { LookBack.awayWord(list.filter { !$0.removed }.map(\.kind)) }

    /* The name of the break a week belongs to (the break of its first break day). */
    func name(week start: String) -> String? {
        (0..<7).lazy.map { PlanView.addDays(start, $0) }
            .compactMap { Breaks253.breakOn($0, in: list, today: today) }.first?.label(today: today)
    }
}

/* What a break is drawn with on these pages: calm grey, the same by day and by night. Grey here means "break, not counted". */
enum BreakLook {
    static let fill = Theme.secondary.opacity(0.38)
    static let ink = Theme.secondary
}

/* One grey line that names the break under a drawing: a grey square, then "Ill · 2–23 Dec: not counted". */
struct BreakKeyLine: View {
    let names: String
    var words = "not counted"
    var id = "break-key"
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            RoundedRectangle(cornerRadius: 3, style: .continuous).fill(BreakLook.fill).frame(width: 12, height: 12)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
            Text(names + ": " + words).font(.caption).foregroundStyle(BreakLook.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }
}
