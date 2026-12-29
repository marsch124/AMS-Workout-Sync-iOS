import SwiftUI
import WorkoutCore

/*
 * The Race page (round 28, pick 25; laid out as a grouped list since 2.80): the race and its days to go; one table of
 * the likely times beside his own; then a row for each thing to get ready, with its page behind it. His times, food and
 * kit live on the shelf (race/<race day>/pacing|fuel|checklist), so they follow him between his devices. The likely
 * times are worked out by Core (RaceForecastRules). Red means the race, here as everywhere.
 */
enum RaceLook {
    /* The race's own red, as everywhere in the app. */
    static let fill = Theme.sport("race")
    static let ink = Theme.sportInk("race")
    static let tile = Color.dynamic(light: 0xFDE8E8, dark: 0x3B1B1B)
    static let ground = Theme.bg
    /* A white box on the ground, as a row of a list. */
    static let box = Theme.surface
    /* The invented race of a picture or a test; AMSWS_RACE_TITLE gives it a text as long as a real plan's. */
    static var sample: String {
        #if DEBUG
        if let t = ProcessInfo.processInfo.environment["AMSWS_RACE_TITLE"] { return t }
        #endif
        return "Half-distance triathlon"
    }
}

/* The race the plan holds: its day and all the plan wrote about it. */
struct RaceInfo: Equatable {
    let day: String
    /* The whole cell of the plan: for finding the distance and the course, never printed (2.81). */
    let title: String
    /* What a page prints: the short name, the course and the day's words. */
    var words: RaceWords281 { RaceWords281(title) }

    @MainActor static func current(_ store: Store) -> RaceInfo? {
        #if DEBUG
        // A picture with a race text as long as a real plan's.
        if let long = ProcessInfo.processInfo.environment["AMSWS_RACE_TITLE"], let v = store.view,
           let road = Stats.road(v.visible, today: store.today, mapping: v.mapping), road.isRace { return RaceInfo(day: road.raceDay, title: long) }
        #endif
        if let v = store.view, let road = Stats.road(v.visible, today: store.today, mapping: v.mapping), road.isRace {
            return RaceInfo(day: road.raceDay, title: road.raceTitle)
        }
        #if DEBUG
        // A picture without a plan: an invented half-distance race.
        if ["AMSWS_RACE_PAGE", "AMSWS_REHEARSAL", "AMSWS_RACEWEEK"].contains(where: { ProcessInfo.processInfo.environment[$0] != nil }) {
            return RaceInfo(day: PlanView.addDays(store.today, 228), title: RaceLook.sample)
        }
        #endif
        return nil
    }
}

struct RacePage: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared
    @ObservedObject private var reader = RaceplanReader.shared
    @ObservedObject private var reports = RaceReportReader.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    /* Opened over another page (a sheet): it gets a Done. */
    var inSheet = false

    /* What opens over the page. One sheet for the whole list: a sheet on a row goes when the row does. */
    private enum Over: Identifiable {
        case times, rehearsalDay, week(RaceWeekTarget), report(RaceWeekTarget), result(RaceWeekTarget)
        var id: String {
            switch self {
            case .times: return "times"
            case .rehearsalDay: return "day"
            case .week(let t): return "week" + t.id
            case .report(let t): return "report" + t.id
            case .result(let t): return "result" + t.id
            }
        }
    }
    @State private var over: Over?
    #if DEBUG
    @State private var part: String?
    #endif

    var body: some View {
        Group {
            if let race = RaceInfo.current(store) { content(race) } else { noRace }
        }
        .navigationTitle("Race")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if inSheet {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("race-done")
                }
            }
        }
        .tint(Theme.plan)
    }

    private var noRace: some View {
        Text("Your plan has no race day yet. When it has, your race page is here.")
            .foregroundStyle(.secondary)
            .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(RaceLook.ground.ignoresSafeArea())
            .accessibilityIdentifier("race-none")
    }

    // MARK: the page

    private func content(_ race: RaceInfo) -> some View {
        let likely = RaceLikely(store: store, race: race, reader: reader, shelf: shelf)
        let changes = RehearsalRules.changes(RehearsalNow.answers(race.day))
        return List {
            Section { head(race) }
            races(race)
            times(race, likely)
            if !changes.isEmpty {
                Section {
                    ForEach(changes, id: \.part) { p, a in
                        RaceTickRow(on: a.done, name: p.word, sub: a.change, id: "rehearsal-change-" + p.rawValue, words: ("done", "not done")) {
                            var b = a; b.done.toggle()
                            shelf.set(b, for: RehearsalKeys.answer(race.day, p))
                        }
                    }
                } header: { Text("Change before the race").textCase(nil) }
            }
            ready(race)
        }
        .raceList()
        .accessibilityIdentifier("race-page")
        // On their own, so that opening a page behind a row does not cut a read off.
        .task { Task { await reader.readIfDue(today: store.today, raceDay: race.day) } }
        .task(id: [store.today] + RaceWeekTarget.past(store).map(\.day)) {
            let days = RaceWeekTarget.past(store).map(\.day)
            Task { for d in days { await reports.read(day: d) } }
        }
        .task(id: likely.forecast.total?.mid) { likely.keep() }
        .sheet(item: $over) { o in
            switch o {
            case .times: RacePacingEdit(race: race)
            case .rehearsalDay: RehearsalPick(race: race).environmentObject(store)
            // Looked up again at every change: the start time is changed on that very page.
            case .week(let t): NavigationStack { RaceWeekPage(target: RaceWeekTarget.all(store).first { $0.id == t.id } ?? t) }.environmentObject(store)
            case .report(let t): NavigationStack { RaceReportPage(target: t) }.environmentObject(store)
            case .result(let t): NavigationStack { RaceResultPage253(target: t) }.environmentObject(store)
            }
        }
        #if DEBUG
        .navigationDestination(item: $part) { p in
            switch p {
            case "kit": RaceKitPage(race: race)
            case "food": RaceFoodPage(race: race)
            case "age": RaceAgePage(race: race)
            case "tuneups": TuneUpsPage()
            case "rehearsal": RehearsalPage(onRacePage: true)
            default: CoursePacingPage(race: race)
            }
        }
        .task { seedForPicture(race); openForPicture() }
        #endif
    }

    // MARK: the race

    private func head(_ race: RaceInfo) -> some View {
        let clock = RaceCountdown.make(days: Stats.daysBetween(store.today, race.day), doneDate: Dates.short(race.day))
        let words = race.words
        return RaceHead(icon: "flag.checkered", colour: RaceLook.fill, name: words.name,
                        line: Dates.short(race.day) + " " + year(race.day),
                        detail: [clock.beside, words.course, words.plan].compactMap { $0 }, figure: clock.phase == .done ? "Done" : clock.figure)
            .accessibilityIdentifier("race-countdown")
    }

    /* Race week while it is on; the report and the result of every race that is over. */
    @ViewBuilder private func races(_ race: RaceInfo) -> some View {
        let week = RaceWeekTarget.inRaceWeek(store)
        // A report has its row once it is there, or once Garmin answered that it holds nothing for that day.
        let run = RaceWeekTarget.past(store), results = RaceResults253.targets(store)
        let past = run.filter { RaceReportRow.isThere($0) || reports.empty.contains($0.day) }
        if week != nil || !past.isEmpty || !results.isEmpty {
            Section {
                if let t = week {
                    let ticks = shelf.value([String].self, for: RaceWeekKeys.ticks(t.day)) ?? []
                    let total = RaceWeek.allItems(raceDay: t.day, size: t.size).count
                    Button { over = .week(t) } label: {
                        RaceRow(icon: "calendar", colour: RaceWeekLook.weekFill, name: "Race week",
                                value: "\(RaceWeek.tickedCount(ticks, raceDay: t.day, size: t.size)) of \(total)",
                                sub: t.isTuneUp ? t.title : nil, chevron: true)
                    }
                    .buttonStyle(.plain).raceRow()
                    .accessibilityIdentifier("raceweek-card")
                }
                ForEach(past) { t in
                    RaceReportRow(target: t, named: t.isTuneUp || run.count > 1) { over = .report(t) }
                }
                ForEach(results) { t in
                    Button { over = .result(t) } label: {
                        RaceRow(icon: "stopwatch", colour: RaceLook.fill, name: "Race result",
                                sub: t.title + "\n" + RaceResults253.rowWords(t, shelf: shelf), chevron: true)
                    }
                    .buttonStyle(.plain).raceRow()
                    .accessibilityIdentifier("race-result-card-" + t.day)
                }
            }
        }
    }

    // MARK: the times

    private func times(_ race: RaceInfo, _ l: RaceLikely) -> some View {
        let p = shelf.value(RacePacing.self, for: RaceKeys.pacing(race.day)) ?? RacePacing()
        let f = l.forecast, km = RaceKind.distances(fromTitle: race.title), finish = p.finish
        return Section {
            ForEach(RaceLeg.allCases, id: \.self) { leg in
                line(icon: Self.icon(leg), colour: Self.colour(leg), name: leg.word, sub: km?[leg], note: p.note(leg),
                     likely: f.leg(leg).map { RaceForecastRules.words($0, changeOver: leg.isChangeOver) },
                     yours: p.seconds(leg).map { RacePacing.words($0, changeOver: leg.isChangeOver) }, id: "race-leg-" + leg.rawValue)
            }
            line(icon: "flag.checkered", colour: RaceLook.ink, name: "Finish",
                 sub: finish.flatMap { $0.complete ? nil : "so far, \($0.typed) of 5 typed" }, note: "",
                 likely: f.total.map { RaceForecastRules.words($0) },
                 yours: finish.map { formatDuration(Double($0.seconds)) }, bold: true, id: "race-finish")
            Button(p.isEmpty ? "Type your times" : "Change your times") { over = .times }
                .raceRow().accessibilityIdentifier("race-edit-pacing")
            NavigationLink { CoursePacingPage(race: race) } label: { Text("Course pacing") }
                .raceRow().accessibilityIdentifier("race-pacing-open")
            NavigationLink { RaceAgePage(race: race) } label: { RaceRow(name: "Against your age group", value: l.ageWords) }
                .raceRow().accessibilityIdentifier("race-gap-open")
        } header: {
            HStack(spacing: 10) {
                Text("Times")
                Spacer()
                if !typeSize.isAccessibilitySize {
                    Text("Likely").frame(width: Self.likelyWidth, alignment: .trailing)
                    Text("Yours").frame(width: Self.yoursWidth, alignment: .trailing)
                }
            }
            .textCase(nil)
        } footer: {
            Text(l.missingWords ?? "Likely: worked out \(Dates.short(f.workedOut))" + (race.day > store.today ? ", narrows as the race gets closer." : "."))
                .accessibilityIdentifier("race-forecast-note")
        }
    }

    private static let likelyWidth: CGFloat = 118, yoursWidth: CGFloat = 62

    /* One part of the day: the likely range and his own time side by side; his note under them. A tap opens his times. */
    private func line(icon: String, colour: Color, name: String, sub: String?, note: String, likely: String?, yours: String?, bold: Bool = false, id: String) -> some View {
        let none = "\u{2013}"
        return Button { over = .times } label: {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: icon).font(.body.weight(.semibold)).foregroundStyle(colour).frame(width: 26)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(name).fontWeight(bold ? .semibold : .regular)
                            if typeSize.isAccessibilitySize {
                                Text("Likely " + (likely ?? none)).font(.footnote).foregroundStyle(.secondary)
                                Text("Yours " + (yours ?? none)).fontWeight(bold ? .semibold : .regular)
                            }
                        }
                        Spacer(minLength: 0)
                        if !typeSize.isAccessibilitySize {
                            Text(likely ?? none).font(.footnote).foregroundStyle(.secondary)
                                .lineLimit(1).minimumScaleFactor(0.6).frame(width: Self.likelyWidth, alignment: .trailing)
                            Text(yours ?? none).fontWeight(bold ? .semibold : .regular)
                                .lineLimit(1).minimumScaleFactor(0.6).frame(width: Self.yoursWidth, alignment: .trailing)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    let under = [sub ?? "", note].filter { !$0.isEmpty }.joined(separator: " \u{00B7} ")
                    if !under.isEmpty { Text(under).font(.caption).foregroundStyle(.secondary) }
                }
            }
            .foregroundStyle(Color.primary)
            .monospacedDigit()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .raceRow(4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([name, sub, "likely " + (likely ?? "not yet"), "yours " + (yours ?? "not typed"), note].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(id)
    }

    static func icon(_ l: RaceLeg) -> String {
        switch l { case .swim: return "figure.pool.swim"; case .bike: return "bicycle"; case .run: return "figure.run"; default: return "arrow.left.arrow.right" }
    }
    static func colour(_ l: RaceLeg) -> Color {
        switch l { case .swim: return Theme.sportInk("swim"); case .bike: return Theme.sportInk("bike"); case .run: return Theme.sportInk("run"); default: return .secondary }
    }

    // MARK: get ready

    private func ready(_ race: RaceInfo) -> some View {
        let fuel = shelf.value(RaceFuel.self, for: RaceKeys.fuel(race.day)) ?? RaceFuel()
        let kit = shelf.value(RaceChecklist.self, for: RaceKeys.checklist(race.day)) ?? .starting
        let tuneUps = TuneUpList.sorted(shelf.value([TuneUp].self, for: RaceWeekKeys.tuneups) ?? [])
        return Section {
            rehearsal(race)
            NavigationLink { RaceFoodPage(race: race) } label: {
                RaceRow(icon: "fork.knife", colour: .orange, name: "Food and drink",
                        value: fuel.rows.isEmpty ? "Add" : "\(RaceFuelLeg.allCases.reduce(0) { $0 + fuel.grams($1) }) g")
            }
            .raceRow().accessibilityIdentifier("race-food-open")
            NavigationLink { RaceKitPage(race: race) } label: {
                RaceRow(icon: "checklist", colour: Theme.mainButton, name: "Kit", value: "\(kit.packedCount) of \(kit.items.count)")
            }
            .raceRow().accessibilityIdentifier("race-kit-open")
            NavigationLink { TuneUpsPage() } label: {
                RaceRow(icon: "figure.run", colour: Theme.plan, name: "Tune-up races",
                        value: tuneUps.isEmpty ? "Add" : tuneUps.count == 1 ? Dates.short(tuneUps[0].day) : "\(tuneUps.count)")
            }
            .raceRow().accessibilityIdentifier("tuneup-open")
        } header: { Text("Get ready").textCase(nil) }
    }

    @ViewBuilder private func rehearsal(_ race: RaceInfo) -> some View {
        let name = "Dress rehearsal", icon = "calendar.badge.checkmark"
        if let now = RehearsalNow.current(store) {
            NavigationLink { RehearsalPage(onRacePage: true) } label: { RaceRow(icon: icon, colour: RehearsalLook.fill, name: name, value: now.rowWords) }
                .raceRow().accessibilityIdentifier("rehearsal-card")
        } else if race.day > store.today {
            // The page to choose says so itself when no day suits.
            Button { over = .rehearsalDay } label: { RaceRow(icon: icon, colour: RehearsalLook.fill, name: name, value: "Choose", chevron: true) }
                .buttonStyle(.plain).raceRow().accessibilityIdentifier("rehearsal-choose")
        }
    }

    #if DEBUG
    /* Pictures: AMSWS_RACE_OPEN=pacing (his times) | food | fuel | fuelrow | kit | list | age | course | tuneups | rehearsal opens that page. */
    private func openForPicture() {
        let env = ProcessInfo.processInfo.environment
        if env["AMSWS_REHEARSAL_PICK"] != nil { over = .rehearsalDay }
        if env["AMSWS_REHEARSAL_OPEN"] != nil { part = "rehearsal" }
        if env["AMSWS_TUNEUP_ROOM"] != nil {
            if !shelf.has(RaceWeekKeys.tuneups) { _ = shelf.set([TuneUpDebug.invented(store.today)], for: RaceWeekKeys.tuneups) }
            part = "tuneups"
        }
        if env["AMSWS_TUNEUP_EDIT"] != nil { part = "tuneups" }
        switch env["AMSWS_RACEPLAN_OPEN"] {
        case "pacing": part = "course"
        case "agegroup": part = "age"
        default: break
        }
        switch env["AMSWS_RACE_OPEN"] {
        case "pacing": over = .times
        case "fuel", "fuelrow": part = "food"
        case "list": part = "kit"
        case let p?: part = p
        default: break
        }
    }
    #endif

    #if DEBUG
    /* For a picture: invented targets, fuel rows and a part-ticked list, when the shelf holds none. */
    private func seedForPicture(_ race: RaceInfo) {
        guard ProcessInfo.processInfo.environment["AMSWS_RACE_PAGE"] != nil else { return }
        if !shelf.has(RaceKeys.pacing(race.day)) {
            shelf.set(RacePacing(swim: 40 * 60, t1: 4 * 60 + 30, bike: 3 * 3600 + 15 * 60, t2: 2 * 60 + 30, run: 2 * 3600 + 5 * 60,
                                 swimNote: "by feel", bikeNote: "power 150–160 W", runNote: "pulse Z2"), for: RaceKeys.pacing(race.day))
        }
        if !shelf.has(RaceKeys.fuel(race.day)) {
            shelf.set(RaceFuel(rows: [
                RaceFuelRow(id: "f1", leg: .before, when: "Breakfast, 3 h before", what: "porridge and banana", carbs: 90),
                RaceFuelRow(id: "f2", leg: .bike, when: "every 20 min", what: "1 gel", carbs: 198),
                RaceFuelRow(id: "f3", leg: .bike, when: "from the second hour", what: "1 bar", carbs: 60),
                RaceFuelRow(id: "f4", leg: .run, when: "every 5 km", what: "1 gel", carbs: 88),
            ]), for: RaceKeys.fuel(race.day))
        }
        if !shelf.has(RaceKeys.checklist(race.day)) {
            var list = RaceChecklist.starting
            for i in [0, 1, 4, 5, 6, 8, 9, 13] where list.items.indices.contains(i) { list.items[i].packed = true }
            shelf.set(list, for: RaceKeys.checklist(race.day))
        }
    }
    #endif
}

/* The way in from Progress, the Plan page and the season flag: the page over what he was looking at. */
struct RaceSheetLink<Label: View>: View {
    @State private var open = false
    let label: Label
    init(@ViewBuilder label: () -> Label) { self.label = label() }
    var body: some View {
        Button { open = true } label: { label }
            .buttonStyle(.plain)
            .sheet(isPresented: $open) { NavigationStack { RacePage(inSheet: true) } }
    }
}
