import SwiftUI
import WorkoutCore

/*
 * 2.53 (his picks "What you built" and "How the long ones grew").
 *
 * What you built is the first card of Progress: since the plan began, how many
 * sessions, how many hours, and per sport the kilometres that were really
 * logged (a sport with no distance shows its time). The extras that count as
 * training are in the totals, and the card says so. Every figure only grows.
 * All of it is counted in Core (LookBack.built); nothing is stored.
 */
struct BuiltCard: View {
    let built: LookBack.Built

    var body: some View {
        if built.any {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("WHAT YOU BUILT" + (built.since.map { " \u{00B7} SINCE " + GlanceData.dayMonth($0).uppercased() } ?? ""))
                        .font(.caption.weight(.bold)).tracking(1).opacity(0.85)
                    Text("\(built.sessions) session\(built.sessions == 1 ? "" : "s") \u{00B7} \(LookBack.time(built.seconds))")
                        .font(.title.weight(.bold)).lineLimit(1).minimumScaleFactor(0.6)
                        .accessibilityIdentifier("built-total")
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14).padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(ProgressLook.fill))
                if !built.sports.isEmpty {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: 8, alignment: .top)], alignment: .leading, spacing: 8) {
                        ForEach(built.sports) { s in sport(s) }
                    }
                }
                if let line = LookBack.builtExtrasLine(built) {
                    Text(line + ".").font(.footnote).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("built-extras")
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("built-card")
        }
    }

    private func mark(_ id: String) -> String {
        switch id {
        case "swim", "bike", "run", "strength", "mobility", "rowing", "yoga", "walk", "hike", "ski": return "icon-" + id
        case "brick": return "icon-bike"
        case "race": return "icon-race"
        default: return "icon-other"
        }
    }

    /* The sport's mark and name, and right beside it the kilometres logged — or the time, where no distance was. */
    private func sport(_ s: LookBack.SportBuilt) -> some View {
        HStack(alignment: .center, spacing: 6) {
            Glyph(name: mark(s.id), size: 20).foregroundStyle(Theme.sportInk(s.id))
            VStack(alignment: .leading, spacing: 0) {
                Text(s.label).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text).lineLimit(1)
                Text(s.km > 0 ? LookBack.kmText(s.km) : LookBack.time(s.seconds))
                    .font(.subheadline.weight(.bold).monospacedDigit()).foregroundStyle(Theme.text).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(ProgressLook.tile))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("built-sport-\(s.id)")
    }
}

/*
 * How the long ones grew, inside Your bests: for run, ride and swim, the
 * longest done session of each month by time, oldest month first. A month with
 * break days is written in grey, and the break is named under the lines.
 */
struct GrewLines: View {
    let grew: [LookBack.Grew]
    let breaks: BreakInfo

    var body: some View {
        if !grew.isEmpty {
            ProgTile(name: "How the long ones grew", id: "grew-card") {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(grew) { g in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(g.kind.title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                            line(g).font(.subheadline.monospacedDigit())
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("grew-\(g.kind.rawValue)")
                    }
                    ProgNote(text: "The longest one of each month, by time.")
                    if grew.contains(where: { $0.months.contains { $0.breakDays > 0 } }), let first = grew.flatMap(\.months).first?.month,
                       let names = breaks.names(from: PlanOverview.firstDay(first), to: breaks.today) {
                        BreakKeyLine(names: names, words: "a month with break days is grey", id: "grew-break")
                    }
                }
                .padding(.top, 3)
            }
        }
    }

    /* "Sep 55m · Oct 1h 03m · Nov 3h 11m", a month with break days in grey. */
    private func line(_ g: LookBack.Grew) -> Text {
        var out = Text("")
        for (i, m) in g.months.enumerated() {
            if i > 0 { out = out + Text(" \u{00B7} ").foregroundColor(Theme.secondary) }
            out = out + Text(ProgressNav.monthShort(m.month) + " " + LookBack.time(m.seconds))
                .foregroundColor(m.breakDays > 0 ? BreakLook.ink : Theme.text)
        }
        return out
    }
}
