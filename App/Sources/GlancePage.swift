import SwiftUI
import WorkoutCore

/*
 * The season's parts (2.25, "At a glance", his pick 30 Nov 2026: the whole season the way his plan workbook's
 * Overview, Progress, Tests and Adjustment Guide tabs showed it).
 *
 * 2.50 (his pick T3): At a glance is no page of its own any more. Its parts stand on the one Progress page,
 * which draws them from here: the hours chart first (GlanceChart), then, further down, the tiles, the race's
 * legs and simulations, the phases, how the plan is built, tests and zones, the rules for bending the plan and
 * where the hours went. What Progress already said is not said twice (see `uniqueTiles`). The parts keep their
 * amber and their identifiers. Nothing here can be changed; it only gathers.
 *
 * 2.53: counted with the break days left out (LookBack.counted), break weeks drawn grey and named; no per cent
 * anywhere ("39 % · plan 41 %" under Where the hours went is now hours, sessions and kilometres per sport); the
 * chart says this week and this month in words; the fixed 8–10 pt letters are Apple's caption size.
 */
struct SeasonParts: View {
    enum Part { case tiles, race, phases, reference }

    @EnvironmentObject var store: Store
    let data: GlanceData
    let part: Part
    /* A wide window (Progress stands in two columns there). */
    var wide = false
    /* The page's own width: the zone tables stand side by side only where they fit. */
    var width: CGFloat = 0

    /*
     * The tiles Progress does not already show. Days to the race, hours done of planned and the whole season's
     * hours stand on the race card at the top of Progress (they were the tiles race, done and season).
     */
    static let uniqueTiles = ["key", "phase", "extras"]

    /* 2.50 (T12): parts with nothing to show yet are left out; Progress counts them in its closing line. */
    static func sportsWaiting(_ d: GlanceData) -> Bool { !d.built.sports.contains { $0.seconds > 0 } }
    @MainActor static func zonesWaiting(_ d: GlanceData, _ store: Store) -> Bool { d.tests.isEmpty && store.zones == nil }
    static func raceHasMore(_ d: GlanceData) -> Bool { !d.race.legs.isEmpty || !d.race.course.isEmpty || !d.race.sims.isEmpty }

    var body: some View {
        switch part {
        case .tiles:
            tiles(data)
        case .race:
            if Self.raceHasMore(data) { raceCard(data) }
        case .phases:
            phasesCard(data)
        case .reference:
            if wide {
                HStack(alignment: .top, spacing: 14) {
                    // Three equal columns: no card is narrower than the one above it.
                    VStack(spacing: 14) { builtCard(data) }.frame(maxWidth: .infinity, alignment: .top)
                    if !Self.zonesWaiting(data, store) {
                        VStack(spacing: 14) { zonesCard(data) }.frame(maxWidth: .infinity, alignment: .top)
                    }
                    VStack(spacing: 14) {
                        rulesCard(data)
                        if !Self.sportsWaiting(data) { sportsCard(data) }
                    }
                    .frame(maxWidth: .infinity, alignment: .top)
                }
            } else {
                if !Self.zonesWaiting(data, store) { zonesCard(data) }
                rulesCard(data)
                if !Self.sportsWaiting(data) { sportsCard(data) }
                builtCard(data)
            }
        }
    }

    // MARK: tiles

    private func tiles(_ d: GlanceData) -> some View {
        let shown = d.tiles.filter { Self.uniqueTiles.contains($0.id) }
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: max(1, shown.count))
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(shown) { t in
                VStack(alignment: .leading, spacing: 1) {
                    Text(t.figure)
                        .font(.title3.weight(.bold).monospacedDigit())
                        .foregroundStyle(Theme.text)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text(t.label).font(.caption).foregroundStyle(Theme.text).lineLimit(2)
                    if !t.note.isEmpty {
                        Text(t.note).font(.caption2).foregroundStyle(Theme.secondary).lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 58, alignment: .topLeading)
                .padding(.horizontal, 10).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("glance-tile-" + t.id)
            }
        }
    }

    // MARK: the cards below the chart

    private func phasesCard(_ d: GlanceData) -> some View {
        GlanceCard(title: "Phases", id: "glance-phases") {
            ForEach(d.phases) { p in
                HStack(alignment: .center, spacing: 8) {
                    RoundedRectangle(cornerRadius: 2).fill(p.colour).frame(width: 10, height: 10)
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 6) {
                            Text(p.title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                            if p.isNow { Text("now").font(.caption2.weight(.bold)).foregroundStyle(Theme.today) }
                        }
                        Text(p.line).font(.caption).foregroundStyle(Theme.secondary)
                    }
                    Spacer(minLength: 6)
                    VStack(alignment: .leading, spacing: 2) {
                        DoneBar(part: p.planned > 0 ? p.done / p.planned : 0).frame(width: 84)
                        Text(p.doneLine).font(.caption2).foregroundStyle(Theme.secondary)
                    }
                    .frame(width: 92, alignment: .leading)
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func raceCard(_ d: GlanceData) -> some View {
        GlanceCard(title: d.race.title, id: "glance-race", colour: Theme.sport("race")) {
            // The race's day stands on the race card at the top of Progress.
            if !d.race.legs.isEmpty {
                HStack(spacing: 14) {
                    ForEach(d.race.legs, id: \.self) { leg in
                        Text(leg).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                            .lineLimit(1).fixedSize()
                    }
                }
            }
            if !d.race.course.isEmpty {
                Text(d.race.course).font(.caption).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(d.race.sims, id: \.self) { sim in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("S").font(.caption.weight(.bold)).foregroundStyle(Theme.season)
                    Text(sim).font(.caption).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func builtCard(_ d: GlanceData) -> some View {
        GlanceCard(title: "How the plan is built", id: "glance-built") {
            ForEach(d.builtRows, id: \.0) { row in NameFigure(name: row.0, figure: row.1) }
        }
    }

    private func zonesCard(_ d: GlanceData) -> some View {
        GlanceCard(title: "Tests and zones", id: "glance-zones") {
            if !d.tests.isEmpty {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(d.tests, id: \.number) { t in
                        VStack(spacing: 2) {
                            Circle()
                                .fill(t.past ? Theme.season : Color.clear)
                                .overlay(Circle().strokeBorder(Theme.season, lineWidth: 1.5))
                                .frame(width: 11, height: 11)
                            Text("W\(t.number)").font(.caption2).foregroundStyle(Theme.secondary)
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Test weeks: " + d.tests.map { "week \($0.number)" + ($0.past ? " past" : " to come") }.joined(separator: ", "))
            }
            if let z = store.zones {
                let known = z.current.filter { !$0.value.isEmpty }
                if !known.isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: 14) {
                        ForEach(known.prefix(4), id: \.label) { row in
                            VStack(alignment: .leading, spacing: 0) {
                                Text(row.value).font(.headline.monospacedDigit()).foregroundStyle(Theme.text)
                                Text(shortLabel(row.label)).font(.caption2).foregroundStyle(Theme.secondary).lineLimit(1)
                            }
                        }
                    }
                    if !z.latestTest.isEmpty {
                        Text("From " + z.latestTest).font(.caption2).foregroundStyle(Theme.secondary)
                    }
                }
                let tables = z.tables.filter { t in t.rows.contains { !$0.value.isEmpty } }
                if !tables.isEmpty {
                    let layout = wide && width >= 1250 ? AnyLayout(HStackLayout(alignment: .top, spacing: 12)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                    layout {
                        ForEach(tables.prefix(3), id: \.title) { table in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tableTitle(table.title)).font(.caption.weight(.bold)).foregroundStyle(Theme.secondary).lineLimit(2)
                                ForEach(Array(table.rows.enumerated()), id: \.offset) { _, row in
                                    NameFigure(name: zoneName(row.label), figure: row.value, small: true, oneLine: true)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                        }
                    }
                }
            } else {
                // Only beside the test weeks: with neither, the whole card waits (T12).
                Text("No zones yet: enter a test result under Settings \u{203A} Your zones.")
                    .font(.caption).foregroundStyle(Theme.secondary)
            }
        }
    }

    private func rulesCard(_ d: GlanceData) -> some View {
        GlanceCard(title: "Rules for bending the plan", id: "glance-rules") {
            ForEach(d.rules, id: \.title) { r in
                VStack(alignment: .leading, spacing: 0) {
                    Text(r.title).font(.caption.weight(.bold)).foregroundStyle(Theme.text)
                    Text(r.line).font(.caption).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.bottom, 2)
            }
        }
    }

    /* 2.53: hours, sessions and logged kilometres per sport — figures that grow; the shares in per cent are gone. */
    private func sportsCard(_ d: GlanceData) -> some View {
        let sports = d.built.sports.filter { $0.seconds > 0 }
        let all = max(sports.reduce(0) { $0 + $1.seconds }, 1)
        return GlanceCard(title: "Where the hours went", id: "glance-sports") {
                GeometryReader { geo in
                    HStack(spacing: 1) {
                        ForEach(sports) { s in
                            Rectangle().fill(Theme.sport(s.id))
                                .frame(width: max(1, (geo.size.width - CGFloat(sports.count)) * CGFloat(s.seconds / all)))
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                }
                .frame(height: 9)
                .accessibilityHidden(true)
                ForEach(sports) { s in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        RoundedRectangle(cornerRadius: 2).fill(Theme.sport(s.id)).frame(width: 10, height: 10)
                        Text(s.label).font(.subheadline).foregroundStyle(Theme.text)
                        Text(Glance.hours(s.seconds)).font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(Theme.text)
                        Text(([s.sessions > 0 ? "\(s.sessions) session\(s.sessions == 1 ? "" : "s")" : nil,
                               s.km > 0 ? LookBack.kmText(s.km) : nil] as [String?]).compactMap { $0 }.joined(separator: " \u{00B7} "))
                            .font(.caption).foregroundStyle(Theme.secondary).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("glance-sport-\(s.id)")
                }
        }
    }

    // MARK: words

    private func shortLabel(_ label: String) -> String {
        let l = label.lowercased()
        if l.contains("lthr") || l.contains("pulse") || l.contains("heart") { return "threshold pulse" }
        if l.contains("ftp") || l.contains("power") { return "bike power" }
        if l.contains("css") || l.contains("swim") { return "swim /100 m" }
        if l.contains("weight") { return "weight" }
        return label
    }
    private func tableTitle(_ t: String) -> String {
        let l = t.lowercased()
        if l.contains("heart") { return "Pulse" }
        if l.contains("power") { return "Bike power" }
        if l.contains("swim") { return "Swim /100 m" }
        return t.capitalized
    }
    /* "Z2 — Aerobic" → "Z2": a zone by its number; any other row keeps its words, shortened. */
    private func zoneName(_ label: String) -> String {
        let t = label.trimmingCharacters(in: .whitespaces)
        if t.count >= 2, t.first == "Z", t.dropFirst().first?.isNumber == true { return String(t.prefix(2)) }
        return t.replacingOccurrences(of: " (threshold)", with: "").replacingOccurrences(of: " pace", with: "")
            .replacingOccurrences(of: " effort", with: "")
    }
}

/* A card of this page: its name in the page's amber, then what it holds. */
private struct GlanceCard<Content: View>: View {
    let title: String
    let id: String
    var colour: Color = Theme.season
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.headline).foregroundStyle(colour).accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(id)
    }
}

/* The figure right beside its name, never at the far edge. */
private struct NameFigure: View {
    let name: String
    let figure: String
    var small = false
    /* Zone rows: the name may shrink a little, the figure never breaks. */
    var oneLine = false
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(name).font(small ? .caption : .subheadline).foregroundStyle(Theme.secondary)
                .lineLimit(oneLine ? 1 : nil).minimumScaleFactor(oneLine ? 0.75 : 1)
            Text(figure.isEmpty ? "\u{2014}" : figure).font((small ? Font.caption : .subheadline).weight(.semibold).monospacedDigit())
                .foregroundStyle(Theme.text).lineLimit(1).fixedSize()
        }
    }
}

/* How much of something is done: an amber part on a pale track. */
private struct DoneBar: View {
    let part: Double
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.border)
                Capsule().fill(Theme.season).frame(width: geo.size.width * min(1, max(0, part)))
            }
        }
        .frame(height: 6)
    }
}

/*
 * Hours, week by week: one bar per plan week up to the race. The outline is
 * the planned hours, the fill what was done in each sport's colour. Under each
 * bar a strip in its phase colour; above it T (test week), S (race
 * simulation) or the race flag. Today's week has a green outline.
 */
struct GlanceChart: View {
    let data: GlanceData
    var compact = false

    var body: some View {
        let h: CGFloat = compact ? 96 : 150
        let top = max(data.weeks.map { max($0.planned, $0.doneAll) }.max() ?? 1, 1)
        VStack(alignment: .leading, spacing: 4) {
            Text("Hours, week by week").font(.headline).foregroundStyle(Theme.season)
            // 2.53: the bars say nothing in numbers, so one line does: this week and this month.
            if !data.weekLine.isEmpty {
                Text(data.weekLine).font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("glance-week-line")
            }
            HStack(alignment: .bottom, spacing: compact ? 1.5 : 3) {
                ForEach(data.weeks) { w in
                    let away = data.awayWeeks.contains(w.monday)
                    VStack(spacing: 2) {
                        mark(w).frame(height: 13)
                        ZStack(alignment: .bottom) {
                            Color.clear.frame(height: h)
                            if away {
                                // A break week: one grey block (what was done in it, or a low stub), no outline of planned hours.
                                Rectangle().fill(BreakLook.fill).frame(height: max(6, h * CGFloat(w.doneAll / top)))
                            } else {
                                VStack(spacing: 0) {
                                    ForEach(Glance.sportOrder.reversed(), id: \.self) { s in
                                        if let sec = w.done[s], sec > 0 {
                                            Rectangle().fill(GlanceData.colour(s)).frame(height: h * CGFloat(sec / top))
                                        }
                                    }
                                }
                                RoundedRectangle(cornerRadius: 2, style: .continuous)
                                    .strokeBorder(w.isNow(data.today) ? Theme.today : Theme.secondary.opacity(0.75),
                                                  lineWidth: w.isNow(data.today) ? 2 : 1)
                                    .frame(height: max(2, h * CGFloat(w.planned / top)))
                            }
                        }
                        .frame(height: h)
                        RoundedRectangle(cornerRadius: 1).fill(data.phaseColour(w.phaseIndex)).frame(height: 4)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(data.chartWords)
            phaseNames
            if let names = data.breakNames {
                BreakKeyLine(names: names, words: "grey weeks, not counted", id: "glance-break")
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("glance-chart")
    }

    @ViewBuilder private func mark(_ w: Glance.Week) -> some View {
        if w.hasRace {
            Glyph(name: "icon-race", size: compact ? 9 : 12).foregroundStyle(Theme.sport("race"))
        } else if w.hasSim {
            Text("S").font(.caption2.weight(.bold)).foregroundStyle(Theme.secondary).fixedSize()
        } else if w.isTest {
            Text("T").font(.caption2.weight(.bold)).foregroundStyle(Theme.season).fixedSize()
        } else {
            Color.clear
        }
    }

    private var phaseNames: some View {
        GeometryReader { geo in
            let total = CGFloat(max(1, data.weeks.count))
            HStack(spacing: 0) {
                ForEach(data.phases) { p in
                    Text(p.name)
                        .font(compact ? .caption2.weight(.bold) : .caption.weight(.bold))
                        .foregroundStyle(p.colour)
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .frame(width: geo.size.width * CGFloat(p.weeks) / total, alignment: .leading)
                }
            }
        }
        .frame(height: 14)
    }
}

/* Everything the page shows, worked out once each time it is drawn. */
struct GlanceData {
    struct Tile: Identifiable { let id: String; let figure: String; let label: String; let note: String }
    struct Phase: Identifiable {
        let id: Int
        let name: String
        /* 2.73: "Base 3 \u{00B7} Aerobic endurance", for the list; the bars have room for the short name only. */
        let title: String
        let colour: Color
        let weeks: Int
        let line: String
        let planned: Double
        let done: Double
        let isNow: Bool
        var doneLine: String { done > 0 ? Glance.hours(done) + " of " + Glance.hours(planned) : Glance.hours(planned) + " planned" }
    }
    struct Race { var title = "The race"; var day = ""; var legs: [String] = []; var course = ""; var sims: [String] = [] }
    struct TestWeek { let number: Int; let past: Bool }

    let today: String
    let weeks: [Glance.Week]
    let phases: [Phase]
    let phaseCount: Int
    let tiles: [Tile]
    let race: Race
    let builtRows: [(String, String)]
    let tests: [TestWeek]
    let rules: [(title: String, line: String)]
    /* 2.53: what was done per sport (hours, sessions, logged km), the Mondays of the break weeks, their names, and the chart's line in words. */
    let built: LookBack.Built
    let awayWeeks: Set<String>
    let breakNames: String?
    let weekLine: String

    func phaseColour(_ i: Int) -> Color { Theme.phase(i, of: phaseCount) }

    var chartWords: String {
        let done = weeks.filter { $0.doneAll > 0 }.count
        return "Hours for \(weeks.count) weeks: outline is planned, colour is done. \(done) weeks have something done."
            + (breakNames.map { " Grey weeks are a break, not counted: \($0)." } ?? "")
    }

    static func colour(_ sport: String) -> Color { Theme.sport(sport == "other" ? "rest" : sport) }
    static func sportName(_ sport: String) -> String {
        ["swim": "Swim", "bike": "Bike", "run": "Run", "strength": "Strength"][sport] ?? "Other"
    }

    /* "31 Aug": short enough for a phase's line on the iPhone. */
    private static let dayMonthFormat = Dates.formatter("dMMM")
    static func dayMonth(_ key: String) -> String { parseDayKey(key).map { dayMonthFormat.string(from: $0) } ?? key }

    @MainActor static func make(_ store: Store, breaks: BreakInfo) -> GlanceData? {
        guard let view = store.view, let season = SeasonData.make(store) else { return nil }
        let today = store.today
        // 2.53: every count below runs on the plan with the sessions that passed in a break left out.
        let counted = LookBack.counted(view.plan, breakDays: breaks.days)
        let weeks = Glance.weeks(counted, view.mapping, weeks: season.weeks.map {
            Glance.WeekIn(number: $0.number, monday: $0.monday, phaseIndex: $0.phaseIndex, isEasy: $0.isEasy, isTest: $0.isTest)
        })
        let n = season.phases.count
        let current = weeks.firstIndex { $0.isNow(today) }

        let phases: [Phase] = season.phases.map { p in
            let own = weeks.filter { $0.phaseIndex == p.index }
            let planned = own.reduce(0) { $0 + $1.planned }, done = own.reduce(0) { $0 + $1.doneAll }
            let hours = own.map { $0.planned / 3600 }
            let range = (hours.min() ?? 0, hours.max() ?? 0)
            let line = "W\(own.first?.number ?? 0)\u{2013}\(own.last?.number ?? 0) \u{00B7} " + dayMonth(p.first) + " \u{2013} " + dayMonth(p.last)
                + String(format: " \u{00B7} %.1f\u{2013}%.1f h", range.0, range.1)
            return Phase(id: p.index, name: SeasonData.shortName(p.name).isEmpty ? "Phase \(p.index + 1)" : SeasonData.shortName(p.name),
                         title: SeasonData.shortName(p.name).isEmpty ? "Phase \(p.index + 1)"
                            : BlockSpan(kind: .base, name: SeasonData.shortName(p.name), about: Phases253.about(p.name), first: "", last: "").title,
                         colour: Theme.phase(p.index, of: n), weeks: p.weeks, line: line, planned: planned, done: done,
                         isNow: current.map { weeks[$0].phaseIndex == p.index } ?? false)
        }

        // The tiles.
        let road = Stats.road(view.visible, today: today, mapping: view.mapping)
        var tiles: [Tile] = []
        if let road {
            let name = SeasonData.raceName(road.raceTitle) ?? (road.isRace ? "Race" : "Last day")
            let days = road.daysToGo
            tiles.append(Tile(id: "race", figure: days >= 0 ? "\(days)" : "\u{2014}",
                              label: days >= 0 ? (road.isRace ? "days to race" : "days to go") : "the race has been",
                              note: name + " \u{00B7} " + Dates.short(road.raceDay)))
            // 2.53 (D5): the same two figures as the race card on Progress (the break left out of planned so far; extras said beside).
            let season = LookBack.season(view.plan, extras: view.extras, mapping: view.mapping, today: today, breakDays: breaks.days)
            tiles.append(Tile(id: "done", figure: Glance.hours(season.planSeconds),
                              label: "done of " + Glance.hours(season.plannedSoFar) + " planned so far",
                              note: season.extraSeconds > 0 ? "+ " + Glance.hours(season.extraSeconds) + " extras that count" : ""))
        }
        let keys = LookBack.keys(view.plan, today: today, breakDays: breaks.days)
        let anyKey = view.plan.contains { $0.isKey }
        tiles.append(Tile(id: "key", figure: anyKey ? "\(keys.done) of \(keys.due)" : "\u{2014}", label: "\u{2605} main sessions",
                          note: !anyKey ? "no \u{2605} in this plan" : keys.missed == 0 ? "none missed" : "\(keys.missed) missed"))
        if let i = current {
            let w = weeks[i]
            let kind = w.isTest ? "test week" : w.isEasy ? "easy week" : w.hasRace ? "race week" : "build week"
            tiles.append(Tile(id: "phase", figure: phases.first { $0.id == w.phaseIndex }?.name ?? "\u{2014}",
                              label: "now \u{00B7} week \(w.number) of \(weeks.count)",
                              // 2.73: what the phase is for stands under its short name.
                              note: [season.phases.first { $0.index == w.phaseIndex }.map { Phases253.about($0.name) } ?? "", kind]
                                  .filter { !$0.isEmpty }.joined(separator: " \u{00B7} ")))
        } else {
            tiles.append(Tile(id: "phase", figure: "\u{2014}", label: "now", note: today < (weeks.first?.monday ?? "") ? "the plan has not started" : "after the plan"))
        }
        let built = Glance.built(view.plan, weeks: weeks)
        tiles.append(Tile(id: "season", figure: Glance.hours(weeks.reduce(0) { $0 + $1.planned }), label: "whole season",
                          note: built.loadHours.map { String(format: "about %.1f h in a load week", $0) } ?? ""))
        let ex = Glance.extras(store.extras, from: view.visible.first?.dayKey ?? today, to: today)
        tiles.append(Tile(id: "extras", figure: "\(ex.count)", label: "extras \u{00B7} " + Glance.hours(ex.seconds),
                          note: "\(ex.training) count as training"))

        // The race.
        var race = Race()
        if let road, road.isRace {
            race.title = SeasonData.raceName(road.raceTitle) ?? "The race"
            race.day = Dates.long(road.raceDay) + " " + String(road.raceDay.prefix(4))
            if let d = RaceKind.distances(fromTitle: road.raceTitle) {
                race.legs = [(d[.swim] ?? "") + " swim", (d[.bike] ?? "") + " bike", (d[.run] ?? "") + " run"]
                let c = RaceCourse.forRace(title: road.raceTitle)
                if c != RaceCourse.flatDefault {
                    race.course = "Bike about \(Int(c.bikeClimbM)) m of climbing \u{00B7} run about \(Int(c.runClimbM)) m \u{00B7} July afternoons about \(Int(c.julyTempC)) \u{00B0}C"
                }
            }
        }
        race.sims = view.plan.filter { Glance.isSim($0) && $0.discipline.id != "rest" }
            .map { w in
                let week = weeks.first { $0.monday == Glance.weekStart(w.dayKey) }?.number
                return w.title.bikeWords + " \u{00B7} " + Dates.short(w.dayKey) + (week.map { " \u{00B7} week \($0)" } ?? "")
            }
        // One line per day: a brick split into two sessions names its day once.
        var seen = Set<String>()
        race.sims = race.sims.filter { seen.insert(String($0.split(separator: "\u{00B7}").dropFirst().first ?? "")).inserted }

        var builtRows: [(String, String)] = []
        if let r = built.restDay { builtRows.append(("Rest day", r)) }
        if let s = built.swims { builtRows.append(("Swims", s)) }
        if let s = built.strength { builtRows.append(("Strength", s)) }
        if let r = built.rhythm { builtRows.append(("Rhythm", r)) }
        if let h = built.loadHours { builtRows.append(("Load week", String(format: "about %.1f h", h))) }
        if let h = built.topHours { builtRows.append(("Biggest week", String(format: "%.1f h", h))) }
        builtRows.append(("Phases", "\(n)"))

        let tests = weeks.filter(\.isTest).map { TestWeek(number: $0.number, past: $0.monday <= today) }

        let away = Set(weeks.map(\.monday).filter { LookBack.isBreakWeek($0, breakDays: breaks.days) })
        let names = away.isEmpty ? nil : (weeks.first.flatMap { breaks.names(from: $0.monday, to: today) })

        // The chart in words: this week as Today's week line counts it (planned left out when the week holds break days), and this month's hours done.
        let monday = PlanView.weekStart(today), month = PlanOverview.month(of: today)
        let week = WeekSoFar.line(plan: view.plan, mapping: view.mapping, today: today)
        let weekHasBreak = (0..<7).contains { breaks.days.contains(PlanView.addDays(monday, $0)) }
        let monthDone = PlanOverview.hours(view.plan, view.mapping, from: PlanOverview.firstDay(month), to: PlanOverview.lastDay(month)).done
        var line = ""
        if week.planned > 0 || week.done > 0 {
            line = "This week " + LookBack.time(week.done) + (weekHasBreak || week.planned <= 0 ? "" : " of " + LookBack.time(week.planned))
                + " \u{00B7} " + ProgressNav.monthName(month) + " " + LookBack.time(monthDone)
        }

        return GlanceData(today: today, weeks: weeks, phases: phases, phaseCount: n, tiles: tiles, race: race,
                          builtRows: builtRows, tests: tests, rules: Glance.rules(restDay: built.restDay),
                          built: LookBack.built(view.plan, extras: view.extras, mapping: view.mapping, today: today, breakDays: breaks.days),
                          awayWeeks: away, breakNames: names, weekLine: line)
    }
}
