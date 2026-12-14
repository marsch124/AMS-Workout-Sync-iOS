import SwiftUI
import UniformTypeIdentifiers
import WorkoutCore

/*
 * Settings, in the order they matter: which plan the app is reading and
 * writing, what is still on its way, then the rest.
 *
 * He found "Choose plan" beside "Choose in Files" confusing, and the buttons
 * too big beside the headings. So there is one way to pick the plan once
 * Dropbox is connected — the Files picker only remains as a read-only way in
 * before that — and the buttons are small text buttons on the row they act
 * on, with one prominent button per screen at most.
 */
struct SettingsView: View {
    @Binding var path: NavigationPath
    @EnvironmentObject var store: Store
    @State private var picking = false
    @State private var browsing = false
    @State private var connecting = false
    @State private var problem: String?
    @State private var movingIn = false
    @State private var copyURL: URL?
    @State private var confirmGoBack = false
    @State private var openICloud: Bool = {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_CLOUD_PAGE"] != nil
        #else
        return false
        #endif
    }()

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Settings").font(.largeTitle.weight(.bold)).foregroundStyle(Theme.text).padding(.top, 12)
                        .accessibilityIdentifier("settings-title")

                    SectionHeading(text: "Your plan")
                    // First: whether the plan is the same on all his devices.
                    NavigationLink { ICloudPage() } label: { ICloudRow() }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("settings-icloud")
                    if store.planLivesHere {
                        appHomeRows
                    } else if !Device.isPhone {
                        // The iPad and the Mac take the plan from iCloud: no Excel, no Dropbox here.
                        SettingsRow(title: "Not on this \(Device.word) yet",
                                    sub: "Your plan arrives from iCloud by itself. Today says what it is waiting for.")
                            .accessibilityIdentifier("plan-from-icloud")
                    } else if Dropbox.shared.isConnected {
                        SettingsRow(title: store.fileName.isEmpty ? "No plan chosen yet" : store.fileName,
                                    sub: planLine,
                                    action: store.dropboxPath == nil ? nil : ("Change", { browsing = true }))
                        if store.dropboxPath == nil {
                            Button("Choose your plan in Dropbox") { browsing = true }
                                .settingsButton(tint: Theme.today, filled: true)
                        } else {
                            // Quiet, and under the Change button: the app reads the
                            // plan by itself, so this is only for the impatient minute
                            // after an edit in Excel.
                            HStack {
                                Spacer()
                                Button("Read it again now") { store.refresh() }
                                    .font(.caption).buttonStyle(.plain).foregroundStyle(Theme.secondary)
                                    .accessibilityIdentifier("settings-read-again")
                            }
                        }
                    } else {
                        SettingsRow(title: "Not connected to Dropbox",
                                    sub: "Connect, and the app reads your plan from Dropbox and writes your logging into it.")
                        Button(connecting ? "Connecting…" : "Connect Dropbox") { Task { await connect() } }
                            .settingsButton(tint: Theme.today, filled: true)
                            .disabled(connecting)
                        Button("Or open a copy from Files, read only") { picking = true }
                            .settingsButton(tint: Theme.secondary)
                        if !store.fileName.isEmpty {
                            SettingsRow(title: store.fileName, sub: "Read only · " + readLine)
                        }
                    }
                    if !store.planLivesHere, store.view != nil, Device.isPhone {
                        SettingsRow(title: "Move the plan into this app",
                                    sub: "Now the plan lives in the Excel file in Dropbox.",
                                    action: ("Start", { movingIn = true }), actionID: "plan-move-in")
                    }
                    if let problem = problem ?? store.lastProblem {
                        Text(problem).font(.footnote).foregroundStyle(Theme.danger)
                    }

                    if Device.isPhone, Dropbox.shared.isConnected, !(store.planLivesHere && store.queue.isEmpty) {
                        SectionHeading(text: "Waiting to sync")
                        if store.queue.isEmpty {
                            SettingsRow(title: "Nothing waiting",
                                        sub: store.syncing ? "Sending…" : "Everything logged on this phone is in Dropbox")
                        } else {
                            ForEach(store.queue) { q in
                                SettingsRow(title: q.extra.map { Extras.activity($0.activity).label
                                                + ($0.editing == nil ? " · extra" : " · extra, adjusted") } ?? q.title,
                                            sub: Dates.short(q.dayKey) + " · " + (q.lastError ?? "waiting"),
                                            action: ("Discard", { store.discard(q.id) }))
                            }
                            Button(store.syncing ? "Sending…" : "Send now") { store.syncNow() }
                                .settingsButton(tint: Theme.today)
                                .disabled(store.syncing)
                        }
                    }

                    // What the app made of the sheet, in one grey line: it matters
                    // only when something looks wrong, so it no longer takes a
                    // heading and two cards to say it.
                    if !store.planLivesHere, let mapping = store.mapping {
                        Text("\(mapping.sheets.joined(separator: ", ")) · \(store.plan.count) sessions · \(mapping.units.duration) and \(mapping.units.distance) · done is written \(mapping.doneValue)")
                            .font(.caption).foregroundStyle(Theme.secondary)
                            .padding(.horizontal, 2)
                    }

                    SectionHeading(text: "Your zones").id("zones")
                    NavigationLink { ZonesView() } label: {
                        SettingsRow(title: zonesTitle, sub: zonesSub, chevron: true)
                    }
                    .buttonStyle(.plain)

                    SectionHeading(text: "Colours and shapes")
                    VStack(alignment: .leading, spacing: 10) {
                        WeekKey(days: [])
                        Text("Also one tap away: tap the This week card on Today.").font(.caption).foregroundStyle(Theme.secondary)
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))

                    SectionHeading(text: "Extra workouts")
                    NavigationLink { ExtrasListView() } label: {
                        SettingsRow(title: "\(store.allExtras.count) recorded",
                                    sub: "Walks, yoga, breathing — everything outside the plan, newest first", chevron: true)
                    }
                    .buttonStyle(.plain)

                    SectionHeading(text: "Race and kit")
                    NavigationLink { RacePage() } label: {
                        SettingsRow(title: "Race", sub: "Your plan for the day, fuel and kit list", chevron: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings-race")
                    NavigationLink { GearPage() } label: {
                        SettingsRow(title: "Shoes and bikes", sub: "Kilometres on each, counted from your logged sessions", chevron: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings-gear")

                    SectionHeading(text: "Photos").id("photos")
                    PhotoSettings()

                    SectionHeading(text: "Apple Health")
                    HealthSettings()

                    SectionHeading(text: "Garmin")
                    GarminSettingsEntry()
                    SleepNeedEntry()

                    SectionHeading(text: "Claude")
                    ClaudeSettingsEntry()

                    // 2.49: every outside source on one page — when each was last read, and why not.
                    SectionHeading(text: "Connections")
                    ConnectionsSettingsEntry()

                    TodayNoteSettingsRow()

                    SectionHeading(text: "Reminders")
                    NavigationLink { RemindersSettingsView() } label: {
                        SettingsRow(title: "Reminders", sub: ReminderCentre.shared.settings.anyOn ? "On \u{2014} evening, Sunday, missed session" : "Off \u{2014} evening, Sunday, missed session", chevron: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings-reminders-row")

                    WeatherSettingsSection()

                    SectionHeading(text: "Calendar").id("calendar")
                    if Device.isPhone {
                        CalendarSettings()
                    } else {
                        // Written by the iPhone alone, into iCloud's calendars: it shows here already.
                        SettingsRow(title: "Kept by your iPhone",
                                    sub: "The Training calendar is written by your iPhone and appears in Calendar on this \(Device.word) through iCloud.")
                            .accessibilityIdentifier("calendar-on-iphone")
                    }

                    if Device.isPhone {
                    SectionHeading(text: "Dropbox")
                    if Dropbox.shared.isConnected {
                        // Disconnecting strands anything still waiting: it is kept
                        // on the phone, but nothing can be sent until he connects
                        // and picks the plan again. Say so before he presses it.
                        let waiting = store.queue.count
                        SettingsRow(title: Dropbox.shared.account.isEmpty ? "Connected" : Dropbox.shared.account,
                                    sub: store.planLivesHere ? "Only needed for going back to Excel." : waiting == 0
                                        ? "The app can read and write only the files you point it at."
                                        : "The app can read and write only the files you point it at. \(waiting) entr\(waiting == 1 ? "y is" : "ies are") still waiting to be sent — disconnecting keeps them on this phone, but nothing goes to Dropbox until you connect and choose the plan again.",
                                    action: ("Disconnect", {
                                        Dropbox.shared.disconnect()
                                        store.dropboxPath = nil
                                    }))
                    } else if store.planLivesHere {
                        SettingsRow(title: "Not connected", sub: "Only needed for going back to Excel.",
                                    action: ("Connect", { Task { await connect() } }))
                    } else {
                        SettingsRow(title: "Not connected", sub: "Use Connect Dropbox above.")
                    }
                    }

                    SectionHeading(text: "This app")
                    NavigationLink { GuideView() } label: {
                        SettingsRow(title: "How this works", sub: "Every part of the app in a picture and a few lines", chevron: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings-how-it-works")
                    // 2.28: the course, outside the app — no chevron (a chevron opens a page in the app); the line says so.
                    Button { UIApplication.shared.open(CourseLink.url) } label: {
                        SettingsRow(title: CourseLink.title, sub: CourseLink.sub)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings-course")
                    NavigationLink { WhatsNewView() } label: {
                        SettingsRow(title: "What’s new", sub: "AMS Triathlon Training \(version)", chevron: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings-whats-new")
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
            .background(Theme.bg.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $openICloud) { ICloudPage() }
            #if DEBUG
            .onAppear {
                DebugScrollOffset.applyFromEnvironment()
                // A screenshot of one section, far down the page.
                if let id = ProcessInfo.processInfo.environment["AMSWS_SCROLL"] {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { proxy.scrollTo(id, anchor: .top) }
                }
            }
            #endif
            }
        }
        .workbookPicker(isPresented: $picking)
        .sheet(item: $copyURL) { url in ShareSheet(items: [url]) }
        .sheet(isPresented: $movingIn) {
            NavigationStack { MoveInView() }.environmentObject(store)
        }
        .confirmationDialog("Go back to Excel?", isPresented: $confirmGoBack, titleVisibility: .visible) {
            Button("Go back", role: .destructive) { store.goBackToExcel() }
            Button("Stay in the app", role: .cancel) {}
        }
        .sheet(isPresented: $browsing) {
            DropboxBrowser(path: "") { file in
                browsing = false
                store.chooseDropbox(file)
            }
        }
    }

    /* The "Your plan" section once the plan lives in this app: nothing about the workbook. */
    @ViewBuilder
    private var appHomeRows: some View {
        let copies = store.safetyCopies
        SettingsRow(title: Device.isPhone ? "Lives in this app" : (store.cloud.status == .off ? "Lives in this app — iCloud is off" : "Lives in this app and in iCloud"), sub: homeSub)
            .accessibilityIdentifier("plan-home")
        NavigationLink { SafetyCopiesView() } label: {
            SettingsRow(title: "Safety copies",
                        sub: copies.count == 0 ? "none yet \u{2014} the first is made the next time the plan changes"
                            : "\(copies.count) day\(copies.count == 1 ? "" : "s"), newest " + (copies.newest.map(Self.dayKeyShort) ?? ""),
                        chevron: true)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("plan-safety")
        SettingsRow(title: "Spreadsheet copy",
                    sub: store.lastSpreadsheetCopy.map { "last " + Self.dayMonth($0) } ?? "none yet — the first is made with the next change",
                    action: ("Save a copy now", { copyURL = store.spreadsheetCopy() }), actionID: "plan-copy")
        Text("A copy is also saved every week in Files › On My \(Device.word) › Triathlon.")
            .font(.caption).foregroundStyle(Theme.secondary).padding(.horizontal, 2)
        if Device.isPhone {
            SettingsRow(title: "Copy in Dropbox", sub: dropboxCopyLine)
                .accessibilityIdentifier("plan-dropbox-copy")
            Text("A spreadsheet named \u{201C}Triathlon plan from the app\u{201D}, saved beside your Excel file. It is a copy outside this phone.")
                .font(.caption).foregroundStyle(Theme.secondary).padding(.horizontal, 2)
        }
        if store.canChangePlan {
            // 2.19, his pick: the Thursday rides row and its page are gone — the 29 rides are in the plan,
            // and their one Undo stays in Changes to the plan (Core's ThursdayRides keeps their fixed keys).
            NavigationLink { MobilityStrengthView() } label: {
                SettingsRow(title: "Mobility and strength", sub: "Mobility Mon \u{00B7} Wed \u{00B7} Fri, strength Tue \u{00B7} Thu, 30 min each", chevron: true)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("plan-mobility-strength")
        }
        NavigationLink { DrillCardsPage() } label: {
            SettingsRow(title: "Drill cards", sub: "\(DrillCards.all.count) swim, strength and mobility cards \u{2014} a drawing and three steps each", chevron: true)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings-drill-cards")
        NavigationLink { FavouritesSettingsView() } label: {
            SettingsRow(title: "Favourite sessions", sub: "\(FavouritesShelf.list.count) kept \u{2014} fill the New session page in one tap", chevron: true)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings-favourites")
        NavigationLink { PlanChangesView() } label: {
            SettingsRow(title: "Changes to the plan", sub: "\(store.planChanges.count) so far", chevron: true)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("plan-changes")
        if store.canChangePlan {
            NavigationLink { SuggestionsSettingsView() } label: {
                SettingsRow(title: "Suggestions", sub: SuggestionKeeper.shared.keep.isOn ? "On \u{2014} the app suggests, you decide" : "Off", chevron: true)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings-suggestions")
        }
        AwaySettingsRow()
        WeekShapeSettingsRow()
        PlanMakerRow()
        if store.canGoBack, let until = store.canGoBackUntil {
            SettingsRow(title: "Go back to Excel",
                        sub: "Possible until \(Self.dayMonthYear(until)). Writes the plan as it is now into the Excel file in Dropbox.",
                        action: ("Go back to Excel", { confirmGoBack = true }), actionID: "plan-go-back")
        } else if store.goBackClosed {
            // Going back would leave the iPad or Mac with a plan nobody writes any more.
            Text("Your iPad or Mac uses this plan too — a spreadsheet copy is the way out.")
                .font(.footnote).foregroundStyle(Theme.secondary).padding(.horizontal, 2)
                .accessibilityIdentifier("plan-go-back-closed")
        } else if store.goBackWaits {
            // Until iCloud has been checked, an iPad or Mac may use this plan without the iPhone knowing.
            Text("Going back to Excel is offered once iCloud has checked whether your iPad or Mac uses this plan too.")
                .font(.footnote).foregroundStyle(Theme.secondary).padding(.horizontal, 2)
                .accessibilityIdentifier("plan-go-back-waits")
        }
        if let why = store.homeProblem {
            Text(why).font(.footnote).foregroundStyle(Theme.danger).accessibilityIdentifier("plan-problem")
        }
    }

    /* "since 25 Nov 2026 · 310 training sessions · 40 rest days · 12 extra workouts", counted from the book. */
    private var homeSub: String {
        var parts: [String] = []
        if let at = store.switchedAt { parts.append("since " + Self.dayMonthYear(at)) }
        if let book = store.book {
            let rest = book.sessions.filter { $0.discipline.id == "rest" }.count
            parts.append("\(book.sessions.count - rest) training sessions")
            parts.append("\(rest) rest days")
            parts.append("\(book.extras.count) extra workouts")
        }
        return parts.joined(separator: " · ")
    }

    /* When the copy outside this phone was last written, or why there is none. */
    private var dropboxCopyLine: String {
        guard Dropbox.shared.isConnected, store.dropboxCopyPath != nil else {
            return "Dropbox is not connected, so there is no copy outside this phone"
        }
        if let why = store.dropboxCopyProblem { return "Could not be saved just now (\(why)). It will try again when you next open the app." }
        guard let at = store.copiedToDropboxAt else { return "The first comes soon after the plan next changes" }
        return "last " + Self.dayMonth(at) + ", " + at.formatted(date: .omitted, time: .shortened)
    }

    private static func format(_ pattern: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.dateFormat = pattern
        return f
    }
    private static let dmyFormat = format("d MMM yyyy")
    private static let dmFormat = format("d MMM")
    static func dayMonthYear(_ d: Date) -> String { dmyFormat.string(from: d) }
    static func dayMonth(_ d: Date) -> String { dmFormat.string(from: d) }
    static func dayKeyShort(_ key: String) -> String {
        let f = format("yyyy-MM-dd")
        return f.date(from: key).map(dayMonth) ?? key
    }

    private var planLine: String {
        guard store.dropboxPath != nil else { return "Pick the workbook the app should log into" }
        let isTest = store.fileName.lowercased().contains("test")
        return (isTest ? "TEST COPY · " : "") + readLine
    }

    private var readLine: String {
        guard let at = store.readAt else { return "Not read yet" }
        let prefix = store.fromCache ? "Copy on this phone, read " : "Read "
        if Date().timeIntervalSince(at) < 60 { return prefix + "just now" }
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .full
        return prefix + f.localizedString(for: at, relativeTo: Date())
    }

    /* "LTHR 156 bpm · CSS 114 sec/100 m · Weight 74 kg" (invented) — the sheet's own labels, shortened. */
    private var zonesTitle: String {
        guard let z = store.zones else { return "No zones sheet in this workbook" }
        let known = z.current.filter { !$0.value.isEmpty }
        if known.isEmpty { return "No test entered yet" }
        return known.map { row in
            let parts = row.label.split(separator: "(", maxSplits: 1)
            let name = parts.first.map { String($0).trimmingCharacters(in: .whitespaces) } ?? row.label
            let unit = parts.count > 1 ? " " + String(parts[1]).replacingOccurrences(of: ")", with: "").trimmingCharacters(in: .whitespaces) : ""
            return name + " " + row.value + unit
        }.joined(separator: " · ")
    }

    private var zonesSub: String {
        guard let z = store.zones else { return "The app reads the Test Results & Zones sheet for what Z2 means. This workbook has none." }
        return (z.latestTest.isEmpty ? "" : "From " + z.latestTest + ". ") + "Tap a session’s Z2 or Z4–Z5 for what it means for you."
    }

    private var version: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(v) (\(b))"
    }

    private func connect() async {
        connecting = true
        problem = nil
        do {
            _ = try await Dropbox.shared.connect()
            browsing = true
        } catch DropboxError.cancelled {
        } catch {
            problem = error.localizedDescription
        }
        connecting = false
    }
}

/*
 * One size for every button on this screen, and it is the smallest of the
 * three he had: the photo buttons' size. He asked twice — first that they all
 * match, then that they all be the small one. Nothing here decides its own
 * size any more.
 */
extension View {
    /* The same small size, but full colour with white words: the one main button of a page. */
    func mainSmallButton() -> some View {
        font(.caption.weight(.semibold))
            .buttonStyle(.borderedProminent)
            .controlSize(.mini)
            .tint(Theme.mainButton)
    }

    func settingsButton(tint: Color, filled: Bool = false) -> some View {
        font(.caption.weight(.semibold))
            .buttonStyle(.bordered)
            .controlSize(.mini)
            .tint(tint)
            .modifier(FilledSettingsButton(on: filled, tint: tint))
    }
}

/* The one or two that start something carry their colour; the size is the same. */
struct FilledSettingsButton: ViewModifier {
    let on: Bool
    let tint: Color
    func body(content: Content) -> some View {
        if on {
            content.buttonStyle(.borderedProminent).controlSize(.mini).tint(tint)
        } else {
            content
        }
    }
}

/* A row with a title, a grey line under it and, at most, one small button on the right. */
struct SettingsRow: View {
    /* Buttons that take something away are red; every other one is green. */
    static let takesAway: Set<String> = ["Disconnect", "Discard", "Stop", "Take them out", "Go back to Excel"]

    let title: String
    let sub: String
    var action: (String, () -> Void)? = nil
    var chevron = false
    var actionID: String? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(Theme.text)
                Text(sub).font(.footnote).foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 0)
            if let action {
                Button(action.0, action: action.1)
                    .settingsButton(tint: SettingsRow.takesAway.contains(action.0) ? Theme.danger : Theme.today)
                    .accessibilityIdentifier(actionID ?? "settings-row-action")
            }
            if chevron {
                Text("›").font(.title2).foregroundStyle(Theme.secondary)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
    }
}

extension View {
    func workbookPicker(isPresented: Binding<Bool>) -> some View {
        modifier(WorkbookPicker(isPresented: isPresented))
    }
}

struct WorkbookPicker: ViewModifier {
    @EnvironmentObject var store: Store
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content.fileImporter(
            isPresented: $isPresented,
            allowedContentTypes: [UTType("org.openxmlformats.spreadsheetml.sheet") ?? .data],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first { store.choose(url) }
        }
    }
}


/* Settings → iCloud's row: the dot, its words, and when the devices last met. */
struct ICloudRow: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let status = store.cloud.status
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("iCloud").font(.body.weight(.semibold)).foregroundStyle(Theme.text)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    StatusDot(status: status)
                    Text(line(status)).font(.footnote).foregroundStyle(Theme.secondary)
                }
            }
            Spacer(minLength: 0)
            Text("›").font(.title2).foregroundStyle(Theme.secondary)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .accessibilityElement(children: .combine)
    }

    private func line(_ status: SyncStatus) -> String {
        if case .same(let at?) = status { return status.words + " · " + WaitingForPlanView.when(at) }
        return status.words
    }
}

struct HealthSettings: View {
    @ObservedObject private var health = HealthImport.shared

    var body: some View {
        state
        // What the app is actually given, in his own words rather than mine:
        // when a run is in the Health app but the form says there is none,
        // this line says which of the two is true (2026-09-29).
        if health.inUse { HealthToday() }
    }

    @ViewBuilder
    private var state: some View {
        if Device.isMac {
            // No Apple Health on a Mac: the iPhone's numbers are shown, and there is nothing to connect.
            SettingsRow(title: "From your iPhone",
                        sub: "Apple Health lives on your iPhone; its numbers arrive from there"
                            + (health.shared.map { " — " + $0.asOfWords() + "." } ?? "."))
                .accessibilityIdentifier("health-from-iphone")
        } else {
        switch health.status {
        case .unavailable:
            SettingsRow(title: "Not available on this device", sub: "Apple Health is iPhone only.")
        case .asked where health.enabled:
            SettingsRow(title: "In use",
                        sub: "The log form offers the day’s workouts from Health to fill the boxes. Health is only read, never written.",
                        action: ("Stop", { health.enabled = false }))
            Text("Stop means the app never asks Health for anything again. To also take the permission away, open the Health app → your picture → Apps → Triathlon.")
                .font(.caption).foregroundStyle(Theme.secondary)
            Button("Open the Health app") {
                if let url = URL(string: "x-apple-health://") { UIApplication.shared.open(url) }
            }
            .settingsButton(tint: Theme.today)
        case .asked:
            SettingsRow(title: "Not in use",
                        sub: "The app does not read Health. The permission may still be granted in the Health app.",
                        action: ("Use again", { health.enabled = true }))
        case .denied:
            SettingsRow(title: "Could not ask", sub: "iOS did not let the app ask for access. Open the Health app → your picture → Apps → Triathlon.")
        case .unknown:
            SettingsRow(title: "Not connected",
                        sub: "Let the app read your workouts, heart rate and distances, and the log form can fill itself from what your Garmin sent to Health. Optional.",
                        action: ("Connect", { Task { await health.requestAccess(); health.enabled = true } }))
        }
        }
    }
}

/*
 * What Health hands over, behind a toggle: today under its own heading, then
 * yesterday under its own (his ask, 2026-09-30).
 *
 * iOS never tells an app whether reading was granted: a refused read looks
 * exactly like an empty day. So the app shows what it was given, and the
 * difference between "nothing there" and "nothing allowed" is one glance at
 * the Health app away. Yesterday is here because that is usually the day in
 * question — a line that knew only about today said "nothing" on a rest
 * morning and taught him nothing.
 */
struct HealthToday: View {
    @EnvironmentObject var store: Store
    // Observed, so the night's rows fill in when the reading finishes.
    @ObservedObject private var healthNow = HealthImport.shared
    @State private var open = false
    @State private var today: [HealthWorkout]?
    @State private var yesterday: [HealthWorkout]?
    @State private var probe: HealthImport.Probe?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // A disclosure, not a switch: this shows and hides a piece of
            // reading, it does not turn anything on. A switch here also sat
            // directly under In use / Stop and read as if it controlled Health
            // itself — he asked whether it was right, and it was not
            // (2 October 2026). The chevron is the one the Settings rows use.
            Button {
                withAnimation(.easeInOut(duration: 0.15)) { open.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Text("What Health hands over")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.text)
                    Spacer(minLength: 0)
                    Text("›")
                        .font(.title2)
                        .foregroundStyle(Theme.secondary)
                        .rotationEffect(.degrees(open ? 90 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("health-what")
            .accessibilityLabel("What Health hands over")
            .accessibilityValue(open ? "showing" : "hidden")

            if open {
                day("WHAT APPLE HEALTH HAS TODAY", today, name: "health-today")
                day("WHAT APPLE HEALTH HAD YESTERDAY", yesterday, name: "health-yesterday")
                nightRows
                if let probe {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Asked at " + probe.at.formatted(date: .omitted, time: .standard)
                             + " · last seven days: \(probe.lastWeek) · anything at all: \(probe.anyAtAll)")
                            .font(.caption).foregroundStyle(Theme.secondary)
                            .accessibilityIdentifier("health-probe")
                        Text(probe.asked).font(.caption).foregroundStyle(Theme.secondary)
                        if let error = probe.error {
                            Text("Health said: " + error).font(.caption).foregroundStyle(Theme.danger)
                                .accessibilityIdentifier("health-error")
                        }
                    }
                }
                if (today?.isEmpty ?? false) && (yesterday?.isEmpty ?? false) {
                    Text("Nothing at all means the app is not being given your workouts. Switch the rows on in Health → your picture → Apps → Triathlon — and if they are already on, press Ask iOS again.")
                        .font(.caption).foregroundStyle(Theme.secondary)
                }
                HStack(spacing: 8) {
                    // Plain words: one re-reads the data, the other re-opens the
                    // permission question — and the second only shows itself when
                    // there is nothing coming through, which is the only time it
                    // is any use ("why would I have that there permanently?").
                    Button("Read Health again") { Task { await load() } }
                        .settingsButton(tint: Theme.secondary)
                        .accessibilityIdentifier("health-today-again")
                    if (today?.isEmpty ?? false) && (yesterday?.isEmpty ?? false) {
                        Button("Ask iOS for access") {
                            Task { await HealthImport.shared.requestAccess(); HealthImport.shared.enabled = true; await load() }
                        }
                        .settingsButton(tint: Theme.today)
                        .accessibilityIdentifier("health-ask-ios")
                    }
                }
            }
        }
        .padding(.top, 2)
        .task(id: store.today) { await load() }
    }

    /*
     * The three numbers Today opens with, each one said plainly — a value, or
     * that Health has none. Today hides the line when it has nothing, which
     * left him unable to tell "not allowed" from "nothing there"; this is the
     * place to look (27 October 2026).
     */
    @ViewBuilder
    private var nightRows: some View {
        let m = healthNow.morning
        VStack(alignment: .leading, spacing: 4) {
            Text("WHAT APPLE HEALTH HAS FOR THE NIGHT")
                .font(.caption.weight(.bold)).tracking(0.8).foregroundStyle(Theme.secondary)
            night("Sleep", m.sleepHours.map { String(format: "%.1f hours", $0) }, name: "sleep",
                  none: "none since 6 pm yesterday")
            // With the normal beside it and how many days it stands on, so he
            // can judge the trend on Today for himself (28 October 2026).
            night("Resting heart rate", m.restingHR.map { "\(Int($0.rounded())) bpm" + normal(m.restingHRNormal, m.restingDays) },
                  name: "resting")
            night("HRV", m.hrv.map { "\(Int($0.rounded())) ms" + normal(m.hrvNormal, m.hrvDays) }, name: "hrv")
            if m.isEmpty {
                Text("Garmin Connect shares sleep with Apple Health once you switch it on there (Garmin Connect → Settings → Connected Apps → Apple Health). It does not appear to share HRV, and resting heart rate is not confirmed. If Health itself shows nothing, so does this app.")
                    .font(.caption).foregroundStyle(Theme.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func normal(_ normal: Double?, _ days: Int) -> String {
        guard let normal else { return " · no normal yet (\(days) of \(Fortnight.daysNeeded) days)" }
        return " · normal \(Int(normal.rounded())) over \(days) days"
    }

    private func night(_ name: String, _ value: String?, name id: String, none: String = "none in Health") -> some View {
        HStack(spacing: 6) {
            Text(name).font(.caption).foregroundStyle(Theme.text)
            Spacer(minLength: 0)
            Text(value ?? none).font(.caption)
                .foregroundStyle(value == nil ? Theme.secondary : Theme.text)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("night-" + id)
    }

    @ViewBuilder
    private func day(_ heading: String, _ workouts: [HealthWorkout]?, name: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(heading).font(.caption.weight(.bold)).tracking(0.8).foregroundStyle(Theme.secondary)
            if let workouts {
                if workouts.isEmpty {
                    Text("Nothing.").font(.caption).foregroundStyle(Theme.secondary)
                        .accessibilityIdentifier(name + "-none")
                } else {
                    ForEach(workouts) { w in
                        Text(w.typeName + " · " + w.summary + " · " + w.source)
                            .font(.caption).foregroundStyle(Theme.text)
                            .accessibilityIdentifier(name + "-row")
                    }
                }
            } else {
                Text("Asking Health…").font(.caption).foregroundStyle(Theme.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func load() async {
        today = await HealthImport.shared.workouts(on: store.today)
        yesterday = await HealthImport.shared.workouts(on: PlanView.addDays(store.today, -1))
        probe = await HealthImport.shared.probe()
        await HealthImport.shared.readMorning()
    }
}

/*
 * The plan in the Calendar app. One button in, one button out; the hour the
 * day's first session starts at is the only setting.
 */
struct CalendarSettings: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var cal = TrainingCalendar.shared
    @State private var start = Date()

    var body: some View {
        if cal.enabled && cal.status == .granted {
            SettingsRow(title: "\(cal.count) sessions and rest days in your Training calendar",
                        sub: updatedLine,
                        action: ("Take them out", { cal.disable() }))
            VStack(alignment: .leading, spacing: 10) {
                Picker("How", selection: Binding(get: { cal.allDay }, set: { cal.allDay = $0; store.calendarChanged() })) {
                    Text("At a time").tag(false)
                    Text("All day").tag(true)
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("calendar-kind")
                if !cal.allDay {
                    HStack {
                        Text("The day’s first session starts at").font(.subheadline).foregroundStyle(Theme.text)
                        Spacer()
                        DatePicker("", selection: $start, displayedComponents: .hourAndMinute).labelsHidden().tint(Theme.today)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
            .onAppear { start = Self.date(minutes: cal.startMinutes); cal.refreshStatus() }
            .onChange(of: start) { _, d in
                let m = Self.minutes(d)
                if m != cal.startMinutes { cal.startMinutes = m; store.calendarChanged() }
            }
            Text(cal.allDay
                 ? "Every session from today to the end of the plan, as an all-day event on its day — the heading carries the sport and its length. The Training calendar is the app’s own: from today onwards it holds the plan and nothing else, and Take them out removes the calendar."
                 : "Every session from today to the end of the plan, each as long as it is planned, one after the other on a day with two; a rest day is an all-day event. Six in the morning stays six in the morning wherever the phone is. The Training calendar is the app’s own: from today onwards it holds the plan and nothing else, and Take them out removes the calendar.")
                .font(.caption).foregroundStyle(Theme.secondary)
        } else if cal.status == .denied {
            SettingsRow(title: "Not allowed",
                        sub: "iOS is not letting the app write to your calendar. Settings → Apps → Triathlon → Calendars → Full Access.")
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            .settingsButton(tint: Theme.today)
        } else {
            SettingsRow(title: "Not in your calendar",
                        sub: "Put every session from today onwards into a Training calendar at 06:00, each as long as it is planned, and keep them right when sessions move.",
                        action: ("Put them in", { Task { await cal.enable(); store.calendarChanged() } }))
        }
        if let p = cal.problem {
            Text(p).font(.footnote).foregroundStyle(Theme.danger)
        }
    }

    private var updatedLine: String {
        if cal.busy { return "Updating…" }
        guard let at = cal.lastSync else { return "Not written yet" }
        if Date().timeIntervalSince(at) < 60 { return "Updated just now · from today to the end of the plan" }
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .full
        return "Updated " + f.localizedString(for: at, relativeTo: Date()) + " · from today to the end of the plan"
    }

    static func date(minutes: Int) -> Date {
        Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
    }

    static func minutes(_ date: Date) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 6) * 60 + (c.minute ?? 0)
    }
}
