import SwiftUI
import WorkoutCore

@main
struct AMSWorkoutSyncApp: App {
    @StateObject private var store = IntentStore.shared
    @Environment(\.scenePhase) private var scenePhase
    // 2.24: the Home Screen actions arrive through this delegate.
    @UIApplicationDelegateAdaptor(QuickActionAppDelegate.self) private var quickActions

    init() {
        #if DEBUG
        Self.fakeSunday()
        Today250Debug.apply()   // 2.50: AMSWS_NOTES=<n>, invented notes on Today (Today250.swift)
        #endif
        ReminderCentre.shared.start()
        // 2.53, joined at the merge: the Week, Month and Year views draw his named breaks grey (lane back's list).
        BreakDays253.source = { MainActor.assumeIsolated { (BreaksNow.list, SuggestionKeeper.shared.today) } }
        BreakDays253.ahead = { MainActor.assumeIsolated { SuggestionKeeper.shared.sickDaysAhead } }
        BreakDays253.word = { MainActor.assumeIsolated {
            let kinds = Set(BreaksNow.list.filter { !$0.removed }.map(\.kind))
            return kinds.count == 1 ? (kinds.first == .travel ? "Away" : kinds.first == .ill ? "Sick" : "Break") : (kinds.isEmpty ? "Sick" : "Break")
        } }
    }

    #if DEBUG
    /*
     * 2.49.4, pictures only: AMSWS_SUNDAY=1 makes the day the Sunday of the week AMSWS_TODAY (or today) falls in,
     * and turns on what Today shows there on a real Sunday evening: Next week, tuned and the Coach's
     * check-in card under the one heading Next week. Set before anything reads the switches.
     */
    private static func fakeSunday() {
        let env = ProcessInfo.processInfo.environment
        guard env["AMSWS_SUNDAY"] != nil else { return }
        let sunday = PlanView.addDays(PlanView.weekStart(env["AMSWS_TODAY"] ?? PlanView.todayKey()), 6)
        let on = ["AMSWS_TODAY": sunday, "AMSWS_PAIR": "1", "AMSWS_TUNED": env["AMSWS_TUNED"] ?? "card",
                  "AMSWS_COACH": env["AMSWS_COACH"] ?? "checkin", "AMSWS_FAKE_CLAUDE": "1"]
        for (key, value) in on { setenv(key, value, 1) }
    }
    #endif

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .onAppear { SuggestionKeeper.shared.attach(store); ReminderCentre.shared.attach(store) }
                .onChange(of: scenePhase) { _, phase in
                    // The plan may have been logged in the web app or edited in
                    // Excel since it was last read.
                    if phase == .active {
                        store.refresh()
                        ReminderCentre.shared.replan()
                        // The night's numbers arrive while the app is closed, and
                        // Today read them once, at first sight. Opening the app
                        // is when they are wanted (27 October 2026: the line
                        // appeared only after a visit to Settings forced a
                        // second read).
                        Task { await HealthImport.shared.readMorning() }
                        // 2.42: without iCloud there is no other device to wait for: the Sunday check-in may be written now.
                        // Only once iCloud is known to be off: at launch it is still being looked for.
                        if store.cloud.planState == .off { Task { await CoachModel.shared.checkinIfDue(store: store) } }
                        // The hikes and gym sessions outside the plan, for Load.
                        Task { await Diary.shared.readHealth(today: store.today) }
                        Neighbours.shared.cameToFront(today: store.today)
                        Neighbours.shared.tickFromNeighbours(store: store)
                        Task { await GarminStrengthTick.run(store: store) }
                    }
                    // Going to the background: what was just logged goes to iCloud now, not at the next opening.
                    if phase == .background { store.cloud.goingToBackground() }
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store
    @State private var tab: String = {
        #if DEBUG
        // 2.50: AMSWS_TAB=glance still opens a page (Progress, which holds At a glance now), so old picture scripts keep working.
        // 2.53: AMSWS_TAB=settings is Today with Settings open over it (.onAppear below).
        return PhoneTabs253.landing(page: ProcessInfo.processInfo.environment["AMSWS_TAB"] ?? "today").tab
        #else
        return "today"
        #endif
    }()

    /*
     * The three screens are pages you swipe between, as in AMS PARA, with a
     * bar of our own underneath — the page style has no tab bar of its own.
     */
    @State private var todayPath = NavigationPath()
    @State private var todayTop = 0   // 2.70
    @State private var planPath = NavigationPath()
    @State private var settingsPath = NavigationPath()
    /* 2.53: five tabs. Settings is the gear on Today and opens over it (Find253Settings.swift). */
    @ObservedObject private var settingsDoor = SettingsDoor253.shared
    /* 2.53: a second tap on Progress, Body or Coach draws the tab afresh, on its first page. */
    @State private var progressRound = 0
    @State private var bodyRound = 0
    @State private var coachRound = 0

    /* The wide look (iPad, and the iPad app on the Mac) sits behind regular width. An iPhone turned on its side can
       report regular width too; it keeps the phone look, which is the one he placed. */
    @Environment(\.horizontalSizeClass) private var sizeClass
    private var wide: Bool { sizeClass == .regular && UIDevice.current.userInterfaceIdiom != .phone }

    var body: some View {
        Group {
            if wide {
                WideRoot()
                    .tint(Theme.today)
                    .overlay { debugScreens }
                    #if DEBUG
                    .overlay(alignment: .bottomTrailing) { DragPhoto258().padding(.bottom, 160) }
                    #endif
            } else {
                phoneBody
            }
        }
        .modifier(FollowsLook())   // 2.27: pages pushed inside a tab turn to night too
        // 2.53: a window left open turns to the new day by itself (DayWatch253). The wide root moves its week and month too.
        .followsTheDay()
    }

    /* 2.53: where a page name lands on the iPhone; "settings" is Today with Settings open. */
    private func land(_ page: String) {
        let landing = PhoneTabs253.landing(page: page)
        tab = landing.tab
        if landing.settings { settingsPath = NavigationPath(); settingsDoor.show() } else { settingsDoor.close() }
    }

    private var phoneBody: some View {
        ZStack {
            TabView(selection: $tab) {
                TodayView(path: $todayPath, goToSettings: { settingsDoor.show() }, toTop: todayTop)
                    .tag("today")
                PlanTab(path: $planPath).tag("plan")
                ProgressView().id(progressRound).tag("progress")
                BodyView().id(bodyRound).tag("body")
                CoachView().id(coachRound).tag("coach")
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            // No plan yet (a new phone): Today draws no title row, so the gear stands here. Settings is always in reach.
            .overlay(alignment: .topTrailing) {
                if tab == "today", !settingsDoor.open, store.view == nil || store.cloud.showingArrival {
                    SettingsGear253().padding(.trailing, 12).padding(.top, 6)
                }
            }
            .accessibilityHidden(settingsDoor.open)

            if settingsDoor.open {
                SettingsView(path: $settingsPath, onDone: { settingsDoor.close() })
                    // The room the bottom bar takes did not reach Settings' own pages (the end of each page lay
                    // under the bar, and a tap on its last button hit the bar): give it to them here.
                    // One point of padding keeps the page from stretching under the bar by itself, so it ends at the bar's top.
                    .padding(.bottom, 1)
                    .background(Theme.bg.ignoresSafeArea())
                    .transition(.move(edge: .trailing))
                    .zIndex(1)
            }
        }
        .ignoresSafeArea(.keyboard)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Pressing the tab you are already on comes back to its own first
            // screen, as every other app does (his ask, 2026-10-01). 2.53: all five do.
            BottomBar(tab: $tab, tint: tint) { which in
                if settingsDoor.open { settingsDoor.close(); settingsPath = NavigationPath(); return }
                switch which {
                // 2.70: with nothing open on top of Today, its own tab goes back to the top of the page.
                case "today": if todayPath.isEmpty { todayTop += 1 } else { todayPath = NavigationPath() }
                case "plan": planPath = NavigationPath()
                case "progress": progressRound += 1
                case "body": bodyRound += 1
                case "coach": coachRound += 1
                default: break
                }
            }
        }
        .tint(tint)
        .overlay { debugScreens }
        #if DEBUG
        .overlay(alignment: .bottomTrailing) { DragPhoto258().padding(.bottom, 160) }
        #endif
        // Another tab closes Settings: it belongs to Today.
        .onChange(of: tab) { _, now in if settingsDoor.open, PhoneTabs253.closesSettings(turningTo: now) { settingsDoor.close() } }
        #if DEBUG
        .onAppear {
            if PhoneTabs253.landing(page: ProcessInfo.processInfo.environment["AMSWS_TAB"] ?? "today").settings { settingsDoor.open = true }
        }
        #endif
        // 2.42: "Ask the Coach" on a session page, "Open in Coach" on Today's week card.
        .onReceive(CoachModel.shared.$openRequest.dropFirst()) { _ in tab = "coach" }
        .onReceive(BackDoor253.shared.$missedAsk.dropFirst()) { _ in tab = "plan" }   // 2.53 lane back: "Look at them" opens Sessions › Missed
        // Round 28: amsworkoutsync://today, amsworkoutsync://session/<key>, a reminder's link (…session?key=…&log=1)
        // and a Spotlight result open that page; Spotlight is kept up to date.
        .systemLinks { target in
            switch target {
            case .session(let key):
                settingsDoor.close()
                tab = "today"
                todayPath = NavigationPath([key])
            case .page(let name):
                // 2.11: the page's tab; the Sessions tab is named "plan" here. 2.50: "glance" opens Progress.
                // 2.53: "settings" opens Settings over Today.
                land(name)
            case .today:
                // amsworkoutsync://today, from Workouts or Magic Morning: the first screen.
                settingsDoor.close()
                tab = "today"
                todayPath = NavigationPath()
            }
        }
    }

    /* Screen walks, DEBUG only: one page opened straight away, for a picture. */
    @ViewBuilder private var debugScreens: some View {
        #if DEBUG
            if ProcessInfo.processInfo.environment["AMSWS_FAKE_DONE"] != nil { let _ = store.debugSeedDone() }
            if let key = ProcessInfo.processInfo.environment["AMSWS_SESSION"] {
                NavigationStack { SessionView(key: key) }
            }
            if ProcessInfo.processInfo.environment["AMSWS_AWAY_PAGE"] != nil {
                NavigationStack { AwayPage() }
            }
            if ProcessInfo.processInfo.environment["AMSWS_NOGYM"] != nil, ProcessInfo.processInfo.environment["AMSWS_SESSION"] == nil,
               let w = store.displayed.first(where: { $0.discipline.id == "strength" && !$0.logged }) ?? store.displayed.first(where: { $0.discipline.id == "strength" }) {
                NavigationStack { SessionView(key: w.key) }
            }
            // Screen walks: the first done session of a sport (AMSWS_DONE=run|bike|swim), or of any sport (=any).
            // Screen walks: the first planned (not done) session of a sport, e.g. AMSWS_PLANNED=swim.
            if let sp = ProcessInfo.processInfo.environment["AMSWS_PLANNED"], let w = store.displayed.first(where: { !$0.logged && $0.discipline.id == sp }) {
                NavigationStack { SessionView(key: w.key) }
            }
            let day = ProcessInfo.processInfo.environment["AMSWS_DONE_DAY"]   // optional: only that day
            if let sp = ProcessInfo.processInfo.environment["AMSWS_DONE"], let w = store.displayed.first(where: { $0.logged && (sp == "any" || $0.discipline.id == sp) && (day == nil || $0.dayKey == day) }) {
                NavigationStack { SessionView(key: w.key) }
            }
            // Screen walks: the Time in zones card alone on a Progress-coloured page (with AMSWS_ZONES_CARD=1).
            if ProcessInfo.processInfo.environment["AMSWS_ZONES_ONLY"] != nil {
                ScrollView { ZonesWeekCard().padding(16) }.background(Theme.bg.ignoresSafeArea()).environmentObject(store)
            }
            if ProcessInfo.processInfo.environment["AMSWS_REMINDERS_PAGE"] != nil {
                NavigationStack { RemindersSettingsView() }
            }
            if ProcessInfo.processInfo.environment["AMSWS_CHANGES"] != nil {
                NavigationStack { PlanChangesView() }
            }
            // Suggestions: the Settings page with three sample rows, "Something hurts?".
            if ProcessInfo.processInfo.environment["AMSWS_SUGGEST_LOG"] != nil {
                let _ = SuggestionKeeper.shared.debugSeedLog()
                NavigationStack { SuggestionsSettingsView() }
            }
            if ProcessInfo.processInfo.environment["AMSWS_HURTS"] != nil, ProcessInfo.processInfo.environment["AMSWS_SESSION"] == nil,
               let w = store.displayed.first(where: { $0.dayKey <= store.today && $0.discipline.id != "rest" && $0.logged })
                   ?? store.displayed.first(where: { $0.dayKey == store.today && $0.discipline.id != "rest" }) {
                NavigationStack { SessionView(key: w.key) }
            }
            if ProcessInfo.processInfo.environment["AMSWS_SAFETY"] != nil {
                let _ = store.debugSeedSafetyCopies()
                NavigationStack { SafetyCopiesView() }
            }
            FavouritesDebugScreens()
            RaceWeekDebugScreens().environmentObject(store)
            PlanMakerDebugScreens()
            if ProcessInfo.processInfo.environment["AMSWS_SLEEP_NEED_PAGE"] != nil {
                NavigationStack { SleepNeedView() }
            }
            if ProcessInfo.processInfo.environment["AMSWS_MOBILITY"] != nil {
                NavigationStack { MobilityStrengthView() }
            }
            if ProcessInfo.processInfo.environment["AMSWS_RACE_PAGE"] != nil {
                NavigationStack { RacePage() }.environmentObject(store)
            }
            if ProcessInfo.processInfo.environment["AMSWS_GEAR_PAGE"] != nil {
                NavigationStack { GearPage() }.environmentObject(store)
            }
            if ProcessInfo.processInfo.environment["AMSWS_MOVEIN"] != nil {
                NavigationStack { MoveInView() }
            }
            if ProcessInfo.processInfo.environment["AMSWS_ZONES"] != nil || ProcessInfo.processInfo.environment["AMSWS_TEST"] != nil {
                NavigationStack { ZonesView() }
            }
            // Screen walks: Settings → Extra activities, or the first extra's own screen.
            // Garmin's morning numbers: the settings page, or the plate with invented numbers.
            if ProcessInfo.processInfo.environment["AMSWS_GARMIN_PAGE"] != nil {
                NavigationStack { GarminSettingsView() }.environmentObject(store)
            }
            // 2.22: How this works (=1), or it with one part's bigger view open (=today, =week, …).
            if let part = ProcessInfo.processInfo.environment["AMSWS_GUIDE"] {
                NavigationStack { GuideView(openFirst: part == "1" ? nil : part) }.environmentObject(store)
            }
            if ProcessInfo.processInfo.environment["AMSWS_CLAUDE_PAGE"] != nil {
                NavigationStack { ClaudeSettingsView() }.environmentObject(store)
            }
            if ProcessInfo.processInfo.environment["AMSWS_GLOSSARY"] != nil {
                NavigationStack { GlossaryPage() }.environmentObject(store)
            }
            if ClaudeDebug.ask != nil {
                NavigationStack { ClaudeAskView(inSheet: true) }.environmentObject(store)
            }
            if ProcessInfo.processInfo.environment["AMSWS_MORNING_PLATE"] != nil {
                MorningNumbersView(numbers: GarminReader.invented(day: store.today), today: store.today)
            }
            ProgressRound28Debug()
            LogExtrasDebug().environmentObject(store)
            if ProcessInfo.processInfo.environment["AMSWS_EXTRAS"] != nil {
                NavigationStack { ExtrasListView() }
            }
            if ProcessInfo.processInfo.environment["AMSWS_EXTRA_DETAIL"] != nil, let x = store.allExtras.first(where: { $0.dayKey == store.today }) ?? store.allExtras.first {
                ExtraDetailView(extra: x).environmentObject(store)
            }
            CoachDebugScreens()
            if ProcessInfo.processInfo.environment["AMSWS_POOL_CARD"] != nil, let w = store.displayed.first(where: { $0.discipline.id == "swim" }) {
                PoolCardView(title: w.title, set: w.swimSet, close: {})
            }
        #endif
    }

    private var tint: Color {
        if settingsDoor.open { return Theme.settings }
        switch tab {
        case "plan": return Theme.plan
        case "body": return Theme.body
        case "coach": return Theme.coach
        case "progress": return Theme.progress
        default: return Theme.today
        }
    }
}


struct BottomBar: View {
    @Binding var tab: String
    let tint: Color
    @ObservedObject private var coach = CoachModel.shared
    /* Told when the tab already open is pressed again. */
    var again: (String) -> Void = { _ in }

    /*
     * 2.50 (his pick T2): each mark shows its page — today, a list, the heart with a pulse line, a person for
     * the Coach, bars, a gear (see TabMark). They were the sports until then (swimmer, bike, runner, dumbbell).
     * Each still takes its page's colour. Six tabs: At a glance is part of Progress now (T3).
     * 2.53 (his pick, 24 Dec 2026): five tabs, Apple's most — Today · Sessions · Progress · Body · Coach.
     * Settings is the gear at the top right of Today.
     */
    private let items: [(id: String, label: String, icon: String, colour: Color)] = [
        ("today", "Today", "icon-today", Theme.today), ("plan", "Sessions", "control-list", Theme.plan),
        ("progress", "Progress", "icon-progress", Theme.progress),
        // Body keeps its own mark, the heart with a pulse line (his yes to the picture, 25 Nov 2026).
        ("body", "Body", "icon-body", Theme.body),
        // 2.38: the Coach, a chat with Claude.
        ("coach", "Coach", TabMark.coach, Theme.coach)
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items, id: \.id) { item in
                Button {
                    if tab == item.id {
                        again(item.id)
                    } else {
                        tab = item.id
                    }
                } label: {
                    // Each tab keeps its own colour whether it is open or not,
                    // and the open one's colour fills its whole cell — the full
                    // width of its quarter, from the top edge of the bar down to
                    // the bottom of the phone. It was a rounded pill floating
                    // inside the cell until he drew the cells he meant and chose
                    // this (2 October 2026).
                    let chosen = tab == item.id
                    VStack(spacing: 3) {
                        TabMark(name: item.icon, size: 24).foregroundStyle(item.colour)
                            .overlay(alignment: .topTrailing) {
                                // 2.42: a Sunday check-in he has not read yet. The dot means only that.
                                if item.id == "coach", coach.doc.unreadCheckin != nil { CheckinDot().offset(x: 5, y: -3) }
                                // 2.44: resting after illness ("Rest") or the step back ("2/5").
                                if item.id == "today" { SickTabMark().offset(x: 14, y: -4) }
                            }
                        Text(item.label).font(.caption2.weight(.semibold))
                            .foregroundStyle(chosen ? item.colour : Theme.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(chosen ? item.colour.opacity(0.16) : .clear)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("tab-" + item.id)
                .accessibilityValue(item.id == "coach" && coach.doc.unreadCheckin != nil ? "New Sunday check-in" : "")
            }
        }
        .padding(.top, 6)
        .background(.bar)
        .overlay(alignment: .top) { Rectangle().fill(Theme.border).frame(height: 0.5) }
    }
}

/* 2.42: the Coach's new Sunday check-in, not read yet: a small filled dot in the Coach colour on its tab or side row. */
struct CheckinDot: View {
    var body: some View {
        Circle().fill(Theme.coachFill)
            .frame(width: 9, height: 9)
            .overlay(Circle().stroke(Theme.bg, lineWidth: 1.5))
            .accessibilityLabel("New Sunday check-in")
            .accessibilityIdentifier("coach-dot")
    }
}
