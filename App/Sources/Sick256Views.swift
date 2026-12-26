import SwiftUI
import WorkoutCore

/*
 * 2.56 "Not well", built anew (his decision, 25 Dec 2026): the app never asks what is wrong with
 * him. It asks only which days he is sick and when he is back; then the plan goes on in full.
 *
 *   NotWellFoot    the ONE grey "Not well" button, the last thing on Today (2.60; before, beside the
 *                  title). Hidden while he is sick: the card's "Change days" opens the same page.
 *   SickTitleRow   Today's title row, and under it
 *   SickCard       the coral card while a sick break covers today: "Sick since Fri 25 Dec",
 *                  "I am back" and "Change days"; or once, the green line "Welcome back."
 *   NotWellPage    the page: First sick day, Last sick day, one line, one full-colour Save.
 *
 * The rules and every word are in Core (Sick256); the break is kept beside his other breaks.
 */

/* What other pages ask about being sick. */
@MainActor
enum SickNow {
    /* A sick break covers today: training is paused. */
    static func resting(_ keeper: SuggestionKeeper) -> Bool { keeper.sick != nil }
}

struct SickTitleRow<Title: View, Under: View>: View {
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @EnvironmentObject var store: Store
    @ViewBuilder var title: () -> Title
    /* What stands right under the title row, above the sick card (the morning numbers). */
    @ViewBuilder var under: () -> Under
    @State private var page: NotWellPage.Start?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            title()
            under()
            if let b = keeper.sick {
                SickCard(sick: b, canChange: store.planLivesHere) { page = .change(b) }
            } else if keeper.welcomesBack {
                welcomeBack
            }
        }
        .sheet(item: $page) { NotWellPage(start: $0) }
    }

    private var welcomeBack: some View {
        HStack(alignment: .center, spacing: 10) {
            Glyph(name: "icon-check", size: 22).foregroundStyle(Theme.today)
            Text(Sick256.welcomeBack).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.today.opacity(0.14)))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("sick-welcome-back")
    }
}

private struct TightLabel263: LabelStyle {
    func makeBody(configuration: Configuration) -> some View { HStack(spacing: 4) { configuration.icon; configuration.title } }
}

enum NotWellColour263 {
    static var fill: Color {
        #if DEBUG
        switch ProcessInfo.processInfo.environment["AMSWS_NOTWELL_COLOUR"] {
        case "2": return .dynamic(light: 0xB3261E, dark: 0xB3261E)
        case "3": return .dynamic(light: 0xB45309, dark: 0xB45309)
        case "4": return .dynamic(light: 0x7A3B69, dark: 0x8A4577)
        default: break
        }
        #endif
        return .dynamic(light: 0xC4502A, dark: 0xC4502A)   // the sick card's coral by day; by night too, so white words read well
    }
}

/* The last thing on Today: a small button at the right (2.63, his ask; 2.60: grey and as wide as the page). */
struct NotWellFoot: View {
    var saved: () -> Void = {}
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @EnvironmentObject var store: Store
    /* AMSWS_NOTWELL=1 opens the page for a picture. */
    @State private var page: NotWellPage.Start? = {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_NOTWELL"] != nil { return .new }
        #endif
        return nil
    }()

    var body: some View {
        // The page hangs on this stack, not on the button: Save hides the button while the page is still closing.
        VStack(spacing: 0) {
            if store.planLivesHere, keeper.sick == nil {
                Button { page = .new } label: {
                    Label(NotWellWords.door, systemImage: "thermometer.medium")
                        .labelStyle(TightLabel263())
                        .font(.footnote.weight(.semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 9).frame(minHeight: 28)
                        .background(Capsule().fill(NotWellColour263.fill))
                        .padding(.vertical, 6).contentShape(Rectangle()).padding(.vertical, -6)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("not-well")
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.top, store.planLivesHere && keeper.sick == nil ? 12 : 0)   // hidden: no room taken either
        .sheet(item: $page) { NotWellPage(start: $0, saved: saved) }
    }
}

/* The coral card at the top of Today while he is sick. */
struct SickCard: View {
    @ObservedObject private var keeper = SuggestionKeeper.shared
    let sick: TrainingBreak
    var canChange = true
    let change: () -> Void
    /* "I am back" could not be written: he is still shown as sick, and the card says so. */
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Sick256.cardTitle(sick)).font(.headline).foregroundStyle(Theme.illInk)
                    .accessibilityIdentifier("sick-card-title")
                Text(Sick256.cardLine(sick, today: keeper.today)).font(.subheadline).foregroundStyle(Theme.illInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("sick-card-line")
            }
            if canChange {
                HStack(spacing: 8) {
                    Button { failed = !keeper.iAmBack() } label: {
                        Text(Sick256.backButton)
                            .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.mainButton))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("sick-back")
                    Button(action: change) {
                        Text(Sick256.changeButton)
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.illInk)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.illInk.opacity(0.6), lineWidth: 1.5))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("sick-change")
                }
                .disabled(!keeper.notesReadable)
                if failed {
                    Text(Sick256.couldNotSave).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.illInk)
                        .accessibilityIdentifier("sick-card-failed")
                }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.illSurface))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("sick-card")
    }
}

/* The Not well page: which days. Nothing else. */
struct NotWellPage: View {
    enum Start: Identifiable {
        case new
        case change(TrainingBreak)
        var id: String {
            switch self {
            case .new: return "new"
            case .change(let b): return "change|" + b.id
            }
        }
    }
    private enum First { case today, yesterday, pick }
    private enum Last { case today, open, pick }

    @ObservedObject private var keeper = SuggestionKeeper.shared
    @Environment(\.dismiss) private var dismiss
    /* The break the page was opened on (Change days, or a row of the Breaks page); nil: a new one. */
    private let changing: TrainingBreak?
    /* Save could not be written: the page stays open and says so. */
    @State private var failed = false
    /* Midnight passed with the page open: drawn again, so Today and Yesterday mean the new day. */
    @State private var dayTick = 0
    @State private var first: First
    @State private var last: Last
    @State private var firstDate: Date
    @State private var lastDate: Date

    /* 2.60: Today goes up to its answer after a Save. */
    private let saved: () -> Void

    init(start: Start, saved: @escaping () -> Void = {}) {
        self.saved = saved
        let today = SuggestionKeeper.shared.today
        let todayDate = parseDayKey(today) ?? Date()
        switch start {
        case .new:
            changing = nil
            _first = State(initialValue: .today)
            _last = State(initialValue: .open)   // his pick: "I don't know yet" is chosen at first
            _firstDate = State(initialValue: todayDate)
            _lastDate = State(initialValue: todayDate)
        case .change(let b):
            changing = b
            let yesterday = PlanView.addDays(today, -1)
            _first = State(initialValue: b.from == today ? .today : (b.from == yesterday ? .yesterday : .pick))
            // A break of the past whose last day never was set (ended by an older rule) reads as its days.
            _last = State(initialValue: b.to == nil ? .open : (b.to == today ? .today : .pick))
            _firstDate = State(initialValue: parseDayKey(b.from) ?? todayDate)
            _lastDate = State(initialValue: parseDayKey(b.to ?? today) ?? todayDate)
        }
    }

    private var today: String { keeper.today }
    private var todayDate: Date { parseDayKey(today) ?? Date() }

    private var firstDay: String {
        switch first {
        case .today: return today
        case .yesterday: return PlanView.addDays(today, -1)
        case .pick: return min(dayKey(firstDate) ?? today, today)
        }
    }

    private var lastDay: String? {
        switch last {
        case .open: return nil
        case .today: return max(today, firstDay)
        case .pick: return max(dayKey(lastDate) ?? today, firstDay)
        }
    }

    var body: some View {
        let _ = dayTick
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if !keeper.notesReadable { UnreadableNotesLine() }
                    heading(Sick256.firstHeading)
                    HStack(spacing: 8) {
                        choice(Sick256.today, on: first == .today, id: "sick-first-today") { first = .today }
                        choice(Sick256.yesterday, on: first == .yesterday, id: "sick-first-yesterday") { first = .yesterday }
                        choice(Sick256.pickDay, on: first == .pick, id: "sick-first-pick") { first = .pick }
                    }
                    if first == .pick {
                        DatePicker(Sick256.firstHeading, selection: $firstDate, in: ...todayDate, displayedComponents: .date)
                            .datePickerStyle(.graphical).tint(Theme.ill)
                            .accessibilityIdentifier("sick-first-date")
                    }
                    heading(Sick256.lastHeading).padding(.top, 6)
                    HStack(spacing: 8) {
                        choice(Sick256.today, on: last == .today, id: "sick-last-today") { last = .today }
                        choice(Sick256.dontKnow, on: last == .open, id: "sick-last-open") { last = .open }
                        choice(Sick256.pickDay, on: last == .pick, id: "sick-last-pick") { last = .pick }
                    }
                    if last == .pick {
                        DatePicker(Sick256.lastHeading, selection: $lastDate, in: (parseDayKey(firstDay) ?? todayDate)..., displayedComponents: .date)
                            .datePickerStyle(.graphical).tint(Theme.ill)
                            .accessibilityIdentifier("sick-last-date")
                    }
                    Text(Sick256.pageLine).font(.subheadline).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 6)
                        .accessibilityIdentifier("sick-line")
                    if failed {
                        Text(Sick256.couldNotSave).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.danger)
                            .accessibilityIdentifier("sick-save-failed")
                    }
                }
                .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 12)
            }
            .safeAreaInset(edge: .bottom) {
                Button { save() } label: {
                    Text(Sick256.saveWords(first: firstDay, last: lastDay, today: today))
                        .font(.headline).foregroundStyle(.white)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.ill))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.defaultAction)   // Return on the Mac: the one Save
                .disabled(!keeper.notesReadable)
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(Theme.bg)
                .accessibilityIdentifier("sick-save")
            }
            .background(Theme.bg)
            .environment(\.timeZone, TimeZone(identifier: "UTC") ?? .current)
            .navigationTitle(Sick256.pageTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("sick-cancel")
                }
            }
        }
        // The last day is never before the first: when the first day moves past it, it moves along.
        .onChange(of: firstDate) { _, _ in clampLast() }
        .onChange(of: first) { _, _ in clampLast() }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: DispatchQueue.main)) { _ in
            dayTick += 1
            if firstDate > todayDate { firstDate = todayDate }
            clampLast()
        }
        .accessibilityIdentifier("sick-page")
    }

    private func clampLast() {
        let least = parseDayKey(firstDay) ?? todayDate
        if lastDate < least { lastDate = least }
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.subheadline.weight(.bold)).foregroundStyle(Theme.illInk)
    }

    /* Three side by side, equal: the chosen one is full coral with white words, the others pale. */
    private func choice(_ words: String, on: Bool, id: String, _ pick: @escaping () -> Void) -> some View {
        Button { withAnimation(.easeInOut(duration: 0.12)) { pick() } } label: {
            Text(words)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(on ? Color.white : Theme.illInk)
                .lineLimit(1).minimumScaleFactor(0.8)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(on ? Theme.ill : Theme.illSurface))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func save() {
        guard keeper.notesReadable else { return }
        // Never silently: shown as saved only when it is on disk.
        if keeper.saveSick(first: firstDay, last: lastDay, changing: changing) { dismiss(); saved() } else { failed = true }
    }
}

/* The Today tab's mark while he is sick: a small coral "Sick". */
struct SickTabMark: View {
    @ObservedObject private var keeper = SuggestionKeeper.shared

    var body: some View {
        if keeper.sick != nil {
            Text("Sick").font(.system(size: 9, weight: .bold)).lineLimit(1).fixedSize()
                .foregroundStyle(.white)
                .padding(.horizontal, 4).padding(.vertical, 1)
                .background(Capsule().fill(Theme.ill))
                .overlay(Capsule().stroke(Theme.bg, lineWidth: 1))
                .accessibilityIdentifier("sick-tab-mark")
                .accessibilityLabel("Sick: training is paused")
        }
    }
}

/* The suggestions' own notes cannot be read: nothing is changed, and they rest. */
struct UnreadableNotesLine: View {
    var body: some View {
        Text(SuggestionKeeper.unreadableWords)
            .font(.footnote).foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("suggest-unreadable")
    }
}
