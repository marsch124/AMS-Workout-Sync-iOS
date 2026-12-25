import SwiftUI
import WorkoutCore

/*
 * 2.53 (E1): "an understanding of what training phase we are in".
 *
 * Today's title is "Today". Under it one row, "Base 2 \u{00B7} Aerobic development \u{00B7} easy week \u{00B7}
 * race in 29 weeks", with the word Phases and a chevron: a tap opens the Phases
 * page \u{2014} the phases of the season in order, where he is, what this phase builds,
 * what comes next and when, and how long until the race. The rules and the words
 * are in Core (`Phases253`); this file reads the plan and draws.
 */

/* What the season lane reads from the plan and from the break state. */
enum SeasonNow253 {
    /* The plan's weeks with their planned time: the book's own, else made from the sessions (as the season bars do). */
    @MainActor static func weeks(_ store: Store) -> [PhaseWeek253] {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_PHASES"] != nil { return inventedWeeks(today: store.today) }
        #endif
        guard let view = store.view else { return [] }
        var seconds: [String: Double] = [:]
        for w in view.plan where w.discipline.id != "rest" {
            seconds[PlanView.weekStart(w.dayKey), default: 0] += Plan.plannedSeconds(w, view.mapping) ?? 0
        }
        var planWeeks = store.book?.weeks ?? []
        if planWeeks.isEmpty {
            // 2.55: one walk through the plan (before: one for every week of it).
            var phases: [String: String] = [:]
            for w in view.plan {
                let monday = PlanView.weekStart(w.dayKey)
                if (phases[monday] ?? "").isEmpty { phases[monday] = w.phase }
            }
            planWeeks = phases.keys.sorted().enumerated().map { i, monday in
                PlanWeek(number: i + 1, monday: monday, phase: phases[monday] ?? "", tag: "")
            }
        }
        return planWeeks.map {
            PhaseWeek253(number: $0.number, monday: $0.monday, phase: $0.phase, isEasy: $0.isEasy, isTest: $0.isTest,
                         plannedSeconds: seconds[$0.monday] ?? 0)
        }
    }

    @MainActor static func raceDay(_ store: Store) -> String? {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_PHASES"] != nil { return PlanView.addDays(PlanView.weekStart(store.today), 20 * 7 + 6) }
        #endif
        return CoachBlocks.raceDay(store)
    }

    @MainActor static func now(_ store: Store) -> PhaseNow253 {
        Phases253.now(weeks: weeks(store), raceDay: raceDay(store), today: store.today)
    }

    /*
     * THE SEAM to lane `back` (read only, nothing is changed here): is a break
     * running? 2.56: sick is a break of kind Ill (`keeper.sick`). When lane `back`'s named breaks (`Breaks253`) are merged, a
     * running Travel or Other break belongs here too: return `.other("away")` or
     * `.other("on a break")` for it.
     */
    @MainActor static func pause(_ keeper: SuggestionKeeper) -> PhasePause253? {
        #if DEBUG
        switch ProcessInfo.processInfo.environment["AMSWS_PHASES"] {
        case "ill": return .ill
        default: break
        }
        #endif
        if keeper.sick != nil { return .ill }
        // Joined at the merge: a named break that runs today (lane back, Breaks253).
        guard let running = Breaks253.breakOn(keeper.today, in: BreaksNow.list, today: keeper.today) else { return nil }
        switch running.kind {
        case .ill: return .ill
        case .travel: return .other("away")
        case .other: return .other("on a break")
        }
    }

    /*
     * THE SEAM to lane `back`, for the Sunday recap: the days of his breaks and
     * what a break was. The days of his breaks (sick days are breaks of kind Ill).
     * When `Breaks253.breakDays` is merged, return its days here (and the break's
     * own word: "ill", "away", or nil for "on a break").
     */
    @MainActor static func breakDays(_ keeper: SuggestionKeeper) -> Set<String> { BreaksNow.days }
    @MainActor static func breakWord(_ keeper: SuggestionKeeper, monday: String) -> String? {
        // Joined at the merge: the word of the named break that touches this week; an illness's rest days stay "ill".
        let sunday = PlanView.addDays(monday, 6)
        let touching = BreaksNow.list.filter { !$0.removed && $0.from <= sunday && $0.lastDay(today: keeper.today) >= monday }
        guard let kind = touching.last?.kind else { return "ill" }
        switch kind {
        case .ill: return "ill"
        case .travel: return "away"
        case .other: return nil
        }
    }

    #if DEBUG
    /* For a picture (AMSWS_PHASES=1 | ill | back): an invented season of 24 weeks, today in week 4 (an easy week) of the second phase. */
    static func inventedWeeks(today: String) -> [PhaseWeek253] {
        let start = PlanView.addDays(PlanView.weekStart(today), -7 * 7)
        let names = [(4, "Base 1 \u{2014} Foundation"), (6, "Base 2 \u{2014} Aerobic Development"), (5, "Build 1 \u{2014} Race Strength"),
                     (4, "Peak \u{2014} Race Pace"), (2, "Taper"), (3, "Post-season")]
        var out: [PhaseWeek253] = []
        for (count, name) in names {
            for i in 0..<count {
                let n = out.count
                let easy = name.hasPrefix("Base") || name.hasPrefix("Build") ? i == 3 : false
                out.append(PhaseWeek253(number: n + 1, monday: PlanView.addDays(start, n * 7), phase: name, isEasy: easy,
                                        isTest: i == 1 && name.hasPrefix("B"),
                                        plannedSeconds: easy ? 4.5 * 3600 : Double(6 + min(n, 12) / 3) * 3600))
            }
        }
        return out
    }
    #endif
}

/*
 * The phase card under Today's title. One hook line in TodayView draws it.
 * 2.54 (his ask, 25 Dec 2026: "the phases link could be more visualised"): a card, not a grey line —
 * the phase in bold, the season as one small bar in the phases' own colours with the dark line for
 * this week (the same bar and the same line as on the Phases page), then the kind of week and the race.
 */
struct PhaseLine253: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @State private var open = false

    var body: some View {
        let now = SeasonNow253.now(store)
        let pause = SeasonNow253.pause(keeper)
        if let line = Phases253.todayLine(now, pause: pause) {
            Button { open = true } label: {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .center, spacing: 8) {
                        // 2.56 (his ask): the heading in one line.
                        Text(Phases253.todayHead(now) ?? line)
                            .font(.subheadline.weight(.bold)).foregroundStyle(Theme.text)
                            .multilineTextAlignment(.leading)
                            .lineLimit(1).minimumScaleFactor(0.75)
                        Spacer(minLength: 4)
                        // 2.56 (his ask): a small filled pill with a white arrow in place of the words "Phases ›".
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(.white)
                            .frame(width: 44, height: 22)
                            .background(Capsule().fill(Theme.seasonFill))
                            .accessibilityHidden(true)
                            .padding(.trailing, -6).padding(.top, -2)
                    }
                    if now.phases.count > 1 { SeasonBar254(now: now) }
                    if Phases253.todayHead(now) != nil, let rest = Phases253.todayRest(now, pause: pause) {
                        Text(rest).font(.footnote).foregroundStyle(Theme.secondary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 14).padding(.top, 8).padding(.bottom, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(line + ". Phases")
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("today-phase-line")
            .accessibilityHint("Opens the phases of your season")
            .sheet(isPresented: $open) { PhasesPage253().environmentObject(store) }
            #if DEBUG
            .task { if ProcessInfo.processInfo.environment["AMSWS_PHASES_OPEN"] != nil { open = true } }
            #endif
        }
    }
}

/* The season as one small bar: each phase as wide as its weeks, in its colour; the dark line stands on this week. */
struct SeasonBar254: View {
    let now: PhaseNow253
    private static let height: CGFloat = 10

    var body: some View {
        let total = max(1, now.phases.reduce(0) { $0 + $1.weeks })
        let place = Phases253.placeInSeason(now)
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                HStack(spacing: 2) {
                    ForEach(now.phases) { p in
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(Theme.phase(p.index, of: max(now.phases.count, 2)))
                            .frame(width: Self.width(full: geo.size.width, bands: now.phases.count, weeks: p.weeks, total: total))
                    }
                }
                .frame(height: Self.height)
                if let place {
                    Capsule().fill(Theme.text).frame(width: 3, height: Self.height + 8)
                        .offset(x: Self.markX(full: geo.size.width, place: place))
                }
            }
            .frame(height: Self.height + 8)
        }
        .frame(height: Self.height + 8)
        .accessibilityHidden(true)
    }

    private static func width(full: CGFloat, bands: Int, weeks: Int, total: Int) -> CGFloat {
        let room: CGFloat = full - CGFloat(bands - 1) * 2
        let share: CGFloat = CGFloat(weeks) / CGFloat(total)
        return max(2, room * share)
    }
    private static func markX(full: CGFloat, place: Double) -> CGFloat {
        let x: CGFloat = full * CGFloat(place) - 1.5
        return min(max(0, x), full - 3)
    }
}

/* The Phases page, over what he was looking at: Done closes it (Escape on the Mac). */
struct PhasesPage253: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @Environment(\.dismiss) private var dismiss
    /* A phase that is not the running one, unfolded to read what it builds. */
    @State private var unfolded: Int?

    var body: some View {
        let now = SeasonNow253.now(store)
        let pause = SeasonNow253.pause(keeper)
        let raceDay = SeasonNow253.raceDay(store)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    head(now, pause, raceDay)
                    if now.phases.isEmpty {
                        Text("Your plan names no phases. When it does, they are listed here.")
                            .font(.body).foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("phases-none")
                    } else {
                        strip(now, raceDay)
                        if let phase = now.phase { thisPhase(phase, now, pause) }
                        next(now)
                        all(now, raceDay)
                    }
                }
                .padding(16).readableWidth(680)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Phases")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("phases-done")
                }
            }
        }
        .tint(Theme.season)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("phases-page")
    }

    private func colour(_ p: PhaseSpan253, _ now: PhaseNow253) -> Color { Theme.phase(p.index, of: max(now.phases.count, 2)) }

    private func fullName(_ p: PhaseSpan253) -> String {
        p.about.isEmpty || p.about.lowercased() == p.short.lowercased() ? p.short : p.short + " \u{00B7} " + p.about
    }

    // MARK: where he is

    private func head(_ now: PhaseNow253, _ pause: PhasePause253?, _ raceDay: String?) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("YOUR SEASON").font(.caption.weight(.bold)).tracking(1).opacity(0.85)
            if let p = now.phase {
                Text(fullName(p)).font(.title2.weight(.bold)).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("phases-now-name")
            } else if let start = now.startsOn {
                Text("Your plan starts " + SystemWords.dayWords(start)).font(.title3.weight(.bold))
            } else {
                Text(now.weekCount > 0 && now.weekNumber == nil ? "Your plan is over" : "Your plan").font(.title3.weight(.bold))
            }
            if let here = Phases253.hereLine(now) {
                Text(here).font(.headline).accessibilityIdentifier("phases-here")
            }
            if now.weekNumber != nil || pause != nil {
                let words = Phases253.weekWords(now.weekKind, pause: pause)
                Text(words.prefix(1).uppercased() + words.dropFirst()).font(.subheadline)
                    .accessibilityIdentifier("phases-week-kind")
            }
            if let race = Phases253.raceWords(daysToRace: now.daysToRace), let raceDay {
                Text(race.prefix(1).uppercased() + race.dropFirst() + " \u{00B7} " + SystemWords.dayWords(raceDay)).font(.subheadline)
                    .accessibilityIdentifier("phases-race-line")
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.season.deepHead))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("phases-head")
    }

    /* The season as one bar: each phase as wide as its weeks, in its colour; a mark stands where today is. */
    private func strip(_ now: PhaseNow253, _ raceDay: String?) -> some View {
        let total = max(1, now.phases.reduce(0) { $0 + $1.weeks })
        var before = 0.0
        if let p = now.phase, let inPhase = now.weekInPhase {
            before = Double(now.phases.prefix(p.index).reduce(0) { $0 + $1.weeks }) + Double(inPhase) - 0.5
        }
        let place = before / Double(total)
        return VStack(alignment: .leading, spacing: 4) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    HStack(spacing: 2) {
                        ForEach(now.phases) { p in
                            RoundedRectangle(cornerRadius: 3, style: .continuous).fill(colour(p, now))
                                .frame(width: Self.bandWidth(full: geo.size.width, bands: now.phases.count, weeks: p.weeks, total: total))
                        }
                    }
                    if now.phase != nil {
                        Capsule().fill(Theme.text).frame(width: 3, height: 26)
                            .offset(x: Self.markX(full: geo.size.width, place: place))
                    }
                }
                .frame(height: 26)
            }
            .frame(height: 26)
            if now.phase != nil {
                Text("The dark line is this week.").font(.caption).foregroundStyle(Theme.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(now.phases.map { "\($0.short), \(Words253.count($0.weeks, "week"))" }.joined(separator: "; "))
        .accessibilityIdentifier("phases-strip")
    }

    /* Split out of the bar above so the compiler can type-check it quickly. */
    private static func bandWidth(full: CGFloat, bands: Int, weeks: Int, total: Int) -> CGFloat {
        let room: CGFloat = full - CGFloat(bands - 1) * 2
        let share: CGFloat = CGFloat(weeks) / CGFloat(total)
        return max(2, room * share)
    }
    private static func markX(full: CGFloat, place: Double) -> CGFloat {
        let x: CGFloat = full * CGFloat(place) - 1.5
        return min(max(0, x), full - 3)
    }

    // MARK: this phase, and what comes next

    private func card<C: View>(_ heading: String, id: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(heading.uppercased()).font(.caption.weight(.bold)).tracking(0.8).foregroundStyle(Theme.season)
                .accessibilityAddTraits(.isHeader)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(id)
    }

    private func sentence(_ text: String, id: String) -> some View {
        Text(text).font(.subheadline).foregroundStyle(Theme.text)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier(id)
    }

    private func thisPhase(_ phase: PhaseSpan253, _ now: PhaseNow253, _ pause: PhasePause253?) -> some View {
        card("What this phase builds", id: "phases-this") {
            ForEach(Array(Phases253.builds(phase).enumerated()), id: \.offset) { i, line in sentence(line, id: "phases-build-\(i)") }
            if pause == nil, let week = Phases253.weekLine(now.weekKind) { sentence(week, id: "phases-week-line") }
        }
    }

    @ViewBuilder private func next(_ now: PhaseNow253) -> some View {
        let lines = Phases253.nextLines(now, today: store.today)
        if !lines.isEmpty {
            card("What comes next", id: "phases-next") {
                ForEach(Array(lines.enumerated()), id: \.offset) { i, line in sentence(line, id: "phases-next-\(i)") }
            }
        }
    }

    // MARK: all phases

    private func all(_ now: PhaseNow253, _ raceDay: String?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("ALL PHASES").font(.caption.weight(.bold)).tracking(0.8).foregroundStyle(Theme.season)
                .padding(.top, 4).accessibilityAddTraits(.isHeader)
            Text(Device.isMac ? "Click a phase to read what it builds." : "Tap a phase to read what it builds.")
                .font(.caption).foregroundStyle(Theme.secondary)
            ForEach(now.phases) { p in row(p, now) }
            if let raceDay, let race = Phases253.raceWords(daysToRace: now.daysToRace) {
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous).fill(RaceLook.fill).frame(width: 8)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Race").font(.headline).foregroundStyle(Theme.text)
                        Text(SystemWords.dayWords(raceDay) + " \u{00B7} " + race.replacingOccurrences(of: "race ", with: ""))
                            .font(.footnote).foregroundStyle(Theme.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("phases-race")
            }
        }
    }

    private func row(_ p: PhaseSpan253, _ now: PhaseNow253) -> some View {
        let here = now.phase?.index == p.index
        let open = !here && unfolded == p.index
        return Button {
            guard !here else { return }
            withAnimation(.easeInOut(duration: 0.15)) { unfolded = open ? nil : p.index }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 3, style: .continuous).fill(colour(p, now)).frame(width: 8)
                VStack(alignment: .leading, spacing: 2) {
                    Text(fullName(p)).font(.headline).foregroundStyle(Theme.text)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Text(Phases253.datesLine(p)).font(.footnote).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if here, let n = now.weekInPhase {
                        Text("You are here \u{00B7} week \(n) of \(p.weeks) in this phase")
                            .font(.footnote.weight(.semibold)).foregroundStyle(Theme.season)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if open {
                        ForEach(Array(Phases253.builds(p).enumerated()), id: \.offset) { _, line in
                            Text(line).font(.subheadline).foregroundStyle(Theme.text)
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.top, 2)
                    }
                }
                Spacer(minLength: 0)
                if !here {
                    Image(systemName: open ? "chevron.up" : "chevron.down")
                        .font(.footnote.weight(.semibold)).foregroundStyle(Theme.season)
                        .accessibilityHidden(true)
                }
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
            .overlay {
                if here { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.season, lineWidth: 2) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("phases-row-\(p.index)")
        .accessibilityValue(here ? "You are here" : "")
    }
}
