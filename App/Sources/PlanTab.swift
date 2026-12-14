import SwiftUI
import WorkoutCore

struct PlanTab: View {
    @Binding var path: NavigationPath
    @EnvironmentObject var store: Store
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

    private var sessionButtonRow: some View {
        HStack(spacing: 8) {
            PlanPrintButton()
            Button { showingTable = true } label: { Label("Table", systemImage: "tablecells") }
                .settingsButton(tint: Theme.plan)
                .accessibilityIdentifier("sessions-table")
            if store.canChangePlan {
                Button("+ Session") { addingSession = true }
                    .settingsButton(tint: Theme.plan)
                    .accessibilityIdentifier("sessions-add")
            }
            ClaudeAskButton(inline: true)
            Spacer(minLength: 0)
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                if let view = store.view {
                    // The four words stay put while the list moves under them:
                    // a pinned section header, so choosing another list never
                    // means scrolling back to the top (his ask, 2026-09-29).
                    LazyVStack(alignment: .leading, spacing: 12, pinnedViews: [.sectionHeaders]) {
                        // The heading stands alone; under it one tidy row of small word buttons
                        // (Print, + Session, Ask about your plan), so nothing crowds the heading
                        // on a normal iPhone width. The pinned row of four words is left as he placed it.
                        Text("Sessions").font(.largeTitle.weight(.bold)).foregroundStyle(Theme.text)
                            .accessibilityIdentifier("sessions-title")
                            .padding(.top, 12).padding(.horizontal, 16)
                        ViewThatFits(in: .horizontal) {
                            sessionButtonRow
                            ScrollView(.horizontal, showsIndicators: false) { sessionButtonRow }
                        }
                        .padding(.horizontal, 16)
                        ClaudeAskButton(inset: 16, troubleOnly: true)
                        SessionSearchField(query: $query)
                            .padding(.horizontal, 16)
                        if SessionSearch.isActive(query) {
                            SessionSearchResults(query: query, openExtra: { openExtra = $0 })
                                .padding(.horizontal, 16).padding(.bottom, 32)
                        } else {
                        Section {
                            let days = grouped(shown(view), newestFirst: newestFirst)
                            VStack(alignment: .leading, spacing: 12) {
                                if days.isEmpty {
                                    Text(emptyText).font(.callout).foregroundStyle(Theme.secondary).padding(.top, 24)
                                }
                                ForEach(days, id: \.0) { day, list in
                                    SectionHeading(text: Dates.long(day))
                                    ForEach(list) { row in
                                        switch row {
                                        case .session(let w):
                                            // A session already done carries its pen here, so a
                                            // typo is mended from the list itself (his ask,
                                            // 2026-09-30). The pen is drawn over the card rather
                                            // than inside it: a button inside a link never gets
                                            // its own taps.
                                            let done = w.state == .done && store.canLog
                                            // Its pictures, pen-sized, beside the pen.
                                            let shots = Array(PhotoStore.shared.photos(for: PhotoOwner(w)).prefix(3))
                                            ZStack(alignment: .bottomTrailing) {
                                                NavigationLink(value: w.key) {
                                                    SessionCard(workout: w, mapping: view.mapping,
                                                                cornerRoom: corner(pen: done, shots: shots.count))
                                                }
                                                .accessibilityIdentifier("sessions-session-\(w.dayKey)-\(w.discipline.id)")
                                                .buttonStyle(.plain)
                                                HStack(spacing: 6) {
                                                    ForEach(shots) { MicroThumb(id: $0.id) }
                                                    if done {
                                                        RoundPen(action: { adjusting = SessionKey(key: w.key) },
                                                                 name: "sessions-adjust-\(w.dayKey)-\(w.discipline.id)")
                                                    }
                                                }
                                                .padding(14)
                                                .allowsHitTesting(done)
                                            }
                                        case .extra(let x):
                                            // The same pen as the sessions beside it.
                                            let xShots = Array(PhotoStore.shared.photos(for: PhotoOwner(extra: x)).prefix(3))
                                            ZStack(alignment: .bottomTrailing) {
                                                Button { openExtra = x } label: {
                                                    ExtraCard(extra: x, cornerRoom: corner(pen: store.canLog, shots: xShots.count))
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
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.bottom, 32)
                        } header: {
                            filters(view)
                        }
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
            .sheet(isPresented: $addingSession) {
                SessionEditView(key: nil, draft: SessionDraft(dayKey: PlanView.addDays(store.today, 1), sport: "run"))
                    .environmentObject(store)
            }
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
                if ProcessInfo.processInfo.environment["AMSWS_EDIT"] == "new" { addingSession = true }
            }
            #endif
        }
    }

    /*
     * Four counts, each the length of the list its word opens — counted from
     * that same list, so the two cannot disagree. A segmented control cut
     * "Upcoming" short; the number stands under the word instead.
     */
    private func filters(_ view: PlanView) -> some View {
        VStack(spacing: 0) {
        HStack(spacing: 6) {
            ForEach(Range.allCases) { r in
                let chosen = r == range
                Button { withAnimation(.easeInOut(duration: 0.12)) { range = r } } label: {
                    VStack(spacing: 1) {
                        Text(r.rawValue).font(.caption.weight(.semibold))
                        Text("\(filterCount(r, view))").font(.title3.weight(.bold).monospacedDigit())
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundStyle(chosen ? Theme.plan : Theme.secondary)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(chosen ? Theme.plan.opacity(0.16) : Theme.surface))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("sessions-filter-\(r.rawValue.lowercased())")
            }
        }
        .padding(.horizontal, 16)
        planBar(view)
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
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

    /*
     * The whole plan as one bar, under the four counts it is made of: solid
     * for what is recorded, hatched for what was missed, light for what is
     * still to come — the same three signs the week strip on Today uses, in
     * this tab's own blue. His ask, 12 October 2026: the Today view has a bar
     * for the week's hours, and the Sessions tab had nothing of the kind.
     *
     * Counted from the same lists the four numbers above are counted from, so
     * the picture and the figures can never disagree. All is not one of them:
     * it holds rest days too, which are not sessions anybody does.
     */
    private func planBar(_ view: PlanView) -> some View {
        let done = filterCount(.done, view)
        let missed = filterCount(.missed, view)
        let todo = filterCount(.upcoming, view)
        let total = done + missed + todo
        return GeometryReader { geo in
            let gap: CGFloat = 1.5
            let parts = [done, missed, todo].filter { $0 > 0 }.count
            let room = max(0, geo.size.width - gap * CGFloat(max(0, parts - 1)))
            HStack(spacing: gap) {
                if done > 0 {
                    Rectangle().fill(Theme.plan)
                        .frame(width: room * CGFloat(done) / CGFloat(max(1, total)))
                }
                if missed > 0 {
                    Rectangle().fill(Color.clear)
                        .overlay(Hatch().stroke(Theme.plan, lineWidth: 1.4))
                        .opacity(0.8)
                        .frame(width: room * CGFloat(missed) / CGFloat(max(1, total)))
                }
                if todo > 0 {
                    Rectangle().fill(Theme.plan.opacity(0.34))
                        .frame(width: room * CGFloat(todo) / CGFloat(max(1, total)))
                }
            }
            .frame(width: geo.size.width, alignment: .leading)
            .clipShape(Capsule())
        }
        .frame(height: 10)
        .opacity(total == 0 ? 0 : 1)
        .accessibilityElement()
        .accessibilityIdentifier("sessions-bar")
        .accessibilityLabel("The plan so far")
        .accessibilityValue("\(done) done, \(missed) missed, \(todo) to do")
    }

    /* How much of the row's bottom corner the pen and the thumbnails take. */
    private func corner(pen: Bool, shots: Int) -> CGFloat {
        let items = shots + (pen ? 1 : 0)
        return items == 0 ? 0 : CGFloat(items) * 36 + 4
    }

    private var emptyText: String {
        switch range {
        case .upcoming: return "Nothing left in the plan."
        case .done: return "Nothing recorded yet."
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
    private func list(_ range: Range, _ view: PlanView) -> [Workout] {
        let today = store.today
        switch range {
        case .upcoming:
            return view.visible.filter { $0.dayKey >= today && $0.state == .todo }
        case .done:
            return view.plan.filter { $0.state == .done }.reversed()
        case .missed:
            let marked = view.plan.filter { $0.state == .missed }
            let marks = Set(marked.map(\.key))
            let never = view.outstanding(before: today).filter { !marks.contains($0.key) }
            return (marked + never).sorted { $0.dayKey > $1.dayKey }
        case .all:
            return view.visible
        }
    }

    /*
     * Done is the one segment whose question an extra answers, and All has to
     * hold them or it would hold less than Done does. Upcoming and Missed are
     * about the plan, which an extra is never part of: it is logged at the
     * moment it is made.
     */
    /*
     * The number on a filter. Rest days are not sessions anybody does, so no
     * number counts them (the lists still show them), and All is the other
     * three added up: the four numbers and the bar can never disagree.
     */
    private func filterCount(_ range: Range, _ view: PlanView) -> Int {
        func count(_ r: Range) -> Int {
            PlanOverview.countedInAll(disciplineIds: list(r, view).map(\.discipline.id), extras: r == .done ? view.extras.count : 0)
        }
        return range == .all ? count(.done) + count(.missed) + count(.upcoming) : count(range)
    }

    private func rows(_ range: Range, _ view: PlanView) -> [Row] {
        let sessions = list(range, view).map(Row.session)
        guard range == .done || range == .all else { return sessions }
        return sessions + view.extras.map(Row.extra)
    }

    /* The list as shown. Only the length of Upcoming is capped, never its count. */
    private func shown(_ view: PlanView) -> [Row] {
        let all = rows(range, view)
        return range == .upcoming ? Array(all.prefix(120)) : all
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
