import SwiftUI
import WorkoutCore

/*
 * His numbers beside the Plan page's view: time by sport in what is shown
 * (this week, this month or the season), the load of the last twelve weeks,
 * what was done so far, and the weeks to the race. Each figure sits beside its
 * name; no judgement words.
 *
 * 2.53: the card "Plan followed … 74 %" is "Done so far": sessions done of
 * those planned so far and the hours, with no per cent, and the break days in
 * the stretch left out and said ("22 days ill, not counted") — it counted ill
 * days against him. By sport leaves the break out the same way. Load shows the
 * app's one Load figure (LookBack.loadThisWeek).
 */
struct PlanNumbers: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var diary = Diary.shared
    let from: String
    let to: String
    /* "This week", "November 2026", "The season". */
    let scope: String
    /* One column beside the view; two when they stand under it. */
    var columns = 1

    var body: some View {
        if let view = store.view {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: columns),
                      alignment: .leading, spacing: 8) {
                let breaks = BreakInfo.now(store)
                bySport(view, breaks)
                load(view)
                doneSoFar(view, breaks)
                race(view)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("plan-numbers")
        }
    }

    private func card<Content: View>(_ title: String, note: String = "", id: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(title).font(.subheadline.weight(.bold)).foregroundStyle(Theme.progress)
                if !note.isEmpty {
                    Text(note).font(.caption).foregroundStyle(Theme.secondary).lineLimit(1)
                }
            }
            content()
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }

    // MARK: by sport

    private func bySport(_ view: PlanView, _ breaks: BreakInfo) -> some View {
        let sports = PlanOverview.bySport(LookBack.counted(view.plan, breakDays: breaks.days), view.mapping, from: from, to: to)
        let most = max(sports.map(\.hours.planned).max() ?? 0, 1)
        return card("By sport", note: scope, id: "plan-by-sport") {
            if sports.isEmpty {
                Text("Nothing planned").font(.footnote).foregroundStyle(Theme.secondary)
            }
            ForEach(sports) { s in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(s.label).font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                        // Said in the heading's words: done of planned, or planned alone while nothing is done.
                        Text(s.hours.done > 0 ? "\(formatDuration(s.hours.done)) done of \(formatDuration(s.hours.planned))"
                                              : "\(formatDuration(s.hours.planned)) planned")
                            .font(.caption.monospacedDigit()).foregroundStyle(Theme.secondary)
                    }
                    // Planned as the pale bar, done as the solid part, as the week strip draws them.
                    GeometryReader { geo in
                        let colour = Theme.sport(s.sport)
                        let planned = geo.size.width * s.hours.planned / most
                        ZStack(alignment: .leading) {
                            Capsule().fill(colour.opacity(0.3)).frame(width: max(4, planned))
                            Capsule().fill(colour).frame(width: min(planned, max(0, planned * s.hours.done / max(s.hours.planned, 1))))
                        }
                    }
                    .frame(height: 6)
                }
            }
        }
    }

    // MARK: load

    private func load(_ view: PlanView) -> some View {
        let plan = store.displayed
        let extras = store.allExtras
        let outside = Load.outside(diary.found, recorded: Load.recorded(plan, extras: extras, mapping: view.mapping))
        let items = Load.items(plan, extras: extras, mapping: view.mapping, outside: outside, answers: diary.answers)
        let starts = Stats.recentWeekStarts(12, today: store.today)
        let weeks = Load.weeks(items, starts: starts)
        let usual = Load.usual(weeks, firstDay: items.map(\.dayKey).min())
        let tallest = max(weeks.map(\.total).max() ?? 0, 1)
        let now = LookBack.loadThisWeek(items, today: store.today)
        // Always about now, whatever week is chosen above: the twelve weeks up to today.
        return card("Load", note: "last 12 weeks, up to today", id: "plan-load") {
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(Array(weeks.enumerated()), id: \.offset) { i, w in
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(Theme.progress.opacity(i == weeks.count - 1 ? 1 : 0.55))
                        .frame(height: max(2, 44 * w.total / tallest))
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 44, alignment: .bottom)
            // The Progress page's Load card words: this week so far, usual week, minutes × how hard.
            Text("This week so far \(Self.figure(now))" + (usual.map { " \u{00B7} usual week \(Self.figure($0))" } ?? ""))
                .font(.caption.monospacedDigit()).foregroundStyle(Theme.secondary)
            Text("Load = minutes \u{00D7} how hard (1\u{2013}10)")
                .font(.caption2).foregroundStyle(Theme.secondary)
        }
    }

    // MARK: done so far (it was "Plan followed", with a per cent)

    private func doneSoFar(_ view: PlanView, _ breaks: BreakInfo) -> some View {
        let f = LookBack.stretch(view.plan, view.mapping, from: from, to: to, today: store.today, breakDays: breaks.days)
        return card("Done so far", note: scope, id: "plan-done") {
            if f.due > 0 || f.done > 0 {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(f.done) of \(f.due) sessions planned so far").font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                    Text(LookBack.time(f.doneSeconds) + " done").font(.footnote.monospacedDigit()).foregroundStyle(Theme.secondary)
                }
            } else {
                Text("Nothing was planned up to today").font(.footnote).foregroundStyle(Theme.secondary)
            }
            // The break days in the stretch are not counted, and the card says so (F6).
            if let ill = LookBack.breakDaysWords(f.breakDays, away: breaks.away(from: from, to: to)) {
                Text(ill + ", not counted").font(.caption).foregroundStyle(BreakLook.ink)
            }
            // A session recorded on a day still to come is not due yet, so it is named, not counted.
            if f.ahead > 0 {
                Text("\(f.ahead) more done ahead of its day").font(.caption).foregroundStyle(Theme.secondary)
            }
        }
    }

    // MARK: to the race

    @ViewBuilder
    private func race(_ view: PlanView) -> some View {
        if let road = Stats.road(view.visible, today: store.today, mapping: view.mapping), road.isRace,
           let weeks = PlanOverview.weeksTo(road.raceDay, today: store.today) {
            card("To the race", id: "plan-race") {
                RaceSheetLink {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(weeks) week\(weeks == 1 ? "" : "s")").font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                        Text(raceDate(road.raceDay)).font(.footnote).foregroundStyle(Theme.secondary)
                        Text("Race page \u{203A}").font(.footnote.weight(.semibold)).foregroundStyle(Theme.progress)
                    }
                }
            }
        }
    }

    /* One number style with Progress: "1,671", and a real minus sign. */
    private static let number: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "en_GB")
        f.maximumFractionDigits = 0
        f.minusSign = "\u{2212}"
        return f
    }()

    static func figure(_ n: Double) -> String {
        number.string(from: NSNumber(value: n.rounded())) ?? "\(Int(n.rounded()))"
    }

    private func raceDate(_ day: String) -> String {
        var words = Dates.short(day)
        if let d = parseDayKey(day) { words += " " + String(utc.component(.year, from: d)) }
        return words
    }
}
