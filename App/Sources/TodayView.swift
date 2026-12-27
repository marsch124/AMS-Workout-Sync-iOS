import SwiftUI
import WorkoutCore

/* A day to add an extra for, so .sheet(item:) builds the form from it. */
struct ExtraDay: Identifiable, Equatable {
    let key: String
    var id: String { key }
}

struct TodayView: View {
    @Binding var path: NavigationPath
    /* Where the Dropbox button goes: the Settings tab. */
    var goToSettings: () -> Void = {}
    /* 2.70: goes up by one when Today is tapped while it is open: back to the top of the page. */
    var toTop = 0
    @EnvironmentObject var store: Store
    /* The extra form and the day it is for, in one piece of state: two would
       let the sheet be built with today's day and yesterday's flag. */
    @State private var addingExtra: ExtraDay?
    @State private var openExtra: ExtraSummary?
    @ObservedObject private var photos = PhotoStore.shared   // 2.58: a photo dropped or arriving shows on its card at once
    @ObservedObject private var neighbours = Neighbours.shared
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { reader in
            ScrollView {
                if let view = store.view, !store.cloud.showingArrival {
                    content(view, up: { withAnimation { reader.scrollTo("today-top", anchor: .top) } },
                            toWeek: { withAnimation { reader.scrollTo("today-week", anchor: .top) } })
                        .id("today-top")
                        .padding(.horizontal, 16)
                        .padding(.bottom, 32)
                } else if !Device.isPhone || store.cloud.showingArrival {
                    // The iPad and the Mac take the plan from iCloud: no Excel, no Dropbox, nothing to choose.
                    WaitingForPlanView()
                } else {
                    EmptyWorkbook()
                }
            }
            .onChange(of: toTop) { _, _ in withAnimation { reader.scrollTo("today-top", anchor: .top) } }
            }
            .background(Theme.bg.ignoresSafeArea())
            .refreshable { store.refresh() }
            .task { neighbours.cameToFront(today: store.today); neighbours.tickFromNeighbours(store: store)
                // 2.64: a task of its own: opening a workout mid-read cut it off and read as "Garmin did not answer".
                Task { await GarminStrengthTick.run(store: store) }
            }
            .navigationDestination(for: String.self) { key in SessionView(key: key) }
            .navigationDestination(for: DayRoute263.self) { DayPage263(day: $0.day) }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $addingExtra) { day in ExtraFormView(day: day.key).environmentObject(store) }
            .sheet(item: $openExtra) { x in ExtraDetailView(extra: x).environmentObject(store) }
            #if DEBUG
            .onAppear {
                DebugScrollOffset.applyFromEnvironment()
                // AMSWS_EXTRAFORM=1 opens the form on today; a day key opens it on that day.
                if let flag = ProcessInfo.processInfo.environment["AMSWS_EXTRAFORM"] {
                    addingExtra = ExtraDay(key: parseDayKey(flag) != nil ? flag : store.today)
                }
            }
            #endif
        }
    }

    @ViewBuilder
    private func content(_ view: PlanView, up: @escaping () -> Void, toWeek: @escaping () -> Void) -> some View {
        let today = store.today
        let sessions = view.forDay(today)
        let tomorrow = view.forDay(PlanView.addDays(today, 1))

        // 2.56: sick = a break of kind Ill that covers today. The day's cards show as on any break; nothing else changes.
        let resting = SickNow.resting(keeper)

        VStack(alignment: .leading, spacing: 14) {
            // The title row; under it the morning numbers and the coral card while he is sick (Sick256Views).
            // 2.56 (his pick): the morning numbers stand right under the title, above everything else.
            // 2.62 (his ask): in the title row itself; under it only what has to be said about them.
            SickTitleRow { header(view, today, toWeek: toWeek) } under: { MorningCard256(today: today, part: morningInTitle ? .lines : .card) }
            PhaseLine253()   // 2.53 (E1, lane season): the phase and the kind of week; a tap opens Phases
            // 2.53 (his pick "A Welcome back card"): after four days or more with nothing recorded; also the tests offered again.
            if keeper.back.returned != nil || keeper.back.tests != nil || keeper.breakEndedNote != nil { WelcomeBackCard253() }
            AwayTodayLine()
            if !store.planLivesHere, let waited = store.waitedTooLong { WaitingWarning(text: waited) }
            SaveTroubleCard264()   // 2.64

            // 2.50 (T1): today's session comes first, right under the title.
            // 2.56: on a sick day the cards show as on any break (grey, "Ill").
            TodayWhenLine253(sessions: sessions, mapping: view.mapping)   // 2.53 (E4, lane season): "This morning: run 48 min"
            if view.plan.isEmpty {
                // First run, no plan yet: no empty week drawing, one plain line saying where it comes from.
                Text("No plan yet — Settings › Your plan brings it in.")
                    .font(.subheadline).foregroundStyle(Theme.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 2)
                    .accessibilityIdentifier("today-no-plan")
            } else if sessions.isEmpty {
                RestCard(text: "Nothing planned today")
            } else if sessions.allSatisfy({ $0.discipline.id == "rest" }) {
                RestCard(text: sessions[0].title)
            } else {
                ForEach(sessions) { w in
                    // The pictures themselves in the corner, as in the Sessions
                    // list — a camera and a number said nothing about the day
                    // ("just the symbol of a camera. Not cool", 2026-09-30).
                    let shots = Array(PhotoStore.shared.photos(for: PhotoOwner(w)).prefix(3))
                    // 2.60 (his list): no Mark done here any more; it is on the session's page, one tap away.
                    ZStack(alignment: .bottomTrailing) {
                        NavigationLink(value: w.key) {
                            SessionCard(workout: w, mapping: view.mapping, showsWhy: true,
                                        cornerRoom: shots.isEmpty ? 0 : CGFloat(shots.count) * 36 + 4,
                                        cornerHeight: shots.isEmpty ? 0 : MicroThumb.side, isToday: true)
                        }
                        .accessibilityIdentifier("today-session-\(w.dayKey)-\(w.discipline.id)")
                        .buttonStyle(.plain)
                        if !shots.isEmpty {
                            HStack(spacing: 6) { ForEach(shots) { MicroThumb(id: $0.id) } }
                                .padding(14)
                                .allowsHitTesting(false)
                        }
                    }
                    .takesPhotos(for: w)   // 2.58
                    // 2.62: only the offer to log it; once marked, the card's own pill says where from.
                    if let s = neighbours.strength(for: w, among: sessions), s != .logged { NeighbourDoneLine(workout: w, state: s).padding(.top, -6) }
                }
            }

            let todaysExtras = view.extras(on: today)
            if !todaysExtras.isEmpty {
                SectionHeading(text: "Extra, outside the plan")
                ForEach(todaysExtras) { x in
                    let shots = Array(photos.photos(for: PhotoOwner(extra: x)).prefix(3))
                    ZStack(alignment: .bottomTrailing) {
                        Button { openExtra = x } label: {
                            ExtraCard(extra: x, cornerRoom: shots.isEmpty ? 0 : CGFloat(shots.count) * 36 + 4,
                                      cornerHeight: shots.isEmpty ? 0 : MicroThumb.side)
                        }
                        .buttonStyle(.plain)
                        if !shots.isEmpty {
                            HStack(spacing: 6) { ForEach(shots) { MicroThumb(id: $0.id) } }
                                .padding(14)
                                .allowsHitTesting(false)
                        }
                    }
                    .takesPhotos(for: x)   // 2.58
                }
            }
            // 2.60 (his list): "Changed your plan … Undo" stands on the page of the session it changed; here only
            // when there is no such page (every session it touched is gone or a rest day).
            TodayActionsArea()
            Record253TodayArea()   // 2.53: "How hard was it?" once (2.62: "Marked from Garmin · Undo" is on the workout's page)
            WatchExtra254TodayArea()   // 2.54: a watch workout that is not in the plan, offered as an extra workout
            WeekRecapCard253()   // 2.53 (E3, lane season): "Your week", Sunday 17:00 to Monday night

            // 2.51: the morning strip — the weather of today's first outdoor session.
            // 2.56: the night's figures left it for the top of the page (MorningCard256).
            // 2.54 (his pick, 25 Dec 2026: "Remove the question"): Today no longer asks "How do you feel?" and
            // shows no answer; Not well beside the title is the one health button. Answers of earlier days stay.
            MorningLine(today: today,
                        weather: resting ? nil : sessions.first(where: { OutdoorSession.isOutdoor(disciplineId: $0.discipline.id, text: $0.title + " " + $0.planned.description) }),
                        mapping: view.mapping)

            // 2.19, his ask: the Extra workout pill on its own line, right above the week
            // (2.50: the week so far is inside the one week card).
            // 2.50.1: the Extra workout pill sits in the week card's title row (still right at the week, his 2.19 place);
            // on its own line only when there is no week card.
            let weekShown = !view.plan.isEmpty
            if store.canLog && !weekShown {
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    extraButton
                }
                .padding(.bottom, -6)
            }
            // 2.50 (T4, T5): ONE week card; the sports of "Week so far" unfold inside it.
            // 2.60: from here down each part brings its own gap, so one with nothing to show leaves no hole above Not well.
            VStack(alignment: .leading, spacing: 0) {
            // Only tomorrow, as he asked: what to think about tonight, on its own pale blue ground, so the eye knows
            // at once that it is no longer today. 2.66 (his ask): it stands above This week (before, under it).
            if !tomorrow.isEmpty { TomorrowCard262(tomorrow: tomorrow, mapping: view.mapping) }
            if weekShown {
                WeekCard(view: view, today: today, extraButton: store.canLog ? AnyView(extraButton) : nil,
                         openDay: { path.append(DayRoute263(day: $0)) })
                    .id("today-week")   // 2.69: where the app icon at the top leads
                    .padding(.top, tomorrow.isEmpty ? 0 : 14)
            }
            // 2.50 (T6): one note at a time. The most important one is open, the others wait behind "3 more notes".
            // 2.56 (his ask): past sessions without a mark are not said on Today at all; they show under Sessions › Missed.
            TodayNotes250 { }
            // Takes no room; starts the Garmin read for the zones card (was inside TuningTodayCards).
            TuningReader(spacing: 0)
            // 2.60 (his list): Not well is the last thing on the page (before, beside the title).
            // Its answer (the sick card, or Welcome back) stands at the top: after Save the page goes up to it.
            NotWellFoot(saved: up)
            }
            .padding(.top, weekShown ? 0 : -14)   // no week card: the first part brings its own gap
        }
    }

    /*
     * What the night left behind, before the day's training rather than after
     * it: last night's sleep, this morning's resting heart rate and HRV, each
     * beside his own fortnight's normal.
     *
     * Three plain numbers and no invented score. A resting heart rate means
     * nothing against anybody else's, and a single morning means little
     * against a single other morning — the fortnight is what gives them
     * something to be measured against.
     */
    private struct MorningLine: View {
        @ObservedObject private var health = HealthImport.shared
        @ObservedObject private var garmin = GarminReader.shared
        /* 2.51: whether the strip's weather rows have words yet (reviewer: no gap while they load or are off). */
        @ObservedObject private var weatherModel = TodayWeatherModel.shared
        @AppStorage(WeatherSwitch.key) private var weatherOn = true
        let today: String
        /* 2.51: today's first outdoor session: its weather is the strip's first line. */
        var weather: Workout? = nil
        var mapping: Mapping? = nil
        var body: some View {
            let wantsWeather = weather != nil && weatherOn
            let weatherReady = wantsWeather && weatherModel.snapshot?.day == today
            if weatherReady {
                VStack(alignment: .leading, spacing: 2) {
                if weatherReady, let weather, let mapping { TodayWeatherCard(workout: weather, mapping: mapping) }
                }
                .task { await health.readMorning() }
                .task { await garmin.readIfDue(today: today) }
                .task(id: wantsWeather) { if wantsWeather { await weatherModel.refresh(day: today) } }
            } else {
                // Nothing to show: no room taken either (the page spaces its rows 14 apart).
                Color.clear.frame(height: 0).padding(.top, -14).task { await health.readMorning() }
                    .task { await garmin.readIfDue(today: today) }
                    .task(id: wantsWeather) { if wantsWeather { await weatherModel.refresh(day: today) } }
            }
        }

    }

    /* A small pill, the size of the week card's Key button: an extra is today's, not a plan. */
    private var extraButton: some View {
        Button { addingExtra = ExtraDay(key: store.today) } label: {
            HStack(spacing: 4) {
                Glyph(name: "icon-plus", size: 13)
                Text("Extra workout")
            }
            .foregroundStyle(Theme.today)
            // 2.63: the words keep the size he asked for in 2.56; the room around them is his limit (28 high, 9 at the sides).
            .padding(.horizontal, 9).frame(minHeight: 28)
            .background(Capsule().fill(Theme.today.opacity(0.14)))
            .padding(.vertical, 6).contentShape(Rectangle()).padding(.vertical, -6)
        }
        // 2.56 (his ask): a little larger, in the week card's top right corner.
        .font(.subheadline.weight(.semibold))
        .buttonStyle(.plain)
        .accessibilityIdentifier("today-add-extra")
    }

    /* No date here: it is always today, and he would rather have the room (v1.0 (18)). */
    private var morningInTitle: Bool { MorningCard256.fitsTheTitleRow(typeSize, planLivesHere: store.planLivesHere) }

    private func header(_ view: PlanView, _ today: String, toWeek: @escaping () -> Void) -> some View {
        HStack(alignment: .center) {
            // 2.68 (his ask): the app icon in place of the word Today; VoiceOver still says Today.
            // 2.69 (his ask): a hidden link; a tap goes down to This week. Without a plan there is no week card and no link.
            Button(action: toWeek) {
                Image("AppMark").resizable().frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .allowsHitTesting(!view.plan.isEmpty)
            .accessibilityLabel("Today").accessibilityAddTraits(.isHeader)
            .accessibilityRemoveTraits(view.plan.isEmpty ? .isButton : [])
            .accessibilityHint(view.plan.isEmpty ? "" : "Goes to This week")
            .accessibilityIdentifier("today-title")
            if morningInTitle { MorningCard256(today: today, part: .row).padding(.leading, 10) }
            Spacer(minLength: 4)
            if store.canLog && !store.planLivesHere { PlanChip(name: store.fileName, syncing: store.syncing, waiting: store.queue.count) }
            else if !store.planLivesHere && !Device.isPhone {
                // An iPad or Mac does not log into the workbook; it takes the plan from iCloud by itself.
                Text("The plan is on its way from iCloud").font(.caption).foregroundStyle(Theme.secondary)
                    .accessibilityIdentifier("today-plan-on-its-way")
            }
            else if !store.planLivesHere && !store.canLog { DropboxChip(action: goToSettings) }
            TodayTools253()   // 2.53 lane find: "Key" and, on the iPhone, the Settings gear (Find253Settings.swift)
        }
        // 2.68: the row is taller than the word was, so the room above and below it went.
        .padding(.top, 2).padding(.bottom, -6)
    }
}

/*
 * Logging that has waited a full day to reach Dropbox. Silent below that —
 * an ordinary send takes seconds, and a warning that appears on an ordinary
 * day is one you learn to ignore (web app v1.55.0).
 */
struct WaitingWarning: View {
    @EnvironmentObject var store: Store
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Logging has not reached Dropbox").font(.headline).foregroundStyle(Theme.text)
            Text(text).font(.subheadline).foregroundStyle(Theme.secondary)
            Button(store.syncing ? "Sending…" : "Send it now") { store.syncNow() }
                .font(.subheadline.weight(.semibold)).buttonStyle(.borderedProminent).controlSize(.small).tint(Theme.mainButton)
                .disabled(store.syncing)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.danger, lineWidth: 2))
    }
}

/*
 * Without Dropbox the app can look but not write, so Move, Missed and logging
 * are hidden. It used to say "Read only" in a pill — which looked like a
 * button and gave him nothing to press. It is a button now, and says what to
 * do: it takes him to Settings, where Dropbox is connected (his ask, 27
 * October 2026).
 */
struct DropboxChip: View {
    @EnvironmentObject var store: Store
    let action: () -> Void

    /* Connected but no plan chosen is a different errand from not connected. */
    private var words: String {
        Dropbox.shared.isConnected && store.dropboxPath == nil ? "Choose your plan" : "Connect Dropbox"
    }

    var body: some View {
        Button(action: action) {
            Text(words)
        }
        .font(.caption.weight(.semibold))
        .buttonStyle(.bordered).controlSize(.small).tint(Theme.today)
        .accessibilityIdentifier("today-connect-dropbox")
    }
}

/*
 * Says something only when there is something to say: that logging is on its
 * way, or that the app is pointed at a test copy rather than the plan. On the
 * real plan it shows nothing — "Writes to plan" sat there permanently and
 * read as a stuck message.
 */
struct PlanChip: View {
    let name: String
    let syncing: Bool
    let waiting: Int
    var body: some View {
        let isTest = name.lowercased().contains("test")
        if syncing || waiting > 0 || isTest {
            Text(syncing ? "Sending…" : (waiting > 0 ? "\(waiting) waiting" : "TEST COPY"))
                .font(.caption.weight(.bold))
                .foregroundStyle(isTest && !syncing && waiting == 0 ? Color.white : Theme.secondary)
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Capsule().fill(isTest && !syncing && waiting == 0 ? Color.orange : Color.clear))
                .overlay(Capsule().strokeBorder(isTest && !syncing && waiting == 0 ? Color.clear : Theme.border))
        }
    }
}

struct RestCard: View {
    let text: String
    var body: some View {
        HStack(spacing: 14) {
            SportBadge(discipline: Disciplines.rest)
            Text(text.bikeWords).font(.headline).foregroundStyle(Theme.secondary).lineLimit(2)
            Spacer()
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
    }
}

/*
 * The week drawn rather than described: a column a day, a bar a session.
 *
 * 2.50 (T4, T5): ONE week card with ONE figure. Under the name stands one line,
 * "1h 15m of 3h 40m" (WeekLine250; 2.61: without "less than planned");
 * the per cent and the small notch bar are gone. The sports of the old "Week
 * so far" card unfold inside this one behind "Show sports", together with the
 * two small lines that do not fit the one line ("1h planned today", "+1h extra").
 */
struct WeekCard: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var keeper = SuggestionKeeper.shared
    let view: PlanView
    let today: String
    /* 2.50.1: "+ Extra workout" at the right of the title row. */
    var extraButton: AnyView? = nil
    /* 2.63 (his ask): a tap on a day opens that day with all its workouts. */
    var openDay: (String) -> Void = { _ in }
    /* The Key button: the week explains its own drawing — a shape carries no label. */
    @State private var keyOpen = false
    /* Folded or not, kept on this device. */
    @AppStorage("today250.sportsOpen") private var sportsOpen = false

    /* DEBUG only: AMSWS_WEEK_SPORTS=1 shows the card unfolded, for a picture. */
    private var forcedOpen: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_WEEK_SPORTS"] != nil
        #else
        return false
        #endif
    }

    var body: some View {
        let days = view.week(of: today, today: today)
        // Extras count towards the day total, or a two-hour hike would draw
        // a bar taller than the column it sits in.
        let tallest = max(days.map { $0.plannedSeconds + $0.extraSeconds }.max() ?? 0, 1)
        let rested = Sick256.sickDays(SuggestionKeeper.shared.breaks, today: today)
        let planned = days.reduce(0) { $0 + $1.plannedSeconds }
        // The time actually recorded, as Progress counts it — the planned length
        // only where a session was marked done without a time. It used to add up
        // the planned lengths, so a 47-minute swim counted as its planned 45 and a
        // fully done week read "6h 32m of 6h 32m" whatever the watch said.
        let done = days.flatMap(\.training).filter { $0.state == .done }
            .reduce(0.0) { $0 + (Stats.actualSeconds($1, view.mapping) ?? Plan.plannedSeconds($1, view.mapping) ?? 0) }
        // 2.49: a session planned for today is owed only once it is recorded (or from tomorrow); 2.48: rest days of an illness never.
        let pace = WeekPace.due(days.flatMap { d in
            d.training.map { WeekPace.Session(day: d.dayKey, seconds: Plan.plannedSeconds($0, view.mapping) ?? 0, settled: $0.state != .todo) }
        }, today: today, restDays: rested)
        // Extras that count as training: their own time, beside the plan's and never inside it (his ask, 2026-09-27).
        let extra = days.flatMap(\.extras).filter(\.isTraining).reduce(0.0) { $0 + $1.seconds }
        let sums = WeekSoFar.sums(plan: view.plan, extras: view.extras, mapping: view.mapping, today: today)
        let openToday = planned > 0 ? WeekPace.todayWords(openToday: pace.openToday) : nil
        let hasMore = !sums.isEmpty || openToday != nil || extra > 0
        let unfolded = hasMore && (sportsOpen || forcedOpen)
        // 2.63 (his ask): always the five, in their one order; colour on those done this week.
        let performed = WeekSports258.performed(days.flatMap(\.training).filter { $0.state == .done }.map(\.discipline.id)
                                                + days.flatMap(\.extras).map(\.activity))
        let marks = Disciplines.five.map { (sport: $0.id, done: performed.contains($0.id)) }
        let doneWords = "Done this week: " + marks.filter(\.done).map { Disciplines.classify($0.sport).label }.joined(separator: ", ")

        VStack(alignment: .leading, spacing: 8) {
            // The figure stands right under its name.
            VStack(alignment: .leading, spacing: 1) {
                HStack {
                    Text("This week").font(.headline).foregroundStyle(Theme.text)
                    // 2.55 (his ask, 25 Dec 2026): an (i) like the one at the top of the page, in place of the words "Bar key"; filled while the key is open.
                    Button { withAnimation(.easeInOut(duration: 0.15)) { keyOpen.toggle() } } label: {
                        Image(systemName: keyOpen ? "info.circle.fill" : "info.circle").font(.title2).foregroundStyle(Theme.today)
                            .frame(minWidth: 32, minHeight: 32).contentShape(Rectangle())
                    }
                        .buttonStyle(.plain)
                        .accessibilityLabel(keyOpen ? "Hide bar key" : "Bar key")
                        .accessibilityHint("What the bars and colours in this card mean")
                        .accessibilityIdentifier("week-key")
                    Spacer(minLength: 0)
                    // 2.56: tucked into the card's top right corner.
                    if let extraButton { extraButton }
                }
                .padding(.top, -2)
                // 2.53: after a break and on a way back the week counts forward from today — never what was not done.
                Text(keeper.back.weekSessions.map { BackPlan253.weekLine(sessions: $0, seconds: keeper.back.weekSeconds) }
                     ?? WeekLine250.words(done: done, planned: planned))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("week-line")
            }
            .padding(.leading, 4)   // 2.66: in line with Tomorrow and today's heading
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(days) { day in
                    VStack(spacing: 6) {
                        GeometryReader { geo in
                            VStack(spacing: 3) {
                                Spacer(minLength: 0)
                                if day.isRest && day.extras.isEmpty {
                                    RoundedRectangle(cornerRadius: 2).fill(Theme.sport("rest"))
                                        .frame(width: geo.size.width * 0.6, height: 3)
                                } else {
                                    ForEach(day.training) { w in
                                        let seconds = Plan.plannedSeconds(w, view.mapping) ?? 0
                                        let barHeight = max(9, geo.size.height * seconds / tallest - 3)
                                        LookFill(workout: w, store: store)   // 2.53 lane find: a past day without a mark is drawn Missed (Look253.swift)
                                            .frame(height: barHeight)
                                            .overlay(alignment: .topTrailing) {
                                                if w.state == .done { DoneMarkView(small: barHeight < 16).padding(2.5) }
                                            }
                                    }
                                    ForEach(day.extras) { x in
                                        let barHeight = max(9, geo.size.height * x.seconds / tallest - 3)
                                        DottedFill(colorId: Extras.activity(x.activity).colorId)
                                            .frame(height: barHeight)
                                            .overlay(alignment: .topTrailing) {
                                                DoneMarkView(small: barHeight < 16, washed: true).padding(2.5)
                                            }
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .frame(height: 96)
                        Text(String(Dates.weekday.string(from: day.date).prefix(1)))
                            .font(.caption.weight(day.isToday ? .heavy : .semibold))
                            .foregroundStyle(day.isToday ? Theme.today : Theme.secondary)
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(day.isToday ? Theme.today.opacity(0.18) : .clear))
                    }
                    .modifier(WeekDayTap263(day: day, open: openDay))
                }
            }
            if unfolded {
                VStack(alignment: .leading, spacing: 8) {
                    Divider()
                    if let openToday {
                        Text(openToday)
                            .font(.footnote.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Theme.secondary)
                            .accessibilityIdentifier("week-today-words")
                    }
                    if extra > 0 {
                        Text("+" + WeekPace.duration(extra) + " in extra workouts, outside the plan")
                            .font(.footnote.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Theme.extraHour)
                            .accessibilityIdentifier("week-extra-words")
                    }
                    if !sums.isEmpty { WeekSoFarStrip(sums: sums) }
                }
            }
            if !hasMore {
                // Nothing to unfold (a week of rest): the five marks still stand here, not as a button.
                sportMarks(marks)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(!marks.contains(where: \.done) ? "No sport done yet this week" : doneWords)
            } else {
                // 2.57 (his ask): a button of the five sports' own marks, close together. Open: a frame around it.
                Button { withAnimation(.easeInOut(duration: 0.15)) { sportsOpen.toggle() } } label: {
                    sportMarks(marks)
                    .padding(.horizontal, 9).padding(.vertical, 3)
                    .background(Capsule().fill(Theme.surface2))
                    .overlay(Capsule().strokeBorder(unfolded ? Theme.today : Color.clear, lineWidth: 1.5))
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(WeekLine250.foldWord(open: unfolded))
                .accessibilityValue(marks.contains(where: \.done) ? doneWords : "")
                .accessibilityIdentifier("week-sports-toggle")
            }
            if keyOpen { WeekKey(days: days) }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .contentShape(Rectangle())
        .onTapGesture { if hasMore { withAnimation(.easeInOut(duration: 0.15)) { sportsOpen.toggle() } } }
    }

    private func sportMarks(_ marks: [(sport: String, done: Bool)]) -> some View {
        HStack(spacing: 6) {
            ForEach(marks, id: \.sport) { m in
                Glyph(name: "icon-" + m.sport, size: 22).foregroundStyle(m.done ? Theme.sportInk(m.sport) : Theme.secondary.opacity(0.75))
            }
        }
    }
}

/* 2.63 (his ask): anywhere in a day's column opens that day with all its workouts (2.61: its first workout). */
struct WeekDayTap263: ViewModifier {
    let day: PlanDay
    let open: (String) -> Void
    @EnvironmentObject var store: Store

    func body(content: Content) -> some View {
        let names = day.training.map { $0.title + ($0.look(store) == .onBreak ? ", on a break" : $0.missed ? ", missed" : $0.state == .done ? ", done" : "") }
            + day.extras.map { Extras.activity($0.activity).label + ", extra" }
        content
            .contentShape(Rectangle())
            .onTapGesture { open(day.dayKey) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Dates.long(day.dayKey) + ": " + (names.isEmpty ? (day.isRest ? "rest day" : "nothing planned") : names.joined(separator: ", ").bikeWords))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { open(day.dayKey) }
            .accessibilityIdentifier("week-day-" + day.dayKey)
    }
}

/*
 * The key: what the shapes mean, then the colours. The five sports are always
 * listed, in training order, so the key is a key rather than a description of
 * this particular week; anything else the week holds is added after.
 */
struct WeekKey: View {
    let days: [PlanDay]

    var body: some View {
        let sports = Disciplines.five.map { ($0.id, $0.label) } + others
        VStack(alignment: .leading, spacing: 10) {
            if !days.isEmpty { Divider() }
            HStack(spacing: 14) {
                keyItem(StateFill(sport: "run", state: .done), "Done")
                keyItem(StateFill(sport: "run", state: .todo), "To do")
                keyItem(StateFill(sport: "run", state: .missed), "Missed")
            }
            HStack(spacing: 14) {
                keyItem(DottedFill(colorId: "walk"), "Extra, outside the plan")
                keyItem(RoundedRectangle(cornerRadius: 2).fill(Theme.sport("rest")).frame(height: 3).frame(maxHeight: .infinity), "Rest day")
            }
            // The one line under the name, which the card's shapes cannot say for themselves.
            Text("Under \u{201C}This week\u{201D}: the time done of the time planned." + (days.isEmpty ? "" : " Tap a day to see its workouts."))
                .font(.caption).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
            // 2.51.1: the key says what the card really shows (before: "+1h extra (amber)").
            Text("The button with the sports unfolds the card. A sport is grey until you have done it this week, then in its colour. An amber line like \u{201C}+31m in extra workouts, outside the plan\u{201D} is the time of the extra workouts you added this week that count as training.")
                .font(.caption).foregroundStyle(Theme.extraHour).fixedSize(horizontal: false, vertical: true)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 6) {
                ForEach(sports, id: \.0) { id, label in
                    HStack(spacing: 6) {
                        Circle().fill(Theme.sport(id)).frame(width: 10, height: 10)
                        Text(label).font(.caption).foregroundStyle(Theme.secondary)
                    }
                }
            }
            // A row of its own: in a third of the width it folded into three short lines.
            HStack(spacing: 6) {
                Circle().fill(Theme.sport("rest")).frame(width: 10, height: 10)
                Text("Rest / not a plan sport").font(.caption).foregroundStyle(Theme.secondary)
            }
        }
    }

    private var others: [(String, String)] {
        var seen: [(String, String)] = []
        for w in days.flatMap(\.training) where Disciplines.order(w.discipline.id) == Disciplines.five.count {
            if !seen.contains(where: { $0.0 == w.discipline.id }) { seen.append((w.discipline.id, w.discipline.label)) }
        }
        return seen
    }

    private func keyItem<Shape: View>(_ shape: Shape, _ label: String) -> some View {
        HStack(spacing: 6) {
            shape.frame(width: 14, height: 18)
            Text(label).font(.caption).foregroundStyle(Theme.secondary)
        }
    }
}

struct EmptyWorkbook: View {
    @EnvironmentObject var store: Store
    @State private var picking = false

    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 80)
            Glyph(name: "icon-plan", size: 64).foregroundStyle(Theme.today)
            Text("Your training plan").font(.title2.weight(.bold)).foregroundStyle(Theme.text)
            if case .failed(let message) = store.phase {
                Text(message).font(.callout).foregroundStyle(Theme.danger).multilineTextAlignment(.center)
            } else if store.phase == .loading {
                ProgressView()
            }
            Button {
                picking = true
            } label: {
                Text("Choose the workbook")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.mainButton)
            Text("In Files, open Dropbox and pick your plan. This app only reads it.")
                .font(.footnote).foregroundStyle(Theme.secondary).multilineTextAlignment(.center)
        }
        .padding(24)
        .workbookPicker(isPresented: $picking)
    }
}


/*
 * The tick on a done bar in the week strip: the same green circle and white
 * tick as a done session card, in miniature (his pick, B, "a bit smaller").
 * A thin ring of the card's own colour keeps it apart from a green run bar.
 */
struct DoneMarkView: View {
    var small = false
    /*
     * An extra carries the same mark, quieter. Every extra is something you
     * did, so it belongs on one; but a bar outside the plan saying it as
     * loudly as the plan's own sessions would make the week read as though
     * the walk were part of it. His words: the same icon, "washed out a bit
     * colour-wise".
     */
    var washed = false

    var body: some View {
        let size: CGFloat = small ? 7 : 10
        ZStack {
            Circle().fill(washed ? Theme.today.opacity(0.6) : Theme.today)
            Glyph(name: "icon-check", size: size * 0.62).foregroundStyle(Color.white)
        }
        .frame(width: size, height: size)
        .padding(1.2)
        .background(Circle().fill(Theme.surface))
        .accessibilityHidden(true)
    }
}
