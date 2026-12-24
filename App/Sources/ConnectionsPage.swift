import SwiftUI
import WorkoutCore

/*
 * 2.49 — Settings › Connections: every outside source the app reads or writes, on one page.
 *
 * Each row: the source's name, ONE mark that means the same on every row, when it was last read, and —
 * only when something is not fine — one plain sentence with the reason and what happens next or what he
 * can do. The mark and the words come from the pure `ConnectionState` (Core, Conn249Tests); this file
 * only gathers what each reader already knows and draws it.
 *
 *   green dot                      read fine
 *   orange exclamation circle      not read lately, or a hiccup that passes by itself — nothing to do
 *   red dot                        cannot read — needs you
 *   no mark, "Off"                 switched off, and where to switch it on
 *
 * The page starts no network call by appearing. Only "Read all again" does, and then each reader's own
 * read runs once, with a turning wheel on its row.
 *
 * DEBUG: AMSWS_CONNECTIONS_PAGE=1 opens the page from Settings. AMSWS_CONNECTIONS=mixed shows invented
 * rows in every state (fine, note, needs you, off) for a picture.
 */
struct ConnectionRow: Identifiable {
    let id: String
    let name: String
    let icon: String
    let colour: Color
    let state: ConnectionState
    /* Really reads this source again; nil when there is nothing to read (it is off). */
    var read: (@MainActor () async -> Void)?
}

/* Gathers the rows from the readers. A view of its own observes them, so the rows redraw when a read lands. */
@MainActor
struct ConnectionRows {
    let store: Store
    let garmin = GarminReader.shared
    let claude = ClaudeClient.shared
    let health = HealthImport.shared
    let weather = TodayWeatherModel.shared
    let gym = GymReader.shared
    let neighbours = Neighbours.shared
    let calendar = TrainingCalendar.shared
    let reminders = ReminderCentre.shared

    private var settingsApp: String { Device.isMac ? "System Settings" : "the Settings app" }

    /* A row's own read, only while the source is switched on. */
    private func when(_ on: Bool, _ read: @escaping @MainActor () async -> Void) -> (@MainActor () async -> Void)? {
        on ? read : nil
    }

    var all: [ConnectionRow] {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_CONNECTIONS"] == "mixed" { return Self.invented() }
        #endif
        var rows = [garminRow, claudeRow, iCloudRow, healthRow, weatherRow, gymRow]
        if Device.isPhone {
            rows.append(notesRow)
            // 2.50 (T9): always listed on the iPhone — its row is the only way to the Dropbox page now.
            rows.append(dropboxRow)
        }
        // 2.50 (T9): on the iPad and Mac too, so the Calendar page ("Kept by your iPhone") stays reachable.
        rows.append(calendarRow)
        rows.append(remindersRow)
        return rows
    }

    // MARK: Garmin

    private var garminRow: ConnectionRow {
        let problem: ConnectionState.Problem?
        switch garmin.failure {
        case .keyRefused?: problem = .needsYou("Garmin did not accept your key. Tap this row to type a new one.")
        case .noKey?: problem = .needsYou("No Garmin key is saved on this \(Device.word). Tap this row to type it.")
        case .offline?: problem = .passing("Garmin could not be reached. The app tries again by itself.")
        case .busy?, .other?: problem = .passing("Garmin did not answer. The app tries again by itself.")
        case nil: problem = nil
        }
        let state = ConnectionState(isOn: garmin.keySaved, offHint: HereWords253.here("Tap this row to switch it on."),
                                    lastGood: garmin.lastGoodRead, problem: problem,
                                    neverWords: "Not read yet. The app reads when you open Today.",
                                    staleWords: "Not read for over a day. The app reads again when you open Today.")
        let today = store.today
        return ConnectionRow(id: "garmin", name: "Garmin", icon: "icon-body", colour: Theme.body, state: state,
                             read: when(garmin.keySaved) { await GarminReader.shared.read(today: today) })
    }

    // MARK: Claude

    private var claudeRow: ConnectionRow {
        let problem: ConnectionState.Problem?
        switch claude.trouble {
        case .keyRefused?: problem = .needsYou("Anthropic no longer accepts your key. Tap this row to type a new one.")
        case .noCredit?: problem = .needsYou("Your Anthropic account has no credit left. Add credit at Anthropic.")
        case .notUnderstood?: problem = .needsYou("Claude no longer answers this version of the app. Update the app.")
        case .capReached?: problem = .passing("This month\u{2019}s 12 US dollars are used. Claude answers again next month.")
        case nil:
            problem = claude.lastWentUnanswered
                ? .passing("Claude did not answer the last question. The app asks again when it next needs to.") : nil
        }
        // Claude is asked only when there is something to ask: no answer for a week is not a fault.
        let state = ConnectionState(isOn: claude.isOn,
                                    offHint: claude.keySaved ? HereWords253.here("Tap this row to switch it on.") : HereWords253.here("Tap this row to type your key."),
                                    lastGood: claude.lastAnswered, problem: problem, lastWord: "Last answered",
                                    staleAfter: .infinity, timeless: true)
        return ConnectionRow(id: "claude", name: "Claude", icon: "icon-walk", colour: Theme.coach, state: state,
                             read: when(claude.isOn) { await ClaudeClient.shared.checkNow() })
    }

    // MARK: iCloud

    private var iCloudRow: ConnectionRow {
        let cloud = store.cloud
        var on = true
        let problem: ConnectionState.Problem?
        switch cloud.status {
        case .off:
            on = false
            problem = nil
        case .same, .noted:
            problem = nil
        case .working:
            problem = .passing(cloud.waitingWhy ?? "On its way between your devices. Nothing to do.")
        case .problem(let why):
            problem = .needsYou(why + (why.hasSuffix(".") ? "" : ".") + HereWords253.here(" Tap this row to see more."))
        case .waiting(let words, let needsYou):
            // 2.49: joined here, but not yet taken by iCloud — what waits, since when, and what he can do.
            let text = words + ". " + CloudUpload.detail(cloud.upload, since: cloud.uploadSince, now: Date(), device: Device.word)
            problem = needsYou ? .needsYou(text) : .passing(text)
        }
        let state = ConnectionState(isOn: on, offHint: "Sign in to iCloud in \(settingsApp), then open Triathlon again.",
                                    lastGood: cloud.lastMet, problem: problem, lastWord: "Same on all devices,",
                                    staleAfter: .infinity,
                                    neverWords: "Not met yet. The app meets iCloud by itself.")
        return ConnectionRow(id: "icloud", name: "iCloud · plan, diary and Coach chat between your devices", icon: "icon-cloud",
                             colour: Theme.plan, state: state, read: when(on) { await Self.meetICloud(cloud) })
    }

    /* "Sync now", then wait (at most ten seconds) until the meeting has said what came of it. */
    private static func meetICloud(_ cloud: PlanCloud) async {
        cloud.syncNow()
        for _ in 0..<33 {
            try? await Task.sleep(nanoseconds: 300_000_000)
            if cloud.status != .working { break }
        }
    }

    // MARK: Apple Health

    private var healthRow: ConnectionRow {
        let name = "Apple Health"
        // The Mac has no Apple Health, and an iPad's may hold nothing: the numbers then come from the iPhone, through iCloud.
        if Device.isMac || (!Device.isPhone && !health.inUse) {
            let state = ConnectionState(isOn: true, offHint: "", lastGood: health.shared?.writtenAt, lastWord: "Sent by your iPhone",
                                        staleAfter: 18 * 3600,
                                        neverWords: "Nothing from your iPhone yet. Open Triathlon on your iPhone, with Apple Health in use there.",
                                        staleWords: "These numbers come from your iPhone. Open Triathlon there and newer ones follow.")
            let cloud = store.cloud
            return ConnectionRow(id: "health", name: name + " · from your iPhone", icon: "icon-heart", colour: Theme.danger, state: state,
                                 read: when(true) { await Self.meetICloud(cloud) })
        }
        var on = health.inUse
        var hint = HereWords253.here("Tap this row to switch it on.")
        var problem: ConnectionState.Problem?
        switch health.status {
        case .unavailable:
            hint = "Apple Health is not on this \(Device.word)."
        case .denied:
            on = true
            problem = .needsYou("iOS did not let the app ask Apple Health. Allow it in the Health app › your picture › Apps › Triathlon.")
        case .unknown, .asked:
            break
        }
        if on, problem == nil {
            switch health.trouble {
            case .locked?:
                problem = .passing("Apple Health was locked, as it is while the \(Device.word) is locked. The app reads again when you open it.")
            case .notAllowed?:
                problem = .needsYou("Apple Health does not let the app read. Allow it in the Health app › your picture › Apps › Triathlon.")
            case .other?:
                problem = .passing("Apple Health did not answer. The app reads again when you open it.")
            case nil:
                if health.lastError != nil {
                    problem = .passing("Apple Health did not hand over your workouts last time. The app asks again when you open the log form.")
                }
            }
        }
        let state = ConnectionState(isOn: on, offHint: hint, lastGood: health.lastGoodRead, problem: problem,
                                    neverWords: "Not read yet. The app reads when you open it.",
                                    staleWords: "Not read for over a day. The app reads again when you open it.")
        return ConnectionRow(id: "health", name: name, icon: "icon-heart", colour: Theme.danger, state: state,
                             read: when(health.inUse) { await HealthImport.shared.readMorning() })
    }

    // MARK: weather

    private var weatherRow: ConnectionRow {
        let on = WeatherSwitch.isOn
        var problem: ConnectionState.Problem?
        if weather.placeRefused {
            problem = .needsYou("iOS does not let the app use your place. Allow it in \(settingsApp) › Triathlon › Location.")
        } else if weather.failed {
            problem = .passing("The forecast did not come. The app tries again by itself.")
        }
        let state = ConnectionState(isOn: on, offHint: "Switch it on in Settings › Weather.", lastGood: weather.lastGood, problem: problem,
                                    neverWords: "Not read yet. The app reads it when Today shows an outdoor session.",
                                    staleWords: "Not needed since then. The app reads it when Today shows an outdoor session.")
        let today = store.today
        return ConnectionRow(id: "weather", name: "Weather", icon: "icon-today", colour: Theme.season, state: state,
                             read: when(on) { await TodayWeatherModel.shared.refresh(day: today, now: true) })
    }

    // MARK: the gym sessions file from Workout Companion

    private var gymRow: ConnectionRow {
        var problem: ConnectionState.Problem?
        if gym.hasFolder {
            if gym.state == .noFile {
                problem = .passing("There is no gym sessions file in the chosen folder yet. It comes with your next session in Workout Companion.")
            } else if gym.failed {
                problem = .passing("The gym sessions file could not be read just now. The app reads again when you open Body.")
            }
        }
        // The file changes only when he trains at the gym: a week without a read is its ordinary rhythm.
        let state = ConnectionState(isOn: gym.hasFolder, offHint: HereWords253.here("Tap this row to choose its folder on the Garmin page."), lastGood: gym.lastGood,
                                    problem: problem, staleAfter: 7 * 86400,
                                    neverWords: "Not read yet. The app reads when you open Body.",
                                    staleWords: "Not read for over a week. The app reads again when you open Body.")
        let today = store.today
        return ConnectionRow(id: "gym", name: "Gym sessions from Workout Companion", icon: "icon-strength", colour: Theme.sportInk("strength"),
                             state: state, read: when(gym.hasFolder) { await GymReader.shared.read(today: today) })
    }

    // MARK: the notes from Magic Morning and Workout Companion (this iPhone only)

    private var notesRow: ConnectionRow {
        let on = neighbours.morningInstalled || neighbours.workoutsInstalled
        let problem: ConnectionState.Problem? = neighbours.readFailed
            ? .passing("The notes could not be read just now. The app reads again when you open it.") : nil
        let state = ConnectionState(isOn: on, offHint: HereWords253.here("Magic Morning and Workout Companion are not on this iPhone."),
                                    lastGood: neighbours.lastRead, problem: problem,
                                    neverWords: "Not read yet. The app reads when you open it.",
                                    staleWords: "Not read for over a day. The app reads again when you open it.")
        let today = store.today
        return ConnectionRow(id: "notes", name: "Notes from Magic Morning and Workout Companion", icon: "icon-pen", colour: Theme.progress,
                             state: state, read: when(on) { Neighbours.shared.cameToFront(today: today) })
    }

    // MARK: Dropbox (only while a plan in Dropbox is in use)

    private var dropboxRow: ConnectionRow {
        let name = "Dropbox"
        guard Dropbox.shared.isConnected, store.dropboxPath != nil else {
            // 2.50: not in use — said as Off, with where it is set up.
            let hint = Dropbox.shared.isConnected ? "No file in Dropbox is chosen yet."
                : store.planLivesHere ? HereWords253.here("Only needed for a copy outside this iPhone. Tap this row to connect.")
                : "Connect it in Settings, under Your plan."
            return ConnectionRow(id: "dropbox", name: name, icon: "icon-share", colour: Theme.plan,
                                 state: ConnectionState(isOn: false, offHint: hint), read: nil)
        }
        if store.planLivesHere {
            // The plan lives in the app: Dropbox only holds the spreadsheet copy, written after the plan changes.
            let problem: ConnectionState.Problem? = store.dropboxCopyProblem == nil ? nil
                : .passing("The spreadsheet copy could not be saved in Dropbox just now. The app tries again when you next open it.")
            let state = ConnectionState(isOn: true, offHint: "", lastGood: store.copiedToDropboxAt, problem: problem, lastWord: "Copy last saved",
                                        staleAfter: .infinity,
                                        neverWords: "No copy saved yet. The first comes soon after the plan next changes.")
            return ConnectionRow(id: "dropbox", name: name + " · spreadsheet copy of your plan", icon: "icon-share", colour: Theme.plan,
                                 state: state, read: when(true) { [store] in store.copyToDropboxNow() })
        }
        var problem: ConnectionState.Problem?
        let waiting = store.queue.count
        if waiting > 0 {
            problem = .passing("\(waiting) entr\(waiting == 1 ? "y waits" : "ies wait") on this iPhone to be sent to Dropbox. The app sends \(waiting == 1 ? "it" : "them") by itself.")
        } else if store.fromCache {
            problem = .passing(HereWords253.here("Dropbox could not be reached. The app shows the copy on this iPhone and tries again by itself."))
        }
        let state = ConnectionState(isOn: true, offHint: "", lastGood: store.readAt, problem: problem,
                                    neverWords: "Not read yet. The app reads when you open it.",
                                    staleWords: "Not read for over a day. The app reads again when you open it.")
        return ConnectionRow(id: "dropbox", name: name + " · your plan in Excel", icon: "icon-share", colour: Theme.plan, state: state,
                             read: when(true) { [store] in
                                 store.refresh()
                                 store.syncNow()
                                 try? await Task.sleep(nanoseconds: 1_500_000_000)
                             })
    }

    // MARK: Calendar and reminders

    private var calendarRow: ConnectionRow {
        if !Device.isPhone {
            // Written by the iPhone alone, into iCloud's calendars: nothing to switch on here.
            return ConnectionRow(id: "calendar", name: "Calendar · your Training calendar", icon: "icon-plan", colour: Theme.today,
                                 state: ConnectionState(isOn: false, offHint: "Kept by your iPhone; it shows here through iCloud."), read: nil)
        }
        var problem: ConnectionState.Problem?
        if calendar.enabled, calendar.status == .denied {
            problem = .needsYou("iOS is not letting the app write to your calendar. Allow it in the Settings app › Triathlon › Calendars.")
        } else if calendar.problem != nil {
            problem = .passing("The Training calendar could not be written just now. The app writes again when the plan next changes.")
        }
        let state = ConnectionState(isOn: calendar.enabled, offHint: HereWords253.here("Tap this row to switch it on."), lastGood: calendar.lastSync,
                                    problem: problem, lastWord: "Last written", staleAfter: .infinity,
                                    neverWords: "Not written yet. The app writes when the plan next changes.")
        return ConnectionRow(id: "calendar", name: "Calendar · your Training calendar", icon: "icon-plan", colour: Theme.today, state: state,
                             read: when(calendar.enabled) { [store] in
                                 TrainingCalendar.shared.refreshStatus()
                                 store.calendarChanged()
                                 try? await Task.sleep(nanoseconds: 800_000_000)
                             })
    }

    private var remindersRow: ConnectionRow {
        let on = reminders.settings.anyOn
        let problem: ConnectionState.Problem? = on && reminders.refused
            ? .needsYou("iOS does not let the app send reminders. Allow it in \(settingsApp) › Triathlon › Notifications.") : nil
        let state = ConnectionState(isOn: on, offHint: HereWords253.here("Tap this row to switch them on."), problem: problem, timeless: true)
        return ConnectionRow(id: "reminders", name: "Reminders", icon: "icon-clock", colour: Theme.settings, state: state,
                             read: when(on) { await ReminderCentre.shared.refreshStatus() })
    }

    #if DEBUG
    /* Invented rows, one in every state, for a picture. */
    private static func invented() -> [ConnectionRow] {
        let now = Date()
        func ago(_ hours: Double) -> Date { now.addingTimeInterval(-hours * 3600) }
        return [
            ConnectionRow(id: "garmin", name: "Garmin", icon: "icon-body", colour: Theme.body,
                          state: ConnectionState(isOn: true, offHint: "", lastGood: ago(96),
                                                 problem: .passing("Garmin did not answer. The app tries again by itself.")), read: nil),
            ConnectionRow(id: "claude", name: "Claude", icon: "icon-walk", colour: Theme.coach,
                          state: ConnectionState(isOn: true, offHint: "", lastGood: ago(20),
                                                 problem: .needsYou("Your Anthropic account has no credit left. Add credit at Anthropic."),
                                                 lastWord: "Last answered"), read: nil),
            ConnectionRow(id: "icloud", name: "iCloud · plan, diary and Coach chat between your devices", icon: "icon-cloud", colour: Theme.plan,
                          state: ConnectionState(isOn: true, offHint: "", lastGood: ago(0.1), lastWord: "Same on all devices,"), read: nil),
            ConnectionRow(id: "health", name: "Apple Health", icon: "icon-heart", colour: Theme.danger,
                          state: ConnectionState(isOn: true, offHint: "", lastGood: ago(1)), read: nil),
            ConnectionRow(id: "weather", name: "Weather", icon: "icon-today", colour: Theme.season,
                          state: ConnectionState(isOn: false, offHint: "Switch it on in Settings › Weather.")),
        ]
    }
    #endif
}

/* The row in Settings: one line that says how the connections stand, and leads to the page. */
struct ConnectionsSettingsEntry: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var garmin = GarminReader.shared
    @ObservedObject private var claude = ClaudeClient.shared
    @ObservedObject private var health = HealthImport.shared
    @State private var open: Bool = {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_CONNECTIONS_PAGE"] != nil
        #else
        return false
        #endif
    }()

    var body: some View {
        NavigationLink { ConnectionsPage() } label: {
            SettingsRow(title: "Connections", sub: Self.summary(ConnectionRows(store: store).all, now: Date()), chevron: true)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings-connections")
        .navigationDestination(isPresented: $open) { ConnectionsPage() }
    }

    /* "All read fine", "1 needs you", "2 not read lately. Nothing to do." */
    static func summary(_ rows: [ConnectionRow], now: Date) -> String {
        let marks = rows.map { $0.state.mark(now: now) }
        let needs = marks.filter { $0 == .needsYou }.count
        let notes = marks.filter { $0 == .note }.count
        if needs > 0 { return needs == 1 ? "1 needs you" : "\(needs) need you" }
        if notes > 0 { return "\(notes) not read lately. Nothing to do." }
        return "All read fine"
    }
}

struct ConnectionsPage: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var garmin = GarminReader.shared
    @ObservedObject private var claude = ClaudeClient.shared
    @ObservedObject private var health = HealthImport.shared
    @ObservedObject private var weather = TodayWeatherModel.shared
    @ObservedObject private var gym = GymReader.shared
    @ObservedObject private var neighbours = Neighbours.shared
    @ObservedObject private var calendar = TrainingCalendar.shared
    @ObservedObject private var reminders = ReminderCentre.shared
    @AppStorage(WeatherSwitch.key) private var weatherOn = true
    /* The rows being read again just now. */
    @State private var reading: Set<String> = []

    var body: some View {
        let now = Date()
        let rows = ConnectionRows(store: store).all
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(HereWords253.here("Everything the app reads from outside, and when it last did. Tap a row with › to set it up."))
                    .font(.footnote).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
                ForEach(rows) { row in
                    // 2.50 (T9): a row with a settings page of its own opens it; its chevron says so.
                    if ConnectionPages.opens(row.id) {
                        NavigationLink { ConnectionPages.page(row.id) } label: {
                            ConnectionRowView(row: row, now: now, reading: reading.contains(row.id), opens: true)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("connection-" + row.id)
                    } else {
                        ConnectionRowView(row: row, now: now, reading: reading.contains(row.id))
                    }
                }
                Button { readAll(rows) } label: {
                    Text(reading.isEmpty ? "Read all again" : "Reading…").font(.headline).frame(maxWidth: .infinity, minHeight: 40)
                }
                .buttonStyle(.borderedProminent).tint(Theme.mainButton)   // the main button is never grey
                .disabled(!reading.isEmpty)
                .accessibilityIdentifier("connections-read-all")
                .padding(.top, 4)

                SectionHeading(text: "The marks")
                VStack(alignment: .leading, spacing: 6) {
                    legend(.fine, "Read fine.")
                    legend(.note, "Not read lately, or a hiccup that passes. Nothing for you to do.")
                    legend(.needsYou, "Cannot read. Needs you: the line says what to do.")
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("connections-marks")
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle("Connections")
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Connections").font(.headline).foregroundStyle(Theme.text).accessibilityIdentifier("connections-title")
            }
        }
        .accessibilityIdentifier("connections-page")
        // Permissions may have changed in the Settings app meanwhile: asked of iOS, no network.
        .task {
            calendar.refreshStatus()
            await reminders.refreshStatus()
        }
    }

    private func legend(_ mark: ConnectionState.Mark, _ words: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            ConnectionMark(mark: mark).frame(width: 18)
            Text(words).font(.footnote).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
        }
    }

    /* Each source's own read, all at the same time; each row's wheel stops when its own read is done. */
    private func readAll(_ rows: [ConnectionRow]) {
        for row in rows {
            guard let read = row.read, !reading.contains(row.id) else { continue }
            reading.insert(row.id)
            Task { @MainActor in
                await read()
                reading.remove(row.id)
            }
        }
    }
}

/* The one mark of a row. Never without its words beside it. */
struct ConnectionMark: View {
    let mark: ConnectionState.Mark
    var body: some View {
        switch mark {
        case .fine:
            Circle().fill(Theme.today).frame(width: 10, height: 10)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
                .accessibilityHidden(true)
        case .needsYou:
            Circle().fill(Theme.danger).frame(width: 10, height: 10)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
                .accessibilityHidden(true)
        case .note:
            NotReadLatelyMark253()   // 2.53 lane find: the orange circle keeps one meaning; "not read lately" is a grey clock (KeySheet253.swift)
        case .off:
            Color.clear.frame(width: 10, height: 10).accessibilityHidden(true)
        }
    }
}

private struct ConnectionRowView: View {
    let row: ConnectionRow
    let now: Date
    let reading: Bool
    var opens = false

    var body: some View {
        let mark = row.state.mark(now: now)
        let lines = row.state.lines(now: now)
        HStack(alignment: .top, spacing: 10) {
            Glyph(name: row.icon, size: 22).foregroundStyle(row.colour).frame(width: 26).padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(row.name).font(.body.weight(.semibold)).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        if i == 0 {
                            if reading {
                                ProgressView().controlSize(.mini)
                            } else if mark != .off {
                                ConnectionMark(mark: mark)
                            }
                        }
                        Text(i == 0 && reading ? "Reading… " + line : line)
                            .font(.footnote)
                            .foregroundStyle(i > 0 && mark == .needsYou ? Theme.danger : Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Spacer(minLength: 0)
            if opens {
                Text("›").font(.title2).foregroundStyle(Theme.secondary).accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .contentShape(Rectangle())
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("connection-" + row.id)
        .accessibilityValue(reading ? "reading" : Self.spoken(mark))
    }

    private static func spoken(_ mark: ConnectionState.Mark) -> String {
        switch mark {
        case .fine: return "Read fine"
        case .note: return "Not read lately, nothing to do"
        case .needsYou: return "Needs you"
        case .off: return "Off"
        }
    }
}

/*
 * 2.49 — the grey line on Today under the morning numbers, only while Garmin is switched on and was not
 * read properly for more than 24 hours: "Garmin not read since Thursday. Tap to see why." A tap opens
 * the Connections page. Reads nothing itself. DEBUG: AMSWS_GARMIN_OLD=30 (hours) shows it.
 */
struct GarminOldLine: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var reader = GarminReader.shared
    @State private var open = false

    var body: some View {
        if let words = ConnectionState.garminOldLine(on: reader.keySaved, lastGood: reader.lastGoodRead, now: Date()) {
            Button { open = true } label: {
                Text(words).font(.caption).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 2)
            .padding(.top, 2)
            .accessibilityIdentifier("today-garmin-old")
            .sheet(isPresented: $open) {
                NavigationStack {
                    ConnectionsPage()
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { open = false }
                                    .keyboardShortcut(.cancelAction)
                                    .accessibilityIdentifier("connections-done")
                            }
                        }
                }
                .environmentObject(store)
            }
        }
    }
}
