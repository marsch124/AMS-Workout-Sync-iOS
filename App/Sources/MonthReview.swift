import SwiftUI
import WorkoutCore

/*
 * Month in review (his pick 32, round 28): a card on Progress for a month, and
 * any earlier month through "Earlier months". Sessions and hours done, the
 * hours per sport, the longest session, and how he felt as a count per word.
 * Worked out each time; nothing stored.
 *
 * 2.53: the month that is still running is here too ("December so far"); it
 * was only shown once it was over. No per cent: the tile "Plan followed" is
 * "Days trained". Break days are left out of what was planned and named
 * ("22 days ill, not counted"); the extras that count as training are said
 * beside the hours. The counts are Core's LookBack.month.
 */
struct MonthReviewCard: View {
    let plan: [Workout]
    let extras: [ExtraSummary]
    let mapping: Mapping
    let today: String
    let feel: FeelLog
    let zones: Zones?
    let tests: [TestResult]
    let breaks: BreakInfo

    /*
     * The month the card opens on: the running month, once something in it was due or done; before that
     * (the first day of a month) the month that has just ended. Nil before the plan has a month at all.
     */
    static func shownMonth(_ plan: [Workout], extras: [ExtraSummary], mapping: Mapping, today: String, breakDays: Set<String>) -> String? {
        let months = MonthReview.months(plan, today: today, includingCurrent: true)
        guard let newest = months.last else { return nil }
        let m = LookBack.month(plan, extras: extras, mapping: mapping, month: newest, today: today, breakDays: breakDays)
        if m.sessionsPlanned + m.sessionsDone + m.extras + m.breakDays > 0 || months.count == 1 { return newest }
        return months.dropLast().last
    }

    @State private var chosen: String?
    @State private var listing = false
    @State private var asking = false
    @State private var sharing: SharePayload?

    var body: some View {
        let months = MonthReview.months(plan, today: today, includingCurrent: true)
        if let newest = Self.shownMonth(plan, extras: extras, mapping: mapping, today: today, breakDays: breaks.days) {
            let month = (chosen.flatMap { months.contains($0) ? $0 : nil }) ?? newest
            let f = MonthReview.facts(plan, mapping, month: month, today: today, feel: feel)
            let m = LookBack.month(plan, extras: extras, mapping: mapping, month: month, today: today, breakDays: breaks.days)
            let from = PlanOverview.firstDay(month), to = PlanOverview.lastDay(month)
            let away = breaks.away(from: from, to: to)
            let soFar = m.running ? " so far" : ""
            VStack(alignment: .leading, spacing: 8) {
                head(f, running: m.running, newest: month == newest)
                ProgTileGrid {
                    ProgTile(name: "Sessions", id: "month-sessions") {
                        ProgFigure(figure: "\(m.sessionsDone)")
                        ProgNote(text: "done of \(m.sessionsPlanned) planned" + soFar)
                    }
                    ProgTile(name: "Hours", id: "month-hours") {
                        ProgFigure(figure: LookBack.time(m.doneSeconds))
                        ProgNote(text: "done of \(LookBack.time(m.plannedSeconds)) planned" + soFar)
                        if m.extras > 0 {
                            ProgNote(text: "+ \(LookBack.time(m.extraSeconds)) in \(m.extras) extra\(m.extras == 1 ? "" : "s") that count\(m.extras == 1 ? "s" : "")")
                        }
                    }
                    ProgTile(name: "Days trained", id: "month-days") {
                        ProgFigure(figure: "\(m.daysTrained)", unit: m.daysTrained == 1 ? "day" : "days")
                        ProgNote(text: LookBack.breakDaysWords(m.breakDays, away: away).map { $0 + ", not counted" } ?? "with a session done")
                    }
                    ProgTile(name: "Longest session", id: "month-longest") {
                        if let l = f.longest {
                            ProgFigure(figure: formatDuration(l.seconds))
                            ProgNote(text: "\(l.sport) · \(Dates.short(l.dayKey))")
                        } else {
                            ProgFigure(figure: "—")
                            ProgNote(text: "Nothing done")
                        }
                    }
                }
                // Hours per sport, counted from the same sessions as the tiles above (the break left out; so far only what was due).
                let bySport = PlanOverview.bySport(LookBack.monthPlan(plan, month: month, today: today, breakDays: breaks.days), mapping, from: from, to: to)
                if !bySport.isEmpty { sports(bySport) }
                // 2.54: Today no longer asks; a month without a morning answer shows no "How you felt" tile.
                if f.feelAnswered > 0 { felt(f) }
                Text(LookBack.monthLine(m, away: away) + ". " + MonthReview.longestWords(f, day: Dates.short))
                    .font(.footnote).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("month-closing")
                if m.breakDays > 0, let names = breaks.names(from: from, to: to) {
                    BreakKeyLine(names: names, id: "month-break")
                }
                actions(months: months, month: month, newest: newest)
                if listing { earlier(months: months, month: month) }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("month-review")
            .sheet(isPresented: $asking) {
                MonthReportPage(month: month, make: {
                    asking = false
                    let url = MonthReportMaker.make(plan: plan, extras: extras, mapping: mapping, month: month, today: today, feel: feel,
                                                    zones: zones, tests: tests, breaks: breaks)
                    if let url { sharing = SharePayload(items: [url]) }
                }, cancel: { asking = false })
            }
            .sheet(item: $sharing) { p in ActivitySheet(items: p.items) }
        }
    }

    private func head(_ f: MonthReview.Facts, running: Bool, newest: Bool) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(running ? "THIS MONTH SO FAR" : (newest ? "MONTH IN REVIEW" : "AN EARLIER MONTH")).font(.caption.weight(.bold)).tracking(1).opacity(0.85)
                .accessibilityIdentifier("month-review-kind")
            Text(MonthReview.name(f.month)).font(.largeTitle.weight(.bold))
                .accessibilityIdentifier("month-review-title")
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(ProgressLook.fill))
    }

    /* Hours per sport: its name and figure side by side, a slim bar under. */
    private func sports(_ list: [PlanOverview.SportHours]) -> some View {
        ProgTile(name: "Hours per sport", id: "month-sports") {
            VStack(alignment: .leading, spacing: 7) {
                ForEach(list) { s in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(s.label).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                            Text("\(formatDuration(s.hours.done)) of \(formatDuration(s.hours.planned))")
                                .font(.footnote).foregroundStyle(Theme.secondary)
                            Spacer(minLength: 0)
                        }
                        ProgBar(done: s.hours.done, planned: s.hours.planned, colour: Theme.sport(s.sport))
                    }
                }
            }
            .padding(.top, 3)
        }
    }

    /* How he felt: each word with how many mornings it was (Unwell only when there was one). Counted, never scored. */
    private func felt(_ f: MonthReview.Facts) -> some View {
        ProgTile(name: "How you felt", id: "month-felt") {
            if f.feelAnswered == 0 {
                ProgNote(text: "No morning answers this month")
            } else {
                HStack(spacing: 12) {
                    ForEach(f.feelings.filter { $0.feel != .unwell || $0.count > 0 }, id: \.feel) { c in
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(c.feel.word).font(.subheadline).foregroundStyle(Theme.text)
                            Text("\(c.count)").font(.subheadline.weight(.bold).monospacedDigit()).foregroundStyle(Theme.text)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    Spacer(minLength: 0)
                }
                .lineLimit(1).minimumScaleFactor(0.7)
                ProgNote(text: "mornings answered, by word")
            }
        }
    }

    private func actions(months: [String], month: String, newest: String) -> some View {
        HStack(spacing: 10) {
            Button { asking = true } label: {
                HStack(spacing: 6) {
                    Text("Report as PDF").font(.headline)
                    Glyph(name: "icon-share", size: 20)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(ProgressLook.fill))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("report-pdf")
            if months.count > 1 {
                Button { withAnimation(.easeInOut(duration: 0.2)) { listing.toggle() } } label: {
                    Text(listing ? "Hide months" : "Earlier months").font(.headline).foregroundStyle(Theme.progress)
                        .frame(minHeight: 44).padding(.horizontal, 6)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("month-review-earlier")
            }
        }
    }

    private func earlier(months: [String], month: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(months.reversed()), id: \.self) { m in
                Button { chosen = m; withAnimation { listing = false } } label: {
                    HStack {
                        Text(MonthReview.name(m)).font(.body.weight(m == month ? .bold : .regular)).foregroundStyle(Theme.text)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 9).padding(.horizontal, 12).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("month-review-earlier-\(m)")
            }
        }
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ProgressLook.tile))
    }
}
