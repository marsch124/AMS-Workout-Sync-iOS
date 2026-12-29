import SwiftUI
import WorkoutCore

/*
 * The Sessions page.
 *
 * 2.53 (his picks, 24 Dec 2026):
 *  - "Week, Month and Year pages" on the iPhone: under the heading the switch List · Week · Month · Year
 *    (PhonePlan253.swift, YearView). On the wide layout the switch belongs to the page around this list
 *    (PlanPage), so `embedded` leaves it out here.
 *  - "Four filters in a row": Upcoming · Done · Missed · All side by side, each with its count.
 *  - Print, Table and + Session moved into one "More" menu at the top right; "Key" stands beside it.
 *  - "One Change button": a session of today or later carries "Change" on its card.
 */
struct PlanTab: View {
    @Binding var path: NavigationPath
    /* The wide layout's List view: the page around it draws the switch. */
    var embedded = false
    @EnvironmentObject var store: Store
    @ObservedObject private var claude = ClaudeClient.shared
    @ObservedObject private var photos = PhotoStore.shared   // 2.58
    /* The iPhone's view of Sessions, remembered on this device. */
    static let phoneViewKey = "amsws.phonePlanView"
    @AppStorage(PlanTab.phoneViewKey) private var rememberedView = PlanMode.list.rawValue
    @State private var phoneMode: PlanMode = {
        #if DEBUG
        // Pictures: AMSWS_PLANVIEW=list|week|month|year opens the iPhone's Sessions tab on that view.
        if let name = ProcessInfo.processInfo.environment["AMSWS_PLANVIEW"], let mode = PlanMode(rawValue: name) { return mode }
        #endif
        return PlanMode(rawValue: UserDefaults.standard.string(forKey: PlanTab.phoneViewKey) ?? "") ?? .list
    }()
    /* Week: the first of the seven days shown (empty = today). Month: the month and the picked day (empty = now). */
    @State private var weekFirst = ""
    @State private var phoneMonth = ""
    @State private var pickedDay = ""
    @State private var addingOn: WeekBoard.DayKey?
    @State private var printing: Bool = {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_PRINT"] != nil
        #else
        return false
        #endif
    }()
    @State private var asking = false
    private var mode: PlanMode { embedded ? .list : phoneMode }
    @State private var range: Range = {
        #if DEBUG
        // A screen walk can open a given list: AMSWS_LIST=Done.
        if let name = ProcessInfo.processInfo.environment["AMSWS_LIST"], let r = Range(rawValue: name) { return r }
        #endif
        return .upcoming
    }()
    @State private var openExtra: ExtraSummary?
    @State private var addingSession = false
    @State private var showingTable: Bool = {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_TABLE"] != nil
        #else
        return false
        #endif
    }()
    /* The session whose figures are being mended from the list. */
    @State private var adjusting: SessionKey?
    /* The extra being mended from the list. */
    @State private var adjustingExtra: ExtraSummary?
    /* Round 28: the words in the search field. */
    @State private var query = SessionSearchField.startWords

    /*
     * A day's work, whether or not the plan asked for it.
     *
     * He went looking for Wednesday's walk under Done and it was not there:
     * this tab had only ever listed the workbook's own rows, so an extra lived
     * on Today for one day and after that only on its own screen — which is a
     * reasonable place for it and not the place anybody looks for "what have I
     * done". (The web app answered the same report in v1.69.0.)
     */
    enum Row: Identifiable {
        case session(Workout)
        case extra(ExtraSummary)

        var id: String {
            switch self {
            case .session(let w): return "s:" + w.key
            case .extra(let x): return "x:" + x.id
            }
        }
        var dayKey: String {
            switch self {
            case .session(let w): return w.dayKey
            case .extra(let x): return x.dayKey
            }
        }
    }

    enum Range: String, CaseIterable, Identifiable {
        case upcoming = "Upcoming", done = "Done", missed = "Missed", all = "All"
        var id: String { rawValue }
    }

    /* The key of the view on show. */
    private var keyPage: KeyPage {
        switch mode {
        case .list: return .sessionsList
        case .week: return .sessionsWeek
        case .month: return .sessionsMonth
        case .year: return .sessionsYear
        }
    }

    /* 2.53: Print, Table and + Session in one menu with a word, at the top right. Each keeps its old identifier. */
    private var moreMenu: some View {
        Menu {
            if store.canChangePlan {
                Button("New session") { addingOn = WeekBoard.DayKey(id: PlanView.addDays(store.today, 1)) }
                    .accessibilityIdentifier("sessions-add")
            }
            Button("Table of done sessions") { showingTable = true }
                .accessibilityIdentifier("sessions-table")
            Button("Print") { printing = true }
                .accessibilityIdentifier("plan-print")
            if claude.canWrite, claude.trouble == nil {
                Button("Ask about your plan") { asking = true }
                    .accessibilityIdentifier("claude-ask-open")
            }
        } label: {
            Text("More")
        }
        .font(.footnote.weight(.semibold))
        .buttonStyle(.bordered).controlSize(.small).tint(Theme.plan)
        .fixedSize()
        .accessibilityIdentifier("sessions-menu")
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                if let view = store.view {
                    // The four words stay put while the list moves under them:
                    // a pinned section header, so choosing another list never
                    // means scrolling back to the top (his ask, 2026-09-29).
                    LazyVStack(alignment: .leading, spacing: 12, pinnedViews: [.sectionHeaders]) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("Sessions").font(.largeTitle.weight(.bold)).foregroundStyle(Theme.text)
                                .accessibilityIdentifier("sessions-title")
                            Spacer(minLength: 8)
                            KeyButton253(page: keyPage, tint: Theme.plan)
                            moreMenu
                        }
                        .padding(.top, 12).padding(.horizontal, 16)
                        if !embedded {
                            PlanSwitch(mode: Binding(get: { phoneMode }, set: { phoneMode = $0; rememberedView = $0.rawValue }), stretch: true)
                                .padding(.horizontal, 16)
                        }
                        ClaudeAskButton(inset: 16, troubleOnly: true)
                        switch mode {
                        case .list:
                            listBody(view)
                        case .week:
                            PhoneWeek253(view: view, first: $weekFirst, breakDays: BreakDays253.days, breakWord: BreakDays253.word(),
                                         add: { addingOn = WeekBoard.DayKey(id: $0) }, openExtra: { openExtra = $0 })
                                .padding(.horizontal, 16).padding(.bottom, 32)
                        case .month:
                            PhoneMonth253(view: view, month: $phoneMonth, picked: $pickedDay,
                                          breakDays: BreakDays253.days, breakWord: BreakDays253.word(),
                                          add: { addingOn = WeekBoard.DayKey(id: $0) }, openExtra: { openExtra = $0 })
                                .padding(.horizontal, 16).padding(.bottom, 32)
                        case .year:
                            YearView(breakDays: BreakDays253.days, breakWord: BreakDays253.word(), narrow: true, openMonth: { m in
                                phoneMonth = m
                                pickedDay = ""
                                phoneMode = .month
                                rememberedView = PlanMode.month.rawValue
                            })
                            .padding(.horizontal, 16).padding(.bottom, 32)
                        }
                    }
                    .readableWidth(720)
                } else {
                    EmptyWorkbook()
                }
            }
            .background(Theme.bg.ignoresSafeArea())
            .refreshable { store.refresh() }
            .navigationDestination(for: String.self) { key in SessionView(key: key) }
            .sheet(item: $addingOn) { day in
                SessionEditView(key: nil, draft: SessionDraft(dayKey: day.id, sport: "run"))
                    .environmentObject(store)
            }
            .sheet(isPresented: $printing) { PlanPrintSheet().environmentObject(store) }
            .sheet(isPresented: $asking) { NavigationStack { ClaudeAskView(inSheet: true) } }
            .sheet(item: $openExtra) { x in ExtraDetailView(extra: x).environmentObject(store) }
            .fullScreenCover(isPresented: $showingTable) { DoneTablePage().environmentObject(store) }
            .sheet(item: $adjustingExtra) { x in
                ExtraFormView(day: x.dayKey, editing: x).environmentObject(store)
            }
            .sheet(item: $adjusting) { item in
                if let w = store.workout(item.key), let mapping = store.mapping {
                    LogFormView(workout: w, mapping: mapping).environmentObject(store)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            #if DEBUG
            .onAppear {
                if ProcessInfo.processInfo.environment["AMSWS_EDIT"] == "new" {
                    addingOn = WeekBoard.DayKey(id: PlanView.addDays(store.today, 1))
                }
            }
            #endif
        }
        // 2.53: "Look at them". The page may be here already, or (iPad, Mac) appear only because he asked.
        .onAppear { openMissedIfAsked() }
        .onReceive(BackDoor253.shared.$missedAsk.dropFirst()) { _ in openMissedIfAsked() }
        .changeSheetHere253()   // one Change sheet for every row and card of this page
    }

    private func openMissedIfAsked() {
        guard BackDoor253.shared.takeMissed() else { return }
        path = NavigationPath()
        phoneMode = .list
        range = .missed
        query = ""   // words left in the search box would hide the list
    }

    /* The List: the search box, then what it found — or the four filters (pinned) and the list they choose. */
    @ViewBuilder
    private func listBody(_ view: PlanView) -> some View {
        SessionSearchField(query: $query)
            .padding(.horizontal, 16)
        if SessionSearch.isActive(query) {
            SessionSearchResults(query: query, openExtra: { openExtra = $0 })
                .padding(.horizontal, 16).padding(.bottom, 32)
        } else {
            Section {
                let days = grouped(shown(view), newestFirst: newestFirst)
                // 2.79: every heading and card is a row of the lazy list itself, so only what is on screen is made.
                // (All of them stood in one block: hundreds of cards were drawn again with every small piece of news.)
                if days.isEmpty {
                    Text(emptyText).font(.callout).foregroundStyle(Theme.secondary).padding(.top, 24).padding(.horizontal, 16)
                }
                ForEach(days, id: \.0) { day, list in
                    SectionHeading(text: Dates.long(day)).padding(.horizontal, 16)
                    ForEach(list) { row in
                        switch row {
                        case .session(let w):
                            // A session already done carries its pen here, so a
                            // typo is mended from the list itself (his ask,
                            // 2026-09-30). The pen is drawn over the card rather
                            // than inside it: a button inside a link never gets
                            // its own taps. 2.53: a session of today or later
                            // carries "Change" in the same corner.
                            let done = w.state == .done && store.canLog
                            let changes = store.offersChange(w)
                            // Its pictures, pen-sized, beside the pen.
                            let shots = Array(PhotoStore.shared.photos(for: PhotoOwner(w)).prefix(3))
                            ZStack(alignment: .bottomTrailing) {
                                NavigationLink(value: w.key) {
                                    SessionCard(workout: w, mapping: view.mapping,
                                                cornerRoom: corner(pen: done, shots: shots.count, change: changes),
                                                cornerHeight: shots.isEmpty ? 0 : MicroThumb.side)
                                }
                                .accessibilityIdentifier("sessions-session-\(w.dayKey)-\(w.discipline.id)")
                                .buttonStyle(.plain)
                                HStack(spacing: 6) {
                                    ForEach(shots) { MicroThumb(id: $0.id) }
                                    if done {
                                        RoundPen(action: { adjusting = SessionKey(key: w.key) },
                                                 name: "sessions-adjust-\(w.dayKey)-\(w.discipline.id)")
                                    }
                                    ChangeButton253(workout: w, style: .pill)
                                }
                                .padding(14)
                                .allowsHitTesting(done || changes)
                            }
                            .takesPhotos(for: w)   // 2.58
                            .padding(.horizontal, 16)
                        case .extra(let x):
                            // The same pen as the sessions beside it.
                            let xShots = Array(PhotoStore.shared.photos(for: PhotoOwner(extra: x)).prefix(3))
                            ZStack(alignment: .bottomTrailing) {
                                Button { openExtra = x } label: {
                                    ExtraCard(extra: x, cornerRoom: corner(pen: store.canLog, shots: xShots.count),
                                              cornerHeight: xShots.isEmpty ? 0 : MicroThumb.side)
                                }
                                .accessibilityIdentifier("sessions-extra-\(x.dayKey)-\(x.activity)")
                                .buttonStyle(.plain)
                                HStack(spacing: 6) {
                                    ForEach(xShots) { MicroThumb(id: $0.id) }
                                    if store.canLog {
                                        RoundPen(action: { adjustingExtra = x },
                                                 name: "sessions-extra-adjust-\(x.dayKey)-\(x.activity)")
                                    }
                                }
                                .padding(14)
                                .allowsHitTesting(store.canLog)
                            }
                            .takesPhotos(for: x)   // 2.58
                            .padding(.horizontal, 16)
                        }
                    }
                }
                Color.clear.frame(height: 20).accessibilityHidden(true)
            } header: {
                filters(view)
            }
        }
    }

    /*
     * 2.53 (his pick, 24 Dec 2026: "Four filters in a row"): Upcoming · Done · Missed · All side by side, equally
     * wide, each with the length of its list under its word. (2.50 had two, with Missed and All behind a "More".)
     */
    private func filters(_ view: PlanView) -> some View {
        let counts = LookBack.listCounts(view, today: store.today, breakDays: ProgressBreaks.days(today: store.today))
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                ForEach(Range.allCases) { r in
                    let chosen = r == range
                    Button { withAnimation(.easeInOut(duration: 0.12)) { range = r } } label: {
                        chip(word: r.rawValue, count: counts.number(r.rawValue), chosen: chosen)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                    .accessibilityIdentifier("sessions-filter-\(r.rawValue.lowercased())")
                }
            }
            // 2.53, at the merge: the number above leaves break days out; the list still shows them (one he did train can be marked).
            if range == .missed, let note = Self.breakNote(inBreak: counts.passedInBreak) {
                Text(note).font(.footnote).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("sessions-missed-break-note")
            }
            // What the list holds beside its number (extras, rest days), so the number and the rows never disagree unsaid.
            if let note = listNote(view, counts) {
                Text(note).font(.footnote).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("sessions-list-note")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 10)
        // Its own ground and a hairline under it: the cards pass beneath the
        // row, and without the line they read as cut off rather than behind.
        .background(alignment: .bottom) {
            Theme.bg.overlay(alignment: .bottom) {
                Rectangle().fill(Theme.border).frame(height: 0.5)
            }
        }
    }

    /* One choice: its word, and under it the length of the list it opens. */
    private func chip(word: String, count: Int?, chosen: Bool) -> some View {
        VStack(spacing: 1) {
            Text(word).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
            if let count {
                Text("\(count)").font(.title3.weight(.bold).monospacedDigit())
            }
        }
        .frame(maxWidth: .infinity, minHeight: 50)
        .foregroundStyle(chosen ? Theme.plan : Theme.secondary)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(chosen ? Theme.plan.opacity(0.16) : Theme.surface))
        .contentShape(Rectangle())
    }

    /* How much of the row's bottom corner the pen and the thumbnails take. */
    private func corner(pen: Bool, shots: Int, change: Bool = false) -> CGFloat {
        let items = shots + (pen ? 1 : 0)
        let room = (items == 0 ? 0 : CGFloat(items) * 36 + 4) + (change ? 84 : 0)
        return room
    }

    private var emptyText: String {
        switch range {
        case .upcoming: return "Nothing left in the plan."
        case .done: return "Nothing done yet."
        case .missed: return "Nothing missed."
        case .all: return "The plan is empty."
        }
    }

    /*
     * The four lists. His principle (14 December 2026): a session he missed is gone for ever, so
     * Upcoming starts TODAY. What lies before today and was never recorded is missed, whether he
     * tapped Missed or not, and stands under Missed (newest first) — still there to open and log,
     * should he have done it after all, so nothing falls between the lists.
     */
    /* "32 of these passed in a break. They are not counted." Nil when none did. */
    static func breakNote(inBreak n: Int) -> String? {
        guard n > 0 else { return nil }
        return n == 1 ? "1 of these passed in a break. It is not counted." : "\(n) of these passed in a break. They are not counted."
    }

    private func list(_ range: Range, _ view: PlanView) -> [Workout] {
        LookBack.listed(range.rawValue, view, today: store.today)
    }

    /* "Also listed, not counted: 22 extras." and, for a long Upcoming, how many of it are shown. */
    private func listNote(_ view: PlanView, _ counts: LookBack.ListCounts) -> String? {
        var parts: [String] = []
        if let also = counts.alsoListed(range.rawValue) { parts.append(also) }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }
    private static let mostUpcoming = 120

    /*
     * Done is the one segment whose question an extra answers, and All has to
     * hold them or it would hold less than Done does. Upcoming and Missed are
     * about the plan, which an extra is never part of: it is logged at the
     * moment it is made.
     */
    /*
     * The numbers on the filters are Core's (LookBack.listCounts): All is the
     * other three added up, Done and Missed are the ones on Progress (D5), and
     * a grey line names what a list holds beside its number.
     */
    private func rows(_ range: Range, _ view: PlanView) -> [Row] {
        let sessions = list(range, view).map(Row.session)
        guard range == .done || range == .all else { return sessions }
        return sessions + view.extras.map(Row.extra)
    }

    /* The list as shown. Only the length of Upcoming is capped, never its count. */
    private func shown(_ view: PlanView) -> [Row] {
        let all = rows(range, view)
        return range == .upcoming ? Array(all.prefix(Self.mostUpcoming)) : all
    }

    /* Done and Missed are read backwards from now; the other two read forwards. */
    private var newestFirst: Bool { range == .done || range == .missed }

    /*
     * A day at a time, in the segment's own direction. The extras arrive after
     * the sessions, so they sit under the day's own work; a day that holds
     * nothing but an extra makes a group of its own, which is why the days are
     * put back in order afterwards rather than left where they were appended.
     */
    private func grouped(_ list: [Row], newestFirst: Bool) -> [(String, [Row])] {
        var out: [(String, [Row])] = []
        var seen: [String: Int] = [:]
        for row in list {
            if let i = seen[row.dayKey] {
                out[i].1.append(row)
            } else {
                seen[row.dayKey] = out.count
                out.append((row.dayKey, [row]))
            }
        }
        out.sort { newestFirst ? $0.0 > $1.0 : $0.0 < $1.0 }
        return out
    }
}
