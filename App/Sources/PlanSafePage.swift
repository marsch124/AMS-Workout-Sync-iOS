import SwiftUI
import WorkoutCore

/*
 * 2.50 (T8) — Settings › "Your plan is safe": the five places the plan is kept (iCloud, Lives in this
 * app, Safety copies, Spreadsheet copy, Copy in Dropbox) fold into ONE row that opens a page holding
 * them exactly as they were. The row says "safe" only with proof: the rule is Core's PlanSafety250
 * (PlanSafe250Tests), fed here with what the app really knows.
 *
 *   green tick              safe: a copy outside this device is proven
 *   orange exclamation      needs a look, or not checked yet — the line says why
 *
 * DEBUG: AMSWS_SAFE_PAGE=1 opens the page from Settings; AMSWS_SAFE=safe|attention|unknown forces the
 * row's state (invented words) for a picture.
 */
@MainActor
enum PlanSafeFacts {
    static func state(_ store: Store, now: Date = Date()) -> PlanSafety250.State {
        #if DEBUG
        switch ProcessInfo.processInfo.environment["AMSWS_SAFE"] {
        case "safe": return .safe(["In iCloud", "safety copy from today"])
        case "attention": return .attention("iCloud is off and the newest safety copy is 9 days old. Sign in to iCloud on this device, then open the app again.")
        case "unknown": return .unknown(PlanSafety250.stillSending)
        default: break
        }
        #endif
        return PlanSafety250.state(facts(store), now: now)
    }

    static func facts(_ store: Store) -> PlanSafety250.Facts {
        let home: PlanSafety250.Home = store.planLivesHere ? .app : (Device.isPhone ? .excel : .notHereYet)
        let cloud: PlanSafety250.Cloud
        switch store.cloud.status {
        case .off: cloud = .off
        case .same, .noted: cloud = .same
        case .working: cloud = .onItsWay
        case .problem(let why): cloud = .trouble(why)
        case .waiting(let words, let needsYou): cloud = needsYou ? .trouble(words) : .onItsWay
        }
        let dropbox: PlanSafety250.DropboxCopy
        if !Device.isPhone || !Dropbox.shared.isConnected || store.dropboxCopyPath == nil {
            dropbox = .notUsed
        } else if store.dropboxCopyProblem != nil {
            dropbox = .failed(store.copiedToDropboxAt)
        } else if let at = store.copiedToDropboxAt {
            dropbox = .saved(at)
        } else {
            dropbox = .notYet
        }
        let copies = store.safetyCopies
        return .init(home: home, cloud: cloud, safetyCopies: copies.count, newestSafetyCopy: copies.newest,
                     dropbox: dropbox, spreadsheet: store.lastSpreadsheetCopy)
    }
}

/* The mark: the green tick (done / OK) when safe, else the orange exclamation circle Connections uses. */
struct PlanSafeMark: View {
    let state: PlanSafety250.State
    var body: some View {
        if state.isSafe {
            Glyph(name: "icon-check", size: 20).foregroundStyle(Theme.today).frame(width: 22)
                .accessibilityLabel("Safe")
        } else {
            Image(systemName: "exclamationmark.circle").font(.title3.weight(.semibold)).foregroundStyle(Theme.coachWarning)
                .frame(width: 22)
                .accessibilityLabel("Needs a look")
        }
    }
}

/* The one row on Settings. */
struct PlanSafeRow: View {
    @EnvironmentObject var store: Store

    var body: some View {
        let state = PlanSafeFacts.state(store)
        NavigationLink { PlanSafePage() } label: {
            HStack(alignment: .top, spacing: 12) {
                PlanSafeMark(state: state).padding(.top, 1)
                VStack(alignment: .leading, spacing: 3) {
                    Text(PlanSafety250.title(state)).font(.body.weight(.semibold)).foregroundStyle(Theme.text)
                    Text(PlanSafety250.line(state)).font(.footnote)
                        .foregroundStyle(state.isSafe ? Theme.secondary : Theme.coachWarning)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Text("›").font(.title2).foregroundStyle(Theme.secondary)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings-plan-safe")
    }
}

/*
 * The page behind the row: the state in words, then the five places the plan is kept — the same rows,
 * controls and identifiers they had on Settings before 2.50.
 */
struct PlanSafePage: View {
    @EnvironmentObject var store: Store
    @State private var copyURL: URL?

    var body: some View {
        let state = PlanSafeFacts.state(store)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 10) {
                    PlanSafeMark(state: state)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(PlanSafety250.title(state)).font(.headline).foregroundStyle(Theme.text)
                        Text(PlanSafety250.line(state)).font(.footnote)
                            .foregroundStyle(state.isSafe ? Theme.secondary : Theme.coachWarning)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.top, 4)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("plan-safe-state")
                Text("Safe means a copy outside this \(Device.word) is proven: iCloud is the same on all your devices, or the copy in Dropbox was saved.")
                    .font(.caption).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                // First: whether the plan is the same on all his devices.
                NavigationLink { ICloudPage() } label: { ICloudRow() }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings-icloud")
                if store.planLivesHere {
                    keptRows
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle("Where your plan is kept")
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Where your plan is kept").font(.headline).foregroundStyle(Theme.text)
                    .accessibilityIdentifier("plan-safe-page")
            }
        }
        .sheet(item: $copyURL) { url in ShareSheet(items: [url]) }
    }

    /* Moved here unchanged from Settings › Your plan (2.49). */
    @ViewBuilder
    private var keptRows: some View {
        let copies = store.safetyCopies
        SettingsRow(title: Device.isPhone ? "Lives in this app" : (store.cloud.status == .off ? "Lives in this app — iCloud is off" : "Lives in this app and in iCloud"), sub: homeSub)
            .accessibilityIdentifier("plan-home")
        NavigationLink { SafetyCopiesView() } label: {
            SettingsRow(title: "Safety copies",
                        sub: copies.count == 0 ? "none yet \u{2014} the first is made the next time the plan changes"
                            : "\(copies.count) day\(copies.count == 1 ? "" : "s"), newest " + (copies.newest.map(SettingsView.dayKeyShort) ?? ""),
                        chevron: true)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("plan-safety")
        SettingsRow(title: "Spreadsheet copy",
                    sub: store.lastSpreadsheetCopy.map { "last " + SettingsView.dayMonth($0) } ?? "none yet — the first is made with the next change",
                    action: ("Save a copy now", { copyURL = store.spreadsheetCopy() }), actionID: "plan-copy")
        Text("A copy is also saved every week in Files › On My \(Device.word) › Triathlon.")
            .font(.caption).foregroundStyle(Theme.secondary).padding(.horizontal, 2)
        if Device.isPhone {
            SettingsRow(title: "Copy in Dropbox", sub: dropboxCopyLine)
                .accessibilityIdentifier("plan-dropbox-copy")
            Text(HereWords253.here("A spreadsheet named \u{201C}Triathlon plan from the app\u{201D}, saved beside your Excel file. It is a copy outside this phone."))
                .font(.caption).foregroundStyle(Theme.secondary).padding(.horizontal, 2)
        }
    }

    /* "since 25 Nov 2026 · 310 training sessions · 40 rest days · 12 extra workouts", counted from the book. */
    private var homeSub: String {
        var parts: [String] = []
        if let at = store.switchedAt { parts.append("since " + SettingsView.dayMonthYear(at)) }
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
            return HereWords253.here("Dropbox is not connected, so there is no copy outside this phone")
        }
        if let why = store.dropboxCopyProblem { return "Could not be saved just now (\(why)). It will try again when you next open the app." }
        guard let at = store.copiedToDropboxAt else { return "The first comes soon after the plan next changes" }
        return "last " + SettingsView.dayMonth(at) + ", " + at.formatted(date: .omitted, time: .shortened)
    }
}
