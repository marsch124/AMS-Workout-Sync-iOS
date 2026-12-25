import SwiftUI
import WorkoutCore

/*
 * 2.53 lane "find" (his pick, 24 Dec 2026: "Week, Month and Year pages" on the iPhone). The Sessions
 * tab gets the switch List · Week · Month · Year; these are the Week and the Month as an iPhone holds
 * them (the Year is YearView, two months abreast).
 *
 *   Week   the coming seven days from today as seven day rows — never seven squeezed columns.
 *          "Earlier" and "Later" step a week, "Today" comes back.
 *   Month  a calendar with one small bar per session in each day (its sport's colour, drawn by its
 *          look), and the picked day's sessions under it.
 *
 * Nothing here needs a drag: a session is changed with its "Change" button (Change253.swift).
 */

/* One session as a compact row: its bar, sport, short title, length and state, with "Change" at the right. */
struct PhoneSessionRow253: View {
    @EnvironmentObject var store: Store
    let workout: Workout
    let mapping: Mapping
    var breakDays: Set<String> = []
    var breakWord = "Sick"
    /* "week" or "month": the page the row stands on, for its identifier. */
    var place = "week"

    private var look: SessionLook { workout.look(today: store.today, breakDays: breakDays) }
    private var minutes: String? {
        guard let s = Plan.plannedSeconds(workout, mapping), s > 0 else { return nil }
        return formatDuration((s / 60).rounded() * 60)
    }

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            NavigationLink(value: workout.key) {
                HStack(alignment: .center, spacing: 10) {
                    LookFill(sport: workout.discipline.id, look: look)
                        .frame(width: 10)
                        .frame(minHeight: 38, maxHeight: .infinity)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(workout.discipline.label.uppercased())
                            .font(.caption2.weight(.bold)).tracking(0.5)
                            .foregroundStyle(Theme.sportInk(workout.discipline.id))
                        Text(BoardCard.keepTogether(BoardCard.boardTitle(workout.title)))
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                            .lineLimit(2).multilineTextAlignment(.leading)
                        HStack(spacing: 6) {
                            if let minutes { Text(minutes).font(.footnote.monospacedDigit()).foregroundStyle(Theme.secondary) }
                            switch look {
                            case .done: Text("Done").font(.footnote.weight(.semibold)).foregroundStyle(Theme.today)
                            case .missed: MissedWord(font: .footnote.weight(.semibold))
                            case .onBreak: Text(breakWord).font(.footnote.weight(.semibold)).foregroundStyle(Theme.missed)
                            case .toDo: EmptyView()
                            }
                        }
                    }
                    Spacer(minLength: 0)
                    if look == .done { DoneTick().scaleEffect(0.8) }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("\(place)-row-\(workout.dayKey)-\(workout.discipline.id)")
            ChangeButton253(workout: workout, style: .pill)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .fixedSize(horizontal: false, vertical: true)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
    }
}

/* An extra workout as the same kind of row: dotted, with the paler tick. */
struct PhoneExtraRow253: View {
    let extra: ExtraSummary
    let open: () -> Void

    var body: some View {
        let activity = Extras.activity(extra.activity)
        Button(action: open) {
            HStack(alignment: .center, spacing: 10) {
                DottedFill(colorId: activity.colorId).frame(width: 10).frame(minHeight: 38, maxHeight: .infinity)
                VStack(alignment: .leading, spacing: 2) {
                    Text("EXTRA \u{00B7} " + extra.label.uppercased())
                        .font(.caption2.weight(.bold)).tracking(0.5).foregroundStyle(Theme.sportInk(activity.colorId))
                    Text(extra.what.isEmpty ? extra.label : extra.what)
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text).lineLimit(2).multilineTextAlignment(.leading)
                    if let m = extra.minutes {
                        Text(formatDuration(m * 60)).font(.footnote.monospacedDigit()).foregroundStyle(Theme.secondary)
                    }
                }
                Spacer(minLength: 0)
                DoneTick(washed: true).scaleEffect(0.8)
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .fixedSize(horizontal: false, vertical: true)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("phone-extra-\(extra.dayKey)-\(extra.activity)")
    }
}

/* Three buttons side by side, equally wide: back, home, on. Stepping changes nothing in the plan. */
struct PhoneSteps253: View {
    let words: (String, String, String)
    let ids: (String, String, String)
    let back: () -> Void
    let home: () -> Void
    let on: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            step(words.0, ids.0, back)
            step(words.1, ids.1, home)
            step(words.2, ids.2, on)
        }
    }

    private func step(_ word: String, _ id: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(word).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 30)
        }
        .buttonStyle(.bordered).tint(Theme.plan)
        .accessibilityIdentifier(id)
    }
}

/* What a day holds, as the phone pages need it. */
private struct PhoneDay253: Identifiable {
    let dayKey: String
    let sessions: [Workout]
    let extras: [ExtraSummary]
    var id: String { dayKey }
    var isRestOnly: Bool { !sessions.isEmpty && sessions.allSatisfy { $0.discipline.id == "rest" } }

    static func make(_ day: String, _ view: PlanView) -> PhoneDay253 {
        PhoneDay253(dayKey: day, sessions: view.forDay(day), extras: view.extras.filter { $0.dayKey == day })
    }
}

/* The planned and the done time of some days, as one line: "5h 30m planned · 1h 10m done". */
private func phoneHours253(_ days: [PhoneDay253], _ mapping: Mapping) -> String {
    let training = days.flatMap(\.sessions).filter { $0.discipline.id != "rest" }
    let planned = training.reduce(0.0) { $0 + (Plan.plannedSeconds($1, mapping) ?? 0) }
    let done = training.filter { $0.logged && !$0.missed }
        .reduce(0.0) { $0 + (Stats.actualSeconds($1, mapping) ?? Plan.plannedSeconds($1, mapping) ?? 0) }
    return done > 0 ? "\(formatDuration(planned)) planned \u{00B7} \(formatDuration(done)) done" : "\(formatDuration(planned)) planned"
}

// MARK: - Week

struct PhoneWeek253: View {
    @EnvironmentObject var store: Store
    let view: PlanView
    /* The first of the seven days shown; empty means today. */
    @Binding var first: String
    var breakDays: Set<String> = []
    var breakWord = "Sick"
    let add: (String) -> Void
    let openExtra: (ExtraSummary) -> Void

    private var start: String { first.isEmpty ? store.today : first }

    var body: some View {
        let days = (0..<7).map { PhoneDay253.make(PlanView.addDays(start, $0), view) }
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(start == store.today ? "The next seven days" : Dates.short(start) + " \u{2013} " + Dates.short(PlanView.addDays(start, 6)))
                    .font(.title3.weight(.bold)).foregroundStyle(Theme.text)
                    .accessibilityIdentifier("phone-week-title")
                Text(phoneHours253(days, view.mapping))
                    .font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(Theme.secondary)
            }
            PhoneSteps253(words: ("Earlier", "Today", "Later"), ids: ("week-prev", "week-this", "week-next"),
                          back: { first = PlanView.addDays(start, -7) },
                          home: { first = "" },
                          on: { first = PlanView.addDays(start, 7) })
            ForEach(days) { day in dayBlock(day) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("phone-week")
    }

    private func dayBlock(_ day: PhoneDay253) -> some View {
        let isToday = day.dayKey == store.today
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Dates.short(day.dayKey) + (isToday ? " \u{00B7} Today" : ""))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(isToday ? Theme.today : Theme.secondary)
                if breakDays.contains(day.dayKey) {
                    Text(breakWord).font(.footnote.weight(.bold)).foregroundStyle(Theme.missed)
                }
                Spacer(minLength: 0)
                // A new session only on today or a later day: on a day that has passed it would be missed at once.
                if store.canChangePlan, SessionRules253.canLand(on: day.dayKey, today: store.today) {
                    Button { add(day.dayKey) } label: {
                        Glyph(name: "icon-plus", size: 20).foregroundStyle(Theme.plan)
                            .frame(width: 34, height: 26).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("New session on " + Dates.long(day.dayKey))
                    .accessibilityIdentifier("week-add-\(day.dayKey)")
                }
            }
            PhoneDayRows253(day: day.dayKey, sessions: day.sessions, extras: day.extras, restOnly: day.isRestOnly,
                            mapping: view.mapping, breakDays: breakDays, breakWord: breakWord, place: "week", openExtra: openExtra)
        }
        .padding(.top, 2)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("week-day-\(day.dayKey)")
    }
}

/* The rows of one day: its sessions, its extras, or the one line that says there is nothing. */
private struct PhoneDayRows253: View {
    let day: String
    let sessions: [Workout]
    let extras: [ExtraSummary]
    let restOnly: Bool
    let mapping: Mapping
    var breakDays: Set<String> = []
    var breakWord = "Sick"
    var place = "week"
    let openExtra: (ExtraSummary) -> Void

    var body: some View {
        if restOnly {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 2).fill(Theme.sport("rest")).frame(width: 22, height: 3)
                Text("Rest day").font(.subheadline).foregroundStyle(Theme.secondary)
            }
            .padding(.vertical, 2)
        } else {
            ForEach(sessions.filter { $0.discipline.id != "rest" }) { w in
                PhoneSessionRow253(workout: w, mapping: mapping, breakDays: breakDays, breakWord: breakWord, place: place)
            }
        }
        ForEach(extras) { x in PhoneExtraRow253(extra: x) { openExtra(x) } }
        if sessions.isEmpty && extras.isEmpty {
            Text("Nothing planned").font(.subheadline).foregroundStyle(Theme.secondary).padding(.vertical, 2)
        }
    }
}

// MARK: - Month

struct PhoneMonth253: View {
    @EnvironmentObject var store: Store
    let view: PlanView
    /* "2026-12"; empty means this month. */
    @Binding var month: String
    /* The day whose sessions stand under the calendar; empty means today (or the 1st of another month). */
    @Binding var picked: String
    var breakDays: Set<String> = []
    var breakWord = "Sick"
    let add: (String) -> Void
    let openExtra: (ExtraSummary) -> Void

    private var shown: String { month.isEmpty ? PlanOverview.month(of: store.today) : month }
    private var pickedDay: String {
        if !picked.isEmpty, picked.hasPrefix(shown) { return picked }
        return store.today.hasPrefix(shown) ? store.today : PlanOverview.firstDay(shown)
    }

    var body: some View {
        let rows = PlanOverview.grid(shown)
        let inMonth = rows.flatMap { $0 }.filter { $0.hasPrefix(shown) }.map { PhoneDay253.make($0, view) }
        let byDay = Dictionary(uniqueKeysWithValues: rows.flatMap { $0 }.map { ($0, PhoneDay253.make($0, view)) })
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(MonthGrid.title(shown)).font(.title3.weight(.bold)).foregroundStyle(Theme.text)
                    .accessibilityIdentifier("phone-month-title")
                Text(phoneHours253(inMonth, view.mapping))
                    .font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(Theme.secondary)
            }
            PhoneSteps253(words: ("Earlier", "This month", "Later"), ids: ("month-prev", "month-this", "month-next"),
                          back: { month = PlanOverview.adding(-1, to: shown); picked = "" },
                          home: { month = ""; picked = "" },
                          on: { month = PlanOverview.adding(1, to: shown); picked = "" })
            VStack(spacing: 4) {
                HStack(spacing: 4) {
                    ForEach(Array(["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"].enumerated()), id: \.offset) { _, d in
                        Text(d).font(.caption2.weight(.semibold)).foregroundStyle(Theme.secondary)
                            .lineLimit(1).minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity)
                    }
                }
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: 4) {
                        ForEach(row, id: \.self) { day in
                            cell(byDay[day] ?? PhoneDay253(dayKey: day, sessions: [], extras: []), inMonth: day.hasPrefix(shown))
                        }
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("phone-month-grid")

            let day = byDay[pickedDay] ?? PhoneDay253.make(pickedDay, view)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Dates.long(pickedDay) + (pickedDay == store.today ? " \u{00B7} Today" : ""))
                    .font(.subheadline.weight(.bold)).foregroundStyle(pickedDay == store.today ? Theme.today : Theme.text)
                    .accessibilityIdentifier("phone-month-picked")
                if breakDays.contains(pickedDay) {
                    Text(breakWord).font(.footnote.weight(.bold)).foregroundStyle(Theme.missed)
                }
                Spacer(minLength: 0)
                if store.canChangePlan, SessionRules253.canLand(on: pickedDay, today: store.today) {
                    Button { add(pickedDay) } label: {
                        Glyph(name: "icon-plus", size: 20).foregroundStyle(Theme.plan)
                            .frame(width: 34, height: 26).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("New session on " + Dates.long(pickedDay))
                    .accessibilityIdentifier("month-add")
                }
            }
            .padding(.top, 4)
            PhoneDayRows253(day: pickedDay, sessions: day.sessions, extras: day.extras, restOnly: day.isRestOnly,
                            mapping: view.mapping, breakDays: breakDays, breakWord: breakWord, place: "month", openExtra: openExtra)
            Text(HereWords253.here("Tap a day to see its sessions here.")).font(.footnote).foregroundStyle(Theme.secondary)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("phone-month")
    }

    /* A day: its number, and one small bar per session (three at most, then "+2"). */
    private func cell(_ day: PhoneDay253, inMonth: Bool) -> some View {
        let isToday = day.dayKey == store.today
        let isPicked = day.dayKey == pickedDay
        let onBreak = breakDays.contains(day.dayKey)
        let training = day.sessions.filter { $0.discipline.id != "rest" }
        let count = training.count + day.extras.count
        let room = count > 3 ? 2 : count
        let shownSessions = Array(training.prefix(room))
        let shownExtras = Array(day.extras.prefix(max(0, room - shownSessions.count)))
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return Button { picked = day.dayKey } label: {
            VStack(spacing: 3) {
                Text(String(Int(day.dayKey.suffix(2)) ?? 0))
                    .font(.footnote.weight(isToday ? .heavy : .semibold).monospacedDigit())
                    .foregroundStyle(isToday ? Theme.today : (onBreak ? Theme.missed : Theme.text))
                ForEach(shownSessions) { w in
                    LookFill(sport: w.discipline.id, look: w.look(today: store.today, breakDays: breakDays), corner: 2)
                        .frame(height: 6)
                }
                ForEach(shownExtras) { x in
                    DottedFill(colorId: Extras.activity(x.activity).colorId).frame(height: 6)
                }
                if count > room {
                    Text("+\(count - room)").font(.caption2.weight(.semibold)).foregroundStyle(Theme.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 4).padding(.vertical, 4)
            .frame(maxWidth: .infinity, minHeight: 54, alignment: .top)
            .background(shape.fill(isPicked ? Theme.plan.opacity(0.18) : (isToday ? Theme.todayColumn : Theme.dayColumn)))
            .overlay(shape.strokeBorder(isPicked ? Theme.plan : Color.clear, lineWidth: 2))   // today: its green number on pale green, as in the Week; a green outline is Done
            .opacity(inMonth ? 1 : 0.4)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Dates.long(day.dayKey) + ", " + (count == 0 ? "nothing planned" : "\(count) session\(count == 1 ? "" : "s")")
                            + (onBreak ? ", " + breakWord : ""))
        .accessibilityAddTraits(isPicked ? .isSelected : [])
        .accessibilityIdentifier("month-day-\(day.dayKey)")
    }
}
