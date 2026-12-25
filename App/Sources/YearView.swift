import SwiftUI
import WorkoutCore

/*
 * The Year view of the Plan page: every month of the plan, from its first
 * month to its last, as a compact block — the month's name with its planned
 * and done hours beside it, and a small calendar where each day is a square
 * in the colour of its main session's sport, filled the way the week strip
 * fills its bars: solid once recorded, pale while still to do, hatched when
 * missed; an empty square is a rest day. Race day is in the race's colour,
 * today has a dark outline (green round a thing is Done). A tap on a month opens it in the Month view.
 *
 * 2.53: a day that passed without a mark is drawn Missed (never pale "to do"); the days of a named
 * break (`breakDays`, ill or away) are plain grey with the break's word in the key; the weekday
 * letters are an Apple text size (they were a fixed 9 points); on the iPhone the months stand two
 * abreast (`narrow`).
 */
struct YearView: View {
    @EnvironmentObject var store: Store
    /* The days of his named breaks; the lead wires the real list (BreakDays253). */
    var breakDays: Set<String> = []
    /* The break's word in the key. */
    var breakWord = "Sick"
    /* The iPhone: two months abreast. */
    var narrow = false
    let openMonth: (String) -> Void

    var body: some View {
        if let view = store.view {
            let byDay = Dictionary(grouping: view.visible, by: \.dayKey)
            let keys = view.plan.map(\.dayKey)
            let road = Stats.road(view.visible, today: store.today, mapping: view.mapping)
            let raceDay = road?.isRace == true ? road?.raceDay : nil
            let months = PlanOverview.months(from: keys.min() ?? store.today, to: keys.max() ?? store.today)
            // 2.23, his pick: the months under a heading per year when the season crosses a new year.
            let years = Array(Set(months.map { String($0.prefix(4)) })).sorted()
            VStack(alignment: .leading, spacing: 10) {
                ForEach(years, id: \.self) { year in
                    if years.count > 1 {
                        Text(year).font(.headline.weight(.bold)).foregroundStyle(Theme.plan)
                            .padding(.top, year == years.first ? 0 : 6)
                            .accessibilityIdentifier("year-heading-\(year)")
                    }
                    LazyVGrid(columns: narrow ? [GridItem(.flexible(), spacing: 10, alignment: .top), GridItem(.flexible(), spacing: 10, alignment: .top)]
                                        : [GridItem(.adaptive(minimum: 150, maximum: 250), spacing: 10, alignment: .top)],
                              alignment: .leading, spacing: 10) {
                        ForEach(months.filter { $0.hasPrefix(year) }, id: \.self) { m in
                            Button { openMonth(m) } label: {
                                block(m, view, byDay: byDay, raceDay: raceDay)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("year-month-\(m)")
                        }
                    }
                }
                key(hasRace: raceDay != nil, hasBreak: breakDays.contains { $0 >= (keys.min() ?? "") && $0 <= (keys.max() ?? "") })
                SeasonPhases(columns: narrow ? 1 : 2)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("year-view")
        }
    }

    private func block(_ month: String, _ view: PlanView, byDay: [String: [Workout]], raceDay: String?) -> some View {
        let hours = PlanOverview.hours(view.plan, view.mapping, from: PlanOverview.firstDay(month), to: PlanOverview.lastDay(month))
        let isNow = month == PlanOverview.month(of: store.today)
        return VStack(alignment: .leading, spacing: 6) {
            let name = Text(MonthGrid.title(month))
                .font(.subheadline.weight(.bold)).foregroundStyle(isNow ? Theme.today : Theme.text)
                .lineLimit(1)
            let figure = Text(hours.done > 0 ? "\(formatDuration(hours.planned)) \u{00B7} \(formatDuration(hours.done)) done"
                                             : formatDuration(hours.planned))
                .font(.caption2.monospacedDigit()).foregroundStyle(Theme.secondary)
                .lineLimit(1)
            // The hours always on the line under the name, in the same place on every month.
            VStack(alignment: .leading, spacing: 1) { name.minimumScaleFactor(0.8); figure.minimumScaleFactor(0.8) }
            VStack(spacing: 3) {
                HStack(spacing: 3) {
                    ForEach(Array(["M", "T", "W", "T", "F", "S", "S"].enumerated()), id: \.offset) { _, d in
                        Text(d).font(.caption2.weight(.semibold)).foregroundStyle(Theme.secondary)
                            .lineLimit(1).minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity)
                    }
                }
                let rows = PlanOverview.grid(month)
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: 3) {
                        ForEach(row, id: \.self) { day in
                            square(day, inMonth: day.hasPrefix(month), sessions: byDay[day] ?? [],
                                   mapping: view.mapping, raceDay: raceDay)
                        }
                    }
                }
                // Every month as tall as one of six weeks, so the cards line up in an even grid.
                ForEach(rows.count..<6, id: \.self) { _ in
                    HStack(spacing: 3) {
                        ForEach(0..<7, id: \.self) { _ in
                            Color.clear.aspectRatio(1, contentMode: .fit).frame(maxWidth: .infinity)
                        }
                    }
                    .accessibilityHidden(true)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.border, lineWidth: 0.5))
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(MonthGrid.title(month)), \(formatDuration(hours.planned)) planned, \(formatDuration(hours.done)) done")
    }

    @ViewBuilder
    private func square(_ day: String, inMonth: Bool, sessions: [Workout], mapping: Mapping, raceDay: String?) -> some View {
        let shape = RoundedRectangle(cornerRadius: 2.5, style: .continuous)
        Group {
            if !inMonth {
                Color.clear
            } else if day == raceDay {
                shape.fill(Theme.sport("race"))
            } else {
                // 2.53: the one Core rule (LookBack.yearDay) — done as soon as anything was done, a past day without a mark
                // Missed, a day of a break grey, its rest days too.
                switch LookBack.yearDay(day, sessions: sessions, mapping: mapping, today: store.today, breakDays: breakDays) {
                case .session(let sport, let look): LookFill(sport: sport, look: look, corner: 2.5)
                case .onBreak: shape.fill(Theme.onBreak)
                case .rest: shape.strokeBorder(Theme.border, lineWidth: 1)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .overlay {
            if inMonth && day == store.today { Self.todayMark.padding(-2) }
        }
    }

    /* Today in the Year: a dark outline, for its squares carry no day to turn green. */
    static var todayMark: some View {
        RoundedRectangle(cornerRadius: 3.5, style: .continuous).strokeBorder(Theme.text, lineWidth: 1.5)
    }

    /* The meanings in words, small and grey, with the same squares. One square, one meaning (Core KeyTable253 says the same). */
    private func key(hasRace: Bool, hasBreak: Bool) -> some View {
        FlowRow(spacing: 12) {
            keyItem(LookFill(sport: "run", look: .done, corner: 2.5), "Done")
            keyItem(LookFill(sport: "run", look: .toDo, corner: 2.5), "To do, today or later")
            keyItem(LookFill(sport: "run", look: .missed, corner: 2.5), "Missed")
            if hasBreak { keyItem(LookFill(sport: "run", look: .onBreak, corner: 2.5), breakWord + ", not counted") }
            keyItem(RoundedRectangle(cornerRadius: 2.5).strokeBorder(Theme.border, lineWidth: 1), "Rest day")
            if hasRace { keyItem(RoundedRectangle(cornerRadius: 2.5).fill(Theme.sport("race")), "Race day") }
            keyItem(Self.todayMark, "Today")
            Text(HereWords253.here("Colour = the day's main sport \u{00B7} Tap a month to open it"))
                .font(.caption2).foregroundStyle(Theme.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("year-key")
    }

    private func keyItem<V: View>(_ mark: V, _ words: String) -> some View {
        HStack(spacing: 4) {
            mark.frame(width: 10, height: 10)
            Text(words).font(.caption2).foregroundStyle(Theme.secondary)
        }
    }
}
