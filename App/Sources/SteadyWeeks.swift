import SwiftUI
import WorkoutCore

/*
 * Weeks trained (2.53, his pick "Totals that only grow"; it was "Steady
 * weeks": weeks in a row with 90 % of the plan done, which one missed session
 * or one cold set to 0).
 *
 * One figure that only grows: how many weeks he trained since the plan began,
 * and beside it the weeks in a break. Under it the last twelve weeks as small
 * squares: full purple = trained (at least one session done), grey = a break
 * week (four or more break days; not counted), outlined = a week with no
 * training. This week has the word "now" under it. Counted in Core
 * (LookBack.weekMarks, LookBack.weekTally).
 */
struct SteadyWeeksCard: View {
    let plan: [Workout]
    let extras: [ExtraSummary]
    let today: String
    let breaks: BreakInfo
    /* For a picture: show it even before the plan has a week behind it. */
    var always = false

    var body: some View {
        let squares = LookBack.weekMarks(plan, extras: extras, today: today, breakDays: breaks.days)
        let tally = LookBack.weekTally(plan, extras: extras, today: today, breakDays: breaks.days)
        let hasAway = squares.contains { $0.kind == .away }
        if always || plan.contains(where: { $0.dayKey < today && $0.discipline.id != "rest" }) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Weeks trained").font(.headline).foregroundStyle(Theme.progress)
                ProgTile(name: "Since " + (LookBack.since(plan).map(GlanceData.dayMonth) ?? "the start"), id: "steady-weeks") {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(tally.trained)").font(.largeTitle.weight(.bold)).foregroundStyle(Theme.text)
                        Text(tally.trained == 1 ? "week trained" : "weeks trained").font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                        if tally.away > 0 {
                            Text("\u{00B7} \(tally.away) week\(tally.away == 1 ? "" : "s") \(breaks.awayAll)")
                                .font(.footnote.weight(.semibold)).foregroundStyle(BreakLook.ink)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("weeks-trained")
                    HStack(alignment: .top, spacing: 5) {
                        ForEach(Array(squares.enumerated()), id: \.offset) { i, s in
                            VStack(spacing: 3) {
                                square(s)
                                    .accessibilityElement(children: .ignore)
                                    .accessibilityLabel("Week of \(Dates.short(s.start)), \(words(s))\(s.isNow ? ", this week" : "")")
                                    .accessibilityIdentifier("steady-square-\(i + 1)")
                                Text(s.isNow ? "now" : " ").font(.caption2.weight(s.isNow ? .bold : .regular))
                                    .foregroundStyle(Theme.progress)
                            }
                            .frame(maxWidth: 44)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 6)
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous).fill(Theme.progress).frame(width: 12, height: 12)
                        Text("trained").font(.caption).foregroundStyle(Theme.secondary)
                        if hasAway {
                            RoundedRectangle(cornerRadius: 3, style: .continuous).fill(BreakLook.fill).frame(width: 12, height: 12)
                                .padding(.leading, 8)
                            Text("break, not counted").font(.caption).foregroundStyle(Theme.secondary)
                        }
                        RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(Theme.progress, lineWidth: 1.4).frame(width: 12, height: 12)
                            .padding(.leading, 8)
                        Text("no training").font(.caption).foregroundStyle(Theme.secondary)
                    }
                    .padding(.top, 2)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Full square: a week you trained." + (hasAway ? " Grey square: a break week, not counted." : "") + " Outlined square: a week with no training.")
                    .accessibilityIdentifier("steady-key")
                    if hasAway, let first = squares.first?.start, let names = breaks.names(from: first, to: today) {
                        BreakKeyLine(names: names, words: "grey weeks", id: "steady-break")
                    }
                    ProgNote(text: "A full square is a week with at least one session done. A week with four or more break days is grey. The last twelve weeks, oldest on the left.")
                        .padding(.top, 2)
                }
            }
        }
    }

    private func words(_ s: LookBack.WeekMark) -> String {
        switch s.kind {
        case .trained: return "trained"
        case .away: return breaks.name(week: s.start).map { "a break week, \($0)" } ?? "a break week"
        case .open: return s.isNow ? "nothing done yet" : "no training"
        }
    }

    @ViewBuilder private func square(_ s: LookBack.WeekMark) -> some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        switch s.kind {
        case .trained: shape.fill(Theme.progress).aspectRatio(1, contentMode: .fit)
        case .away: shape.fill(BreakLook.fill).aspectRatio(1, contentMode: .fit)
        case .open: shape.strokeBorder(Theme.progress, lineWidth: 1.6).aspectRatio(1, contentMode: .fit)
        }
    }
}
