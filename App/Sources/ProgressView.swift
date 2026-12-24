import SwiftUI
import Charts
import WorkoutCore

/*
 * The Progress screen: the web app's, card for card — the road to the race,
 * is it working, twelve weeks, then what was kept.
 * Every figure comes from Stats, which tools/stats-parity.py checks against
 * the web app's AmsSync.stats() on the same workbooks.
 *
 * 2.50 (his picks T3 and T12): At a glance is part of this page. It starts with the season's hours, week by
 * week (GlanceChart); the season's other parts stand further down (SeasonParts). What both pages said is said
 * once. A part with nothing to show yet is left out, and one closing line at the foot counts those.
 *
 * 2.53 (his picks "Totals that only grow", "What you built", "A named break, not counted"): the page starts
 * with What you built. No per cent, no row of sessions, nothing red for a session not done. Every count comes
 * from Core's LookBack with the break days left out (ProgressFacts below); a break is drawn grey and named.
 * The cards Consistency ("in a row") and Which sport you do least (a per cent per sport) are gone.
 */
/* Every figure the page counts, worked out once each time it is drawn. */
struct ProgressFacts {
    let soFar: LookBack.SoFar
    let built: LookBack.Built
    let season: LookBack.Season
    let trends: [Stats.Trend]
    let twelve: LookBack.Twelve

    @MainActor static func make(_ store: Store, mapping: Mapping, breaks: BreakInfo) -> ProgressFacts {
        let plan = store.displayed, extras = store.allExtras, today = store.today
        return ProgressFacts(
            soFar: LookBack.soFar(plan, today: today, breakDays: breaks.days),
            built: LookBack.built(plan, extras: extras, mapping: mapping, today: today, breakDays: breaks.days),
            season: LookBack.season(plan, extras: extras, mapping: mapping, today: today, breakDays: breaks.days),
            trends: LookBack.trends(plan, mapping, breakDays: breaks.days),
            twelve: LookBack.twelve(plan, mapping, today: today, breakDays: breaks.days))
    }
}

struct ProgressView: View {
    @EnvironmentObject var store: Store
    /* The morning answers and the workouts Health holds, for the Load card. */
    @ObservedObject private var diary = Diary.shared
    /* 2.50 (T12): what Garmin has answered decides whether two cards have something to show, so the page watches it. */
    @ObservedObject private var zoneReader = GarminActivityReader.shared
    @ObservedObject private var pulseReader = SamePulseReader.shared

    /* DEBUG picture switch AMSWS_FORCE_TWO: the two-column layout on a window that is a little too narrow (an iPad held upright). */
    private static var forceTwo: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_FORCE_TWO"] != nil
        #else
        return false
        #endif
    }

    /* 2.20: the navigation at the top — which part is on screen, and whether the tiles have scrolled away. */
    @State private var active: ProgressNav.Part?
    @State private var chipsShown = false
    /* 2.47: the "Your way back" row, after a way back after illness ended. */
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @State private var showingWayBack: Bool = {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_LADDER_SUMMARY"] == "1"
        #else
        return false
        #endif
    }()

    private func wayBackRow(_ all: [ReturnLadder.Summary]) -> some View {
        let sum = all[0]
        return Button { showingWayBack = true } label: {
            HStack(spacing: 10) {
                Glyph(name: "icon-plan", size: 22).foregroundStyle(Theme.today)
                VStack(alignment: .leading, spacing: 1) {
                    Text(all.count > 1 ? "Your ways back \u{00B7} \(all.count)" : "Your way back")
                        .font(.subheadline.weight(.bold)).foregroundStyle(Theme.text)
                    Text("After illness \u{00B7} \(all.count > 1 ? "last " : "")back on \(ReturnLadder.dayWords(sum.backOn))")
                        .font(.footnote).foregroundStyle(Theme.secondary)
                }
                Spacer(minLength: 0)
                Text(all.count > 1 ? "See all \u{203A}" : "See how it went \u{203A}").font(.footnote.weight(.semibold)).foregroundStyle(Theme.today)
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.today.opacity(0.12)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("progress-wayback")
        .sheet(isPresented: $showingWayBack) {
            Group {
                if all.count > 1 { WayBackHistoryPage(all: all) } else { WayBackSummaryPage(summary: sum) }
            }
            .presentationDetents([.height(640), .large]).presentationBackground(Theme.bg)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { reader in
            GeometryReader { geo in
            // A wide window (iPad on its side, the Mac) lays the cards in two columns.
            let two = geo.size.width >= 860 || Self.forceTwo
            ZStack(alignment: .top) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Progress").font(.largeTitle.weight(.bold)).foregroundStyle(Theme.text).padding(.top, 12)
                        .accessibilityIdentifier("progress-title")
                        .modifier(KeyAtTrailing253(page: .progress, tint: Theme.progress))   // 2.53 lane find: the "Key" button (KeySheet253.swift)
                    let breaks = BreakInfo.now(store)
                    let progress = store.progress
                    let facts = progress == nil ? nil : store.mapping.map { ProgressFacts.make(store, mapping: $0, breaks: breaks) }
                    // 2.53: What you built is the first card: sessions, hours and kilometres since the plan began.
                    if let facts { BuiltCard(built: facts.built) }
                    // 2.53 review (8, 12): the breaks he entered, to see and change, on a page that stays; and one
                    // quiet line while the notes that hold the breaks have not arrived yet.
                    if store.planLivesHere || !breaks.list.isEmpty { BreaksListLink253(tint: Theme.progress) }
                    if let line = BreaksNow.pendingLine {
                        Text(line).font(.footnote).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("progress-breaks-pending")
                    }
                    // 2.50 (T3): then the season's hours, week by week (it was the At a glance page's chart).
                    let season = progress == nil ? nil : GlanceData.make(store, breaks: breaks)
                    if let season { GlanceChart(data: season, compact: !two) }
                    let backs = IllnessNow.history(keeper)
                    if !backs.isEmpty { wayBackRow(backs) }
                    if let p = progress, let mapping = store.mapping, let facts {
                        let nav = navItems(p, mapping, facts)
                        if !nav.isEmpty {
                            ProgressTiles(items: nav, columns: two ? 4 : 2) { jump($0, reader) }
                                .background {
                                    GeometryReader { g in
                                        Color.clear.preference(key: ProgressTilesBottom.self, value: g.frame(in: .named(ProgressNavSpace.name)).maxY)
                                    }
                                }
                        }
                        if let road = p.road { RoadCard(road: road, today: store.today, season: facts.season, breaks: breaks).progressPart(.race) }
                        // The season's own figures: the race's legs and simulations, three tiles, the phases.
                        if let season {
                            if two && SeasonParts.raceHasMore(season) {
                                HStack(alignment: .top, spacing: 14) {
                                    SeasonParts(data: season, part: .race, wide: true).frame(maxWidth: .infinity, alignment: .topLeading)
                                    SeasonParts(data: season, part: .tiles, wide: true).frame(maxWidth: .infinity, alignment: .topLeading)
                                }
                            } else {
                                SeasonParts(data: season, part: .race, wide: two)
                                SeasonParts(data: season, part: .tiles, wide: two)
                            }
                            // On a wide window the chart above names the phases along its foot.
                            if !two { SeasonParts(data: season, part: .phases) }
                        }
                        if !facts.soFar.any {
                            // 2.50 (T12): the card "Nothing has happened yet" is left out; the closing line counts it.
                            EmptyView()
                        } else if two {
                            HStack(alignment: .top, spacing: 14) {
                                VStack(alignment: .leading, spacing: 14) { fitness(p, facts) }
                                    .frame(maxWidth: .infinity, alignment: .topLeading)
                                VStack(alignment: .leading, spacing: 14) { counts(p, facts, breaks) }
                                    .frame(maxWidth: .infinity, alignment: .topLeading)
                            }
                            .accessibilityElement(children: .contain)
                            .accessibilityIdentifier("progress-two-columns")
                        } else {
                            fitness(p, facts)
                            counts(p, facts, breaks)
                        }
                        SeasonLooksBack253()   // 2.53 (E3, E5, lane season): "Your weeks" and the race results
                        ProgressRound28(wide: two, breaks: breaks).id("round28")
                        // How the plan is built, tests and zones, the rules, where the hours went.
                        if let season { SeasonParts(data: season, part: .reference, wide: two, width: geo.size.width) }
                        if let line = ProgressHidden.line(count: waitingParts(p, facts, season)) {
                            Text(line)
                                .font(.footnote.weight(.semibold)).foregroundStyle(Theme.progress)
                                .accessibilityIdentifier("progress-hidden-parts")
                        }
                        Text(store.planLivesHere
                             ? "Worked out from your sessions each time this screen is opened. Nothing here is stored in the plan, and nothing here changes it."
                             : "Worked out from the sessions in your workbook each time this screen is opened. Nothing here is stored in the plan, and nothing here writes to it — the totals and the chart on your Progress sheet remain the ones Excel keeps.")
                            .font(.caption).foregroundStyle(Theme.secondary)
                    } else {
                        EmptyCard(title: "Nothing loaded", text: "Choose your plan in Settings and this fills itself in.")
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 32)
                .readableWidth(two ? 1280 : 820)
            }
            .coordinateSpace(name: ProgressNavSpace.name)
            .onPreferenceChange(ProgressPartTops.self) { tops in
                // The reading line: a third of the way down the page (never above where a jump lands a card, 64).
                let now = ProgressNav.active(tops: tops.mapValues { Double($0) }, line: max(72, Double(geo.size.height) / 3))
                if now != active { active = now }
            }
            .onPreferenceChange(ProgressTilesBottom.self) { bottom in
                let show = bottom < 4
                if show != chipsShown { withAnimation(.easeOut(duration: 0.18)) { chipsShown = show } }
            }
            if chipsShown, let p = store.progress, let mapping = store.mapping {
                let facts = ProgressFacts.make(store, mapping: mapping, breaks: BreakInfo.now(store))
                ProgressChips(parts: navItems(p, mapping, facts).map(\.part), active: active, width: two ? 1280 : 820) { jump($0, reader) }
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            }
            }
            .background(Theme.bg.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .task { await diary.readHealth(today: store.today) }
            // 2.20: the zones are asked for by the page, not by their card (which only asked once it was showing).
            .task { await GarminActivityReader.shared.loadZones(today: store.today) }
            // 2.50 (T12): asked for by the page, so the Fitter card can appear by itself once there is enough for it.
            .task { await pulseReader.readIfDue(today: store.today) }
            #if DEBUG
            // AMSWS_SCROLL=load opens Progress at the Load card, for a picture.
            .task {
                guard let target = ProcessInfo.processInfo.environment["AMSWS_SCROLL"] else { return }
                try? await Task.sleep(nanoseconds: 900_000_000)
                reader.scrollTo(target, anchor: .top)
            }
            #endif
            }
        }
    }

    private func jump(_ part: ProgressNav.Part, _ reader: ScrollViewProxy) {
        withAnimation(.easeInOut(duration: 0.35)) { reader.scrollTo(part.anchor, anchor: .top) }
    }

    /* The tiles, in order, with their live figures: only the parts whose card is on the page. */
    private func navItems(_ p: Store.Progress, _ mapping: Mapping, _ facts: ProgressFacts) -> [(part: ProgressNav.Part, figure: String)] {
        var out: [(part: ProgressNav.Part, figure: String)] = []
        if let road = p.road { out.append((.race, ProgressNav.raceFigure(daysToGo: road.daysToGo, weeksToGo: road.weeksToGo))) }
        guard facts.soFar.any else { return out }
        if fitnessShown(p, facts) {
            // Before the fitness figure exists (14 days), the tile carries the first sport's answer as one word, as its card does (2.53: no per cent).
            let word = facts.trends.first(where: \.enough).map { LookBack.trendWord($0.verdict) }
            out.append((.fitness, p.form.count >= 14 ? String(Int((p.form.last?.fitness ?? 0).rounded())) : (word ?? "\u{2014}")))
        }
        if let board = LoadBoard.make(store: store, diary: diary) {
            // 2.53 (D5): "Load" is one figure — minutes × how hard, this week — the same number as on the Load card
            // (the tile used to show this week's hours under the same word).
            out.append((.load, LoadCard.figure(board.thisWeek)))
        }
        if zonesShown, !zonesWaiting {
            let z2 = GarminActivityReader.shared.zonesShown.map { "Z2 " + hoursShort($0.thisWeek[1]) }
            out.append((.zones, z2 ?? "—"))
        }
        let month = Routes31.monthKey(ofDay: store.today)
        let routes = GarminKey.isSaved ? RoutesReader.shared.byMonth[month]?.count : nil
        out.append((.routes, routes.map { "\($0) in \(ProgressNav.monthShort(month))" } ?? "Map"))
        // 2.53 (D5): Done is one number here, on the So far card and on the Sessions list (it read "96 of 130").
        out.append((.kept, "\(facts.soFar.doneAll)"))
        let plan = store.displayed
        let bests = PersonalBests.all(plan, mapping, today: store.today).count
        if bests > 0 { out.append((.bests, String(bests))) }
        if let shown = MonthReviewCard.shownMonth(plan, extras: store.allExtras, mapping: mapping, today: store.today, breakDays: BreakInfo.now(store).days) {
            out.append((.month, ProgressNav.monthName(shown)))
        }
        return out
    }

    private func fitnessShown(_ p: Store.Progress, _ facts: ProgressFacts) -> Bool { facts.trends.contains(where: \.enough) || p.form.count >= 14 }

    // MARK: 2.50 (T12) — parts with nothing to show yet

    /* Garmin has answered and holds no time in zones this week: the card would only say so. */
    private var zonesWaiting: Bool {
        zonesShown && zoneReader.zonesShown == nil && zoneReader.zones != nil && !zoneReader.zonesReading && !zoneReader.zonesFailed
    }

    /* How many parts are left out because nothing is logged for them yet; the closing line says it. */
    private func waitingParts(_ p: Store.Progress, _ facts: ProgressFacts, _ season: GlanceData?) -> Int {
        let any = facts.soFar.any
        return ProgressHidden.count([
            !any,                                                                   // what was done and kept ("Nothing has happened yet")
            !facts.trends.isEmpty && !facts.trends.contains(where: \.enough),       // Is it working? ("Not enough logged yet")
            p.form.count < 14,                                                      // Fitness and freshness ("Not yet")
            facts.twelve.weeks.count < 3,                                           // Twelve weeks
            any && zonesWaiting,                                                    // Time in zones ("No time in zones yet this week")
            any && FitterCard.waiting(store: store),                                // Fitter at the same pulse ("Not enough steady runs or rides")
            season.map(SeasonParts.sportsWaiting) ?? false,                         // Where the hours went ("Nothing done yet")
            season.map { SeasonParts.zonesWaiting($0, store) } ?? false             // Tests and zones ("No zones yet")
        ])
    }

    private var zonesShown: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_ZONES_CARD"] != nil { return true }
        #endif
        return GarminKey.isSaved
    }

    /* How the training is working: pace per heartbeat, fitness and freshness, load. */
    @ViewBuilder private func fitness(_ p: Store.Progress, _ facts: ProgressFacts) -> some View {
        if fitnessShown(p, facts) {
            VStack(alignment: .leading, spacing: 14) {
                TrendsCard(trends: facts.trends)
                FormCard(form: p.form, today: store.today)
            }
            .progressPart(.fitness)
        }
        // Beside the fitness card, never on Today: minutes
        // times how hard, for everything he did.
        if let board = LoadBoard.make(store: store, diary: diary) { LoadCard(board: board).id("load").progressPart(.load) }
        if zonesShown, !zonesWaiting { ZonesWeekCard().progressPart(.zones) }
        RoutesCard().id("routes").progressPart(.routes)
        ScoreProgressCards(showFitter: !FitterCard.waiting(store: store))
    }

    /* What was done: the weeks and the totals. */
    @ViewBuilder private func counts(_ p: Store.Progress, _ facts: ProgressFacts, _ breaks: BreakInfo) -> some View {
        WeeksCard(twelve: facts.twelve, breaks: breaks)
        // 2.50 (T3): "Where the hours went" stands once, with the season's parts at the foot (it was here for twelve weeks and on At a glance for the season).
        let gone = facts.soFar.planned + facts.soFar.doneInBreak + facts.soFar.passedInBreak
        if gone < 12 {
            Note(title: "Too early to read much into this.",
                 text: "\(gone) session\(gone == 1 ? " has" : "s have") gone by. The figures below are real, but a fortnight of training is a fortnight — the patterns need more weeks to show.")
        }
        SoFarCard(s: facts.soFar, breaks: breaks).progressPart(.kept)
        // 2.53: Consistency ("0 in a row", "of those answered") and Which sport you do least (a per cent per sport) are gone:
        // sessions, hours and kilometres per sport stand under Where the hours went, and What you built at the top.
        MovesCard(s: p.summary)
        NigglesCard()
    }
}

// MARK: - pieces

private func hoursShort(_ seconds: Double) -> String {
    // The one way the app writes a length of time: "66h 08m", "45m".
    seconds < 60 ? "0m" : formatDuration((seconds / 60).rounded() * 60)
}

private func paceText(_ sport: String, _ kmh: Double) -> String {
    guard kmh > 0 else { return "—" }
    if sport == "bike" { return jsNumberString((kmh * 10).rounded() / 10) + " km/h" }
    let perKm = 3600 / kmh
    let per = sport == "swim" ? perKm / 10 : perKm
    var minutes = Int(per / 60)
    var seconds = Int((per - Double(minutes) * 60).rounded())
    if seconds == 60 { minutes += 1; seconds = 0 }
    return "\(minutes):" + String(format: "%02d", seconds) + (sport == "swim" ? " /100m" : " /km")
}

struct StatCard<Content: View>: View {
    let title: String
    var lede: String = ""
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline).foregroundStyle(Theme.text)
            if !lede.isEmpty { Text(lede).font(.subheadline).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true) }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
    }
}

struct Figure: View {
    let value: String
    let label: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            // One line, always: 327h 23m used to fold onto a second line while
            // the figures beside it stayed on one, and the row read as a mess
            // (his picture, 2 October 2026).
            Text(value).font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(Theme.text)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.caption).foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Note: View {
    let title: String
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
            Text(text).font(.footnote).foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface2))
    }
}

struct EmptyCard: View {
    let title: String
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline).foregroundStyle(Theme.text)
            Text(text).font(.subheadline).foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
    }
}

// MARK: - the road to the race

struct RoadCard: View {
    let road: Stats.Road
    let today: String
    /* 2.53: the figures under the bar, counted once in Core with the break left out and the extras said. */
    let season: LookBack.Season
    let breaks: BreakInfo
    /* The race's own words are one tap away: a flag, not four lines of text. */
    @State private var raceOpen = false

    private var clock: (number: String, unit: String) {
        if road.daysToGo < 0 { return ("—", "the race has been") }
        if road.daysToGo == 0 { return ("Today", road.isRace ? "race day" : "the last day") }
        if road.daysToGo <= 21 { return (String(road.daysToGo), road.daysToGo == 1 ? "day to go" : "days to go") }
        return (String(road.weeksToGo), "weeks to go")
    }

    private func hours(_ s: Double) -> String { s >= 60 ? formatDuration(s) : "0m" }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(clock.number).font(.system(size: 44, weight: .bold, design: .rounded)).foregroundStyle(Theme.progress)
                    Text(clock.unit).font(.headline).foregroundStyle(Theme.secondary)
                }
                Spacer(minLength: 8)
                Button { withAnimation(.easeInOut(duration: 0.15)) { raceOpen.toggle() } } label: {
                    HStack(spacing: 5) {
                        ZStack {
                            Circle().fill(Theme.progress.opacity(raceOpen ? 0.3 : 0.16))
                            Glyph(name: "icon-race", size: 20).foregroundStyle(Theme.progress)
                        }
                        .frame(width: 38, height: 38)
                        Text("The race").font(.caption.weight(.semibold)).foregroundStyle(Theme.progress)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("race-what")
                .accessibilityLabel(raceOpen ? "Hide what the race is" : "What the race is")
            }
            if raceOpen {
                Text(road.raceTitle).font(.subheadline).foregroundStyle(Theme.text)
                    .accessibilityIdentifier("race-title")
                if road.isRace {
                    RaceSheetLink { Text("Open your race page \u{203A}").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.plan) }
                        .accessibilityIdentifier("race-page-link")
                }
            }
            Text(Dates.long(road.raceDay) + (parseDayKey(road.raceDay).map { " " + String(utc.component(.year, from: $0)) } ?? ""))
                .font(.subheadline).foregroundStyle(Theme.secondary)

            if !road.phases.isEmpty {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        // Each phase as wide as the days it covers: the plan's own shape.
                        let blocks = Stats.phaseBlocks(road)
                        HStack(spacing: 0) {
                            // Widths come from Stats.phaseBlocks, which cuts the
                            // road off at the race — see the note there.
                            ForEach(Array(blocks.enumerated()), id: \.element.id) { i, block in
                                let phase = road.phases[block.index]
                                let startX = blocks.prefix(i).reduce(0) { $0 + $1.width } * geo.size.width
                                let isNow = today >= phase.from && today <= phase.to
                                let done = today > phase.to
                                let width = geo.size.width * block.width
                                Rectangle()
                                    .fill(Theme.phase(block.index, of: road.phases.count)
                                        .opacity(isNow ? 1 : (done ? 0.75 : 0.55)))
                                    .overlay {
                                        // How many sessions the phase holds, small,
                                        // inside its own block — his ask of 2 October
                                        // 2026. Theme.text is dark on the pale blocks
                                        // of daylight and white on the night ones.
                                        //
                                        // Today's line crosses one block, and it drew
                                        // straight through that block's number. The
                                        // number sits in the roomier of the two sides
                                        // of the line instead. A block too narrow for
                                        // it shows none: half a number is worse.
                                        let lineX = geo.size.width * road.through - startX
                                        let split = (road.started && lineX > 0 && lineX < width)
                                        let room = split ? max(lineX, width - lineX) : width
                                        let nudge = !split ? 0 : (lineX >= width - lineX
                                                                  ? lineX / 2 - width / 2
                                                                  : lineX + (width - lineX) / 2 - width / 2)
                                        if phase.sessions > 0, room >= 17 {
                                            Text("\(phase.sessions)")
                                                .font(.system(size: 9, weight: .semibold).monospacedDigit())
                                                .foregroundStyle(Theme.text)
                                                .lineLimit(1)
                                                .offset(x: nudge)
                                        }
                                    }
                                    .overlay(alignment: .trailing) { Rectangle().fill(Theme.surface).frame(width: 1.5) }
                                    .frame(width: width)
                            }
                        }
                        .frame(width: geo.size.width, alignment: .leading)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        if road.started && road.through <= 1 {
                            Rectangle().fill(Theme.today).frame(width: 2, height: 22)
                                .offset(x: geo.size.width * road.through - 1)
                        }
                    }
                }
                .frame(height: 18)
                if let now = road.phases.first(where: { today >= $0.from && today <= $0.to }) {
                    Text("You are in ").font(.subheadline).foregroundStyle(Theme.secondary)
                    + Text(now.name).font(.subheadline.weight(.bold)).foregroundStyle(Theme.text)
                    if now.sessions > 0 {
                        Text("\(now.done) of its \(now.sessions) sessions done")
                            .font(.caption).foregroundStyle(Theme.secondary)
                            .accessibilityIdentifier("phase-now-done")
                    }
                }
                // The whole build, named, behind the same flag as the race (his
                // pick, 2026-10-01): a bar of colours explains itself once, and
                // after that it is only in the way.
                if raceOpen {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Each block is a phase, as wide as it is long, and the figure after its weeks is how many sessions it holds. The line is today. The bar ends at the race, so anything after it has no block.")
                            .font(.caption).foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        ForEach(Array(road.phases.enumerated()), id: \.element.id) { i, phase in
                            let isNow = today >= phase.from && today <= phase.to
                            let weeks = max(1, (Stats.daysBetween(phase.from, phase.to) + 1) / 7)
                            let after = phase.from > road.raceDay
                            HStack(spacing: 8) {
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(Theme.phase(i, of: road.phases.count)
                                        .opacity(isNow ? 1 : (today > phase.to ? 0.75 : 0.55)))
                                    .frame(width: 16, height: 11)
                                Text(phase.name)
                                    .font(.caption.weight(isNow ? .bold : .regular))
                                    .foregroundStyle(isNow ? Theme.text : Theme.secondary)
                                Spacer(minLength: 0)
                                Text(after ? "after the race"
                                           : "\(weeks) week\(weeks == 1 ? "" : "s") · \(phase.sessions)")
                                    .font(.caption).foregroundStyle(Theme.secondary)
                                    .lineLimit(1)
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("phase-row")
                        }
                    }
                    .padding(.top, 2)
                }
            }

            // Three equal columns. Giving the two times a higher layout
            // priority starved the count to nothing and left a hole where it
            // had been; a third of the row each, with the figure shrinking to
            // stay on one line, is enough.
            HStack(alignment: .top, spacing: 10) {
                Figure(value: "\(season.done)", label: "sessions done, of \(season.sessions) in the plan")
                Figure(value: hours(season.planSeconds), label: "done of \(hours(season.plannedSoFar)) planned so far")
                Figure(value: hours(season.plannedAll), label: "the whole build")
            }
            // 2.53 (D5): the extras that count as training are part of what he did, so the total says them.
            // (The red line "… earlier sessions have no mark, and count as missed" is gone: So far says it, in grey.)
            if season.extraSeconds > 0 {
                Text(LookBack.trainingWords(season))
                    .font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("road-training")
            }
            if breaks.any, let names = breaks.allNames {
                BreakKeyLine(names: names, words: "left out of planned so far", id: "road-break")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
    }
}

// MARK: - is it working

struct TrendsCard: View {
    let trends: [Stats.Trend]
    private static let label = ["swim": "Swims", "bike": "Rides", "run": "Runs"]

    /*
     * 2.53 (D5): like against like. Only easy sessions are compared (his effort 1–5, or a plan that asked for
     * easy), six or more in each half, never an indoor ride, never a day in a break; the card names the dates
     * it compares. No per cent and no red arrow: the two paces and pulses are the figures, one calm word says
     * which way.
     */
    var body: some View {
        if trends.isEmpty { EmptyView() } else {
            let shown = trends.filter(\.enough)
            let waiting = trends.filter { !$0.enough }
            if shown.isEmpty {
                // 2.50 (T12): nothing to answer yet (it said "Not enough logged yet…"): left out, counted in the page's closing line.
                EmptyView()
            } else {
                StatCard(title: "Is it working?",
                         lede: "How far you travel per heartbeat on easy sessions, earlier against lately. Faster at the same pulse moves it; so does the same speed at a lower pulse.") {
                    ForEach(shown) { t in
                        if let then = t.then, let now = t.now {
                            let name = Self.label[t.sport] ?? t.sport
                            VStack(alignment: .leading, spacing: 6) {
                                Text(name).font(.subheadline.weight(.bold)).foregroundStyle(Theme.sportInk(t.sport))
                                HStack(spacing: 12) {
                                    half("earlier", paceText(t.sport, then.speed), then.hr)
                                    Text(t.verdict == "better" ? "↑" : (t.verdict == "down" ? "↓" : "→"))
                                        .font(.title.weight(.bold))
                                        .foregroundStyle(t.verdict == "better" ? Theme.progress : Theme.secondary)
                                        .accessibilityHidden(true)
                                    half("lately", paceText(t.sport, now.speed), now.hr)
                                }
                                Text(LookBack.trendWord(t.verdict) + ". " + verdictText(t.verdict))
                                    .font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityIdentifier("trend-word-\(t.sport)")
                                Text("\(then.sessions) easy \(name.lowercased()) from \(Breaks253.span(from: then.from, to: then.to)) against \(now.sessions) from \(Breaks253.span(from: now.from, to: now.to)).")
                                    .font(.caption).foregroundStyle(Theme.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityIdentifier("trend-dates-\(t.sport)")
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    let still = waiting.filter { $0.have > 0 }.map { (Self.label[$0.sport] ?? $0.sport).lowercased() + " (\($0.have) of \($0.need))" }
                    if !still.isEmpty {
                        Text("Not enough yet for " + still.joined(separator: ", ") + ".").font(.caption).foregroundStyle(Theme.secondary)
                    }
                    Text("Only easy sessions with a distance, a time and an average pulse are compared, \(LookBack.trendPerHalf) or more on each side. Rides on a trainer and rides slower than \(Int(LookBack.slowestRoadRide)) km/h are left out: there the kilometres say nothing. Days in a break are left out. Pulse answers to heat, sleep, coffee and stress as well as to training, so read this over months, not weeks.")
                        .font(.caption).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func verdictText(_ v: String) -> String {
        switch v {
        case "better": return "You cover more ground for the same heartbeats."
        case "down": return "Heat, tiredness and hills all do this. One stretch says little."
        default: return "Speed and pulse are holding."
        }
    }

    private func half(_ when: String, _ pace: String, _ hr: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(when).font(.caption).foregroundStyle(Theme.secondary)
            Text(pace).font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(Theme.text)
            Text("at \(Int(hr.rounded())) bpm").font(.caption).foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - fitness and freshness

/*
 * The two curves every training platform draws, from his own sessions.
 *
 * Hours alone cannot tell an easy week from a hard one, so each session is
 * first turned into what it cost (Effort.cost, where an hour at threshold is
 * 100). Six weeks of those costs is fitness, the last week is fatigue, and
 * what is left of one after the other is how fresh he is.
 */
struct FormCard: View {
    let form: [Effort.Form]
    let today: String

    var body: some View {
        if form.count < 14 { EmptyView() } else {
            let now = form.last!
            let last12 = Array(form.suffix(84))
            StatCard(title: "Fitness and freshness",
                     lede: "Each session costs something — an hour at your threshold heart rate counts 100 points, and an easy hour far fewer. Six weeks of points is fitness; the last week is fatigue; fitness minus fatigue is freshness. These are the app\u{2019}s own figures: Body \u{203A} Fitness shows Garmin\u{2019}s fitness age and VO2 max, which are counted differently.") {
                HStack(alignment: .top, spacing: 10) {
                    Figure(value: "\(Int(now.fitness.rounded()))", label: "fitness")
                    Figure(value: "\(Int(now.fatigue.rounded()))", label: "fatigue of the last week")
                    Figure(value: signed(now.freshness), label: "freshness: " + Effort.standing(freshness: now.freshness).lowercased())
                }
                Chart {
                    ForEach(last12) { f in
                        if let d = parseDayKey(f.day) {
                            AreaMark(x: .value("Day", d), y: .value("Fitness", f.fitness))
                                .foregroundStyle(Theme.progress.opacity(0.18))
                            LineMark(x: .value("Day", d), y: .value("Fitness", f.fitness))
                                .foregroundStyle(Theme.progress)
                                .lineStyle(StrokeStyle(lineWidth: 2))
                            LineMark(x: .value("Day", d), y: .value("Fatigue", f.fatigue),
                                     series: .value("Line", "fatigue"))
                                .foregroundStyle(Theme.secondary)
                                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                        }
                    }
                }
                .chartYAxis { AxisMarks(position: .leading) { v in
                    AxisValueLabel { if let n = v.as(Double.self) { Text("\(Int(n))").font(.caption2) } }
                } }
                // Four dates, evenly spaced and ending on today — by month it
                // printed one label, adrift in the middle of the chart.
                .chartXAxis {
                    AxisMarks(values: marks(last12)) { v in
                        AxisValueLabel {
                            if let d = v.as(Date.self) {
                                Text(Dates.formatter("dMMM").string(from: d)).font(.caption2).fixedSize()
                            }
                        }
                    }
                }
                .frame(height: 150)
                .padding(.trailing, 26)
                .accessibilityIdentifier("form-chart")
                HStack(spacing: 14) {
                    key(Theme.progress, "fitness")
                    key(Theme.secondary, "fatigue", dashed: true)
                }
                Text("Under zero means you are carrying fatigue, which is where the work gets done; over zero is rested. Worked out from your heart rate where it was logged, your effort where it was not, and the zone the plan asked for failing both. Heart rate reads low in water, so a swim costs modestly.")
                    .font(.caption).foregroundStyle(Theme.secondary)
            }
        }
    }

    /* Four days across the stretch, the last of them today. */
    private func marks(_ days: [Effort.Form]) -> [Date] {
        guard days.count > 1 else { return days.compactMap { parseDayKey($0.day) } }
        let step = max(1, (days.count - 1) / 3)
        return stride(from: days.count - 1, through: 0, by: -step).compactMap { parseDayKey(days[$0].day) }
    }

    private func signed(_ n: Double) -> String {
        let v = Int(n.rounded())
        return v > 0 ? "+\(v)" : "\(v)"
    }

    private func key(_ colour: Color, _ word: String, dashed: Bool = false) -> some View {
        HStack(spacing: 6) {
            Rectangle().fill(colour).frame(width: 16, height: dashed ? 1.5 : 2)
                .opacity(dashed ? 0.9 : 1)
            Text(word).font(.caption).foregroundStyle(Theme.secondary)
        }
    }
}

// MARK: - twelve weeks

struct WeeksCard: View {
    let twelve: LookBack.Twelve
    let breaks: BreakInfo

    /*
     * 2.53: no per cent ("… asked for — 71%"). The card says the hours done; a break week is a grey column with
     * no plan line across it, and the break is named under the chart.
     */
    var body: some View {
        let weeks = twelve.weeks
        if weeks.count < 3 { EmptyView() } else {
            // About five labels, however many weeks there are, counted back from
            // the last so the gaps are even and the newest week is always named.
            // Every third regardless left three columns sharing one label, and
            // taken forwards the last two landed side by side (2 October 2026).
            let step = max(1, Int((Double(weeks.count) / 5).rounded(.up)))
            let labelled = Set(stride(from: weeks.count - 1, through: 0, by: -step).map { weeks[$0].start })
            let away = twelve.away
            StatCard(title: "Twelve weeks",
                     lede: "\(hoursShort(twelve.actual)) done over the last twelve finished weeks."
                        + (away > 0 ? " \(away) of them \(away == 1 ? "was a break week" : "were break weeks")." : "")) {
                Chart {
                    // Only the weeks that hold something. Nine empty columns from
                    // before the plan began pushed his three real ones into the
                    // corner and put labels under nothing at all.
                    ForEach(weeks) { w in
                        BarMark(x: .value("Week", w.start), y: .value("Hours", max(w.actual, w.away ? 600 : 0) / 3600),
                                width: .ratio(0.6))
                            .foregroundStyle(w.away ? BreakLook.fill : (w.start == weeks.last?.start ? Theme.progress : Theme.progress.opacity(0.55)))
                            .cornerRadius(3)
                        if w.planned > 0 {
                            // As wide as its own column and no wider: the line
                            // used to run the whole band and touch its neighbour.
                            RectangleMark(x: .value("Week", w.start), y: .value("Planned", w.planned / 3600),
                                          width: .ratio(0.68), height: 2)
                                .foregroundStyle(Theme.text)
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: weeks.map(\.start).filter { labelled.contains($0) }) { value in
                        AxisValueLabel {
                            if let s = value.as(String.self), let d = parseDayKey(s) {
                                Text(Dates.formatter("dMMM").string(from: d))
                                    .font(.caption2).fixedSize()
                            }
                        }
                    }
                }
                .chartYAxis { AxisMarks(position: .leading) { v in AxisValueLabel { if let h = v.as(Double.self) { Text("\(Int(h))h").font(.caption2) } } } }
                .frame(height: 150)
                // Room for the last date, which used to be clipped to "21…".
                .padding(.trailing, 14)
                .accessibilityIdentifier("twelve-chart")
                if away > 0, let first = weeks.first?.start, let names = breaks.names(from: first, to: breaks.today) {
                    BreakKeyLine(names: names, words: "grey weeks, not counted", id: "twelve-break")
                }
                Text("Each column is a finished week: the hours you did, with a line across it where the plan pointed. This week is still running, so it is not here yet.")
                    .font(.caption).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - what was done

/*
 * 2.53 (D5): Done and Missed are each ONE number in the app (LookBack.done, LookBack.missed) — the same on the
 * Sessions list. A session that passed in a named break is neither: it is named beside them, in grey.
 */
struct SoFarCard: View {
    let s: LookBack.SoFar
    let breaks: BreakInfo
    var body: some View {
        StatCard(title: "So far", lede: "The sessions of your plan, up to today.") {
            HStack(alignment: .top, spacing: 8) {
                Figure(value: "\(s.doneAll)", label: "done")
                    .accessibilityElement(children: .combine).accessibilityIdentifier("sofar-done")
                Figure(value: "\(s.missed)", label: "missed")
                    .accessibilityElement(children: .combine).accessibilityIdentifier("sofar-missed")
                if breaks.any {
                    Figure(value: "\(s.passedInBreak)", label: "passed in a break, not counted")
                        .accessibilityElement(children: .combine).accessibilityIdentifier("sofar-break")
                }
            }
            if breaks.any, let names = breaks.allNames {
                let it = breaks.list.filter { !$0.removed }.count == 1 ? "it" : "them"
                BreakKeyLine(names: names, words: "not counted. Outside \(it), \(s.done) of \(s.planned) planned sessions were done"
                             + (s.doneInBreak > 0 ? "; in \(it), \(s.doneInBreak) \(s.doneInBreak == 1 ? "was" : "were") done all the same and \(s.doneInBreak == 1 ? "counts" : "count")" : "") + ".",
                             id: "sofar-break-line")
            }
            if s.missed > 0 {
                Text("A past session with no mark counts as missed. If you did it, open it and mark it done. If you did not, there is nothing to do: it is gone.")
                    .font(.caption).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/* 2.53: "Missed, or moved" showed a second number under the word missed (only those he marked). The card now says what was moved, and nothing else. */
struct MovesCard: View {
    @EnvironmentObject var store: Store
    let s: Stats.Summary
    var body: some View {
        if s.moved > 0 {
            StatCard(title: "Moved", lede: "\(s.moved) session\(s.moved == 1 ? " was" : "s were") moved to another day rather than lost.") {
                Text(store.planLivesHere
                     ? "Counted from this app's own list of moves" + (s.movesSince.map { " since " + Dates.short.string(from: $0) } ?? "") + ", kept on this device only."
                     : "Moving a session rewrites its date in the workbook, so the sheet keeps no record that it ever moved. This app remembers its own moves" +
                     (s.movesSince.map { " since " + Dates.short.string(from: $0) } ?? "") + ", on this device only. Anything rescheduled in Excel or in the web app is not seen here.")
                    .font(.caption).foregroundStyle(Theme.secondary)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("moves-card")
        }
    }
}
