import SwiftUI
import WorkoutCore

/*
 * The side list's rows, in order (his pick, 25 Nov 2026: one Plan page holds the week, the month and the year).
 * 2.61 (his pick): the iPhone's order.
 * 2.50: six rows. Sessions is the List view of Plan (T15) and At a glance is part of Progress (T3).
 */
enum SideRow: String, CaseIterable {
    case today, plan, progress, body, coach, settings

    var title: String {
        switch self {
        case .today: return "Today"
        case .plan: return "Sessions"   // 2.53: one name. The side row and the page heading both say "Sessions".
        case .body: return "Body"
        case .coach: return "Coach"
        case .progress: return "Progress"
        case .settings: return "Settings"
        }
    }

    /* The same drawn mark as the iPhone's tab (Plan has no tab there: its own plan mark). 2.50: each shows its page (TabMark). */
    var icon: String {
        switch self {
        case .today: return "icon-today"
        case .plan: return "icon-plan"
        case .body: return "icon-body"
        case .coach: return TabMark.coach
        case .progress: return "icon-progress"
        case .settings: return "control-settings"
        }
    }

    /* Each word in its part's colour. */
    var colour: Color {
        switch self {
        case .today: return Theme.today
        case .plan: return Theme.week
        case .body: return Theme.body
        case .coach: return Theme.coach
        case .progress: return Theme.progress
        case .settings: return Theme.settings
        }
    }
}

/*
 * The wide look's root: a side list on the left, the chosen page on the right
 * (his pick, 25 Nov 2026: one Plan page with Week, Month and Year, the season
 * always on top, his numbers beside it). The app opens on Today.
 */
struct WideRoot: View {
    @EnvironmentObject var store: Store
    @State private var selection: SideRow = {
        #if DEBUG
        // 2.50: AMSWS_SIDE=sessions opens Plan (on List, below) and =glance opens Progress, so old picture scripts keep working.
        if let name = ProcessInfo.processInfo.environment["AMSWS_SIDE"],
           let row = SideRow(rawValue: SystemLink.landing(page: name, wide: true).page) { return row }
        #endif
        return .today
    }()
    /* 2.50 (T15): the Plan page's view is remembered on this device. */
    static let planViewKey = "amsws.planView"
    @AppStorage(WideRoot.planViewKey) private var rememberedPlanView = PlanMode.week.rawValue
    /* The Plan page's view, the week it shows (its Monday's day key) and the month ("2026-11"). */
    @State private var planMode: PlanMode = {
        #if DEBUG
        // Pictures: AMSWS_PLANVIEW=list|week|month|year (AMSWS_PLAN, the older name, still works); AMSWS_SIDE=sessions is the List.
        let env = ProcessInfo.processInfo.environment
        if let name = env["AMSWS_PLANVIEW"] ?? env["AMSWS_PLAN"], let mode = PlanMode(rawValue: name) { return mode }
        if env["AMSWS_SIDE"] == "sessions" { return .list }
        #endif
        return PlanMode(rawValue: UserDefaults.standard.string(forKey: WideRoot.planViewKey) ?? "") ?? .week
    }()
    @State private var weekStart: String = ""
    @State private var month: String = ""
    @State private var todayPath = NavigationPath()
    @State private var todayTop = 0   // 2.70
    @State private var sessionsPath = NavigationPath()
    @State private var settingsPath = NavigationPath()
    @State private var planPath = NavigationPath()
    /* 2.53: a second click on Body, Coach or Progress draws the page afresh, on its first screen. */
    @State private var bodyRound = 0
    @State private var coachRound = 0
    @State private var progressRound = 0
    /* Round 28: the Keys plate (AMSWS_KEYS=1 opens it for a picture) and ⌘N's new-session page. */
    @State private var showKeys: Bool = {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_KEYS"] != nil
        #else
        return false
        #endif
    }()
    @State private var newSessionOn: WeekBoard.DayKey?
    /* 2.53: the day turned (midnight, or the window came back to the front): the week and the month follow. */
    @ObservedObject private var dayWatch = DayWatch253.shared

    var body: some View {
        HStack(spacing: 0) {
            SideList(selection: $selection, again: backToFirstScreen, openKeys: { showKeys = true })
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.bg.ignoresSafeArea())
        }
        .onAppear {
            if weekStart.isEmpty { weekStart = PlanView.weekStart(store.today) }
            if month.isEmpty { month = PlanOverview.month(of: store.today) }
        }
        .onChange(of: planMode) { _, mode in rememberedPlanView = mode.rawValue }
        // 2.53: a Mac left open turns to the new week and month by itself — unless he had stepped to another one on purpose.
        .onChange(of: dayWatch.day) { was, now in
            weekStart = DayTurn253.week(shown: weekStart, was: was, now: now)
            month = DayTurn253.month(shown: month, was: was, now: now)
        }
        .background { wideKeys }
        .sheet(isPresented: $showKeys) { KeysPlate() }
        .sheet(item: $newSessionOn) { day in
            SessionEditView(key: nil, draft: SessionDraft(dayKey: day.id, sport: "run")).environmentObject(store)
        }
        // 2.42: "Ask the Coach" on a session page, "Open in Coach" on Today's week card.
        .onReceive(CoachModel.shared.$openRequest.dropFirst()) { _ in selection = .coach }
        .onReceive(BackDoor253.shared.$missedAsk.dropFirst()) { _ in sessionsPath = NavigationPath(); selection = .plan; planMode = .list }   // 2.53 lane back: "Look at them"
        .systemLinks { target in
            switch target {
            case .today:
                selection = .today
                todayPath = NavigationPath()
            case .session(let key):
                selection = .today
                todayPath = NavigationPath()
                todayPath.append(key)
            case .page(let name):
                // 2.11: amsworkoutsync://plan and the other pages pick that row of the side list.
                // 2.50: …/sessions is Plan on List, …/plan is Plan on the remembered Week, Month or Year, …/glance is Progress.
                let landing = SystemLink.landing(page: name, wide: true, rememberedPlanView: rememberedPlanView)
                if let row = SideRow(rawValue: landing.page) { selection = row }
                if let view = landing.planView.flatMap(PlanMode.init(rawValue:)) { planMode = view }
            }
        }
    }

    /* Round 28: ⌘N, ← →, ⌘T, ⌘F, ? — hooks into this root's own state. */
    private var wideKeys: some View {
        WideKeys(
            newSession: {
                guard store.canChangePlan else { return }
                newSessionOn = WeekBoard.DayKey(id: KeyGuide.newSessionDay(
                    today: store.today, onPlan: selection == .plan, mode: planMode.rawValue, weekStart: weekStart, month: month))
            },
            step: { direction in
                guard selection == .plan, planPath.isEmpty, !showKeys, newSessionOn == nil else { return }
                switch planMode {
                case .list: break
                case .week: weekStart = PlanView.addDays(weekStart.isEmpty ? PlanView.weekStart(store.today) : weekStart, 7 * direction)
                case .month: month = PlanOverview.adding(direction, to: month.isEmpty ? PlanOverview.month(of: store.today) : month)
                case .year: break
                }
            },
            today: {
                if selection == .plan, planMode != .list {
                    weekStart = PlanView.weekStart(store.today)
                    month = PlanOverview.month(of: store.today)
                } else {
                    selection = .today
                    todayPath = NavigationPath()
                }
            },
            focusSearch: { SearchFocus.focus() },
            showKeys: { showKeys = true },
            back: { goBack() })
    }

    @ViewBuilder private var detail: some View {
        switch selection {
        case .today:
            TodayView(path: $todayPath, goToSettings: { selection = .settings }, toTop: todayTop)
                .readableWidth(760)
        case .plan:
            // 2.50 (T15): the list of sessions is this page's List view.
            PlanPage(mode: $planMode, weekStart: $weekStart, month: $month, path: $planPath, listPath: $sessionsPath)
                .changeSheetHere253()   // the Week board's cards ask here
        case .body:
            BodyView().id(bodyRound)
        case .coach:
            CoachView().id(coachRound)
                .readableWidth(760)
        case .progress:
            ProgressView().id(progressRound)
        case .settings:
            SettingsView(path: $settingsPath)
                .readableWidth(680)
        }
    }

    /* Pressing the row already open comes back to its own first screen, as the phone's bar does. 2.53: every row does. */
    private func backToFirstScreen(_ row: SideRow) {
        switch row {
        case .today: if todayPath.isEmpty { todayTop += 1 } else { todayPath = NavigationPath() }
        case .plan:
            planPath = NavigationPath()
            sessionsPath = NavigationPath()
        case .settings: settingsPath = NavigationPath()
        case .body: bodyRound += 1
        case .coach: coachRound += 1
        case .progress: progressRound += 1
        }
    }

    /* 2.53: Escape closes an opened session — one page back on the open row. With nothing open it does nothing. */
    private func goBack() {
        guard !TypingNow.active else { return }
        switch selection {
        case .today: if !todayPath.isEmpty { todayPath.removeLast() }
        case .plan:
            if !planPath.isEmpty { planPath.removeLast() }
            else if !sessionsPath.isEmpty { sessionsPath.removeLast() }
        case .settings: if !settingsPath.isEmpty { settingsPath.removeLast() }
        case .body, .coach, .progress: break
        }
    }
}

struct SideList: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var command = CommandKey.shared
    @ObservedObject private var coach = CoachModel.shared
    @Binding var selection: SideRow
    var again: (SideRow) -> Void = { _ in }
    var openKeys: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("AMS Triathlon Training")
                .font(.title3.weight(.bold)).foregroundStyle(Theme.text)
                .padding(.horizontal, 10).padding(.bottom, 10)
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(SideRow.allCases.enumerated()), id: \.element) { index, row in
                rowButton(row, index)
            }
            Spacer(minLength: 12)
            Button(action: openKeys) {
                Text("Keys")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.settings)
                    .frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
                    .padding(.horizontal, 10)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("keys-open")
            syncLine
        }
        .padding(.horizontal, 10)
        .padding(.top, 16)
        .padding(.bottom, 12)
        .frame(width: 216)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Theme.sidePanel.ignoresSafeArea())
        .overlay(alignment: .trailing) {
            Rectangle().fill(Theme.border).frame(width: 0.5).ignoresSafeArea()
        }
    }

    private func rowButton(_ row: SideRow, _ index: Int) -> some View {
        let on = selection == row
        return Button {
            if on { again(row) } else { selection = row }
        } label: {
            HStack(spacing: 10) {
                TabMark(name: row.icon, size: 26)
                    .foregroundStyle(row.colour)
                    .frame(width: 32, height: 32)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(row.colour.opacity(on ? 0.18 : 0.10)))
                    .overlay(alignment: .topTrailing) {
                        if row == .coach, coach.doc.unreadCheckin != nil { CheckinDot().offset(x: 3, y: -3) }
                    }
                    .accessibilityHidden(true)
                Text(row.title.bikeWords)
                    .font(.headline)
                    .foregroundStyle(row.colour)
                    .lineLimit(1)
                /* 2.44.1: the same "Rest" / "2/5" mark as the iPhone Today tab, beside the name. */
                if row == .today { SickTabMark() }
                Spacer(minLength: 0)
                /* 2.26: the row's key, faint, only while ⌘ is held (his pick, option 2). */
                if command.held, let hint = SideKeyHint.label(row: index) {
                    Text(hint)
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(Theme.secondary.opacity(0.7))
                        .accessibilityHidden(true)
                }
            }
                .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
                .padding(.horizontal, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(on ? Theme.surface : Color.clear)
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(on ? Theme.border : Color.clear, lineWidth: 0.5))
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: .command)
        // 2.50: ONE value — a second .accessibilityValue (the check-in, 2.42) wiped the ⌘ key while it was held.
        .accessibilityValue(command.held ? (SideKeyHint.label(row: index) ?? "")
                            : (row == .coach && coach.doc.unreadCheckin != nil ? "New Sunday check-in" : ""))
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("side-" + row.rawValue)
    }

    /* The sync dot is always with its words: the dot alone never carries the meaning. */
    private var syncLine: some View {
        let status = store.syncStatus
        return HStack(alignment: .firstTextBaseline, spacing: 7) {
            Circle().fill(status.tint).frame(width: 8, height: 8)
            Text(status.words)
                .font(.footnote).foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(status.words)
        .accessibilityIdentifier("sync-status")
    }
}
