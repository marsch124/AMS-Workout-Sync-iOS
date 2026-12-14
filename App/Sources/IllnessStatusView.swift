import SwiftUI
import WorkoutCore

/*
 * 2.44, his ask "how could I see in the main app that I'm getting back from an
 * illness?" and "if I'm sick, I don't need the rest of the screen that much"
 * (his yes to the picture, 13 Dec 2026).
 *
 * At the top of Today, while a return runs:
 *   resting   = a coral card: Resting after illness, day N, step 1 of 5,
 *               "No training today.", and the button "I feel well again"
 *               (asks since when, then sets Symptom-free since).
 *   any other = a green band: Back from illness, step k of n, the step and its day.
 * Both carry the five steps as a small bar; a tap opens The way back below.
 * The Today tab carries the same: a coral "Rest" or a green "2/5".
 */
@MainActor
enum IllnessNow {
    /* The return that is running, as shown on Today (same rule as The way back card on Today). */
    static func status(_ keeper: SuggestionKeeper) -> (ReturnLadder.Status, [ReturnLadder.Stair])? {
        #if DEBUG
        if let flag = ProcessInfo.processInfo.environment["AMSWS_LADDER"], flag != "done" {
            // Invented: "rest" = ill six days ago, still ill; "well" = the same, well since today; otherwise step 2 (ill nine days ago, well three days ago).
            let today = keeper.today
            let h = flag == "rest"
                ? RBHealthTaps(illSince: PlanView.addDays(today, -6), illness: .belowNeck)
                : flag == "well"
                ? RBHealthTaps(illSince: PlanView.addDays(today, -6), illness: .belowNeck, symptomFreeSince: today)
                : RBHealthTaps(illSince: PlanView.addDays(today, -9), illness: .belowNeck,
                               symptomFreeSince: PlanView.addDays(today, -3))
            let stairs = ReturnLadder.stairs(health: h, settings: RuleBookSettings(), today: today)
            return ReturnLadder.status(stairs, illSince: h.illSince, today: today, wellSince: h.symptomFreeSince).map { ($0, stairs) }
        }
        #endif
        guard keeper.readable else { return nil }
        guard keeper.ladderStatus != nil || keeper.ladder.step == .back else { return nil }
        let stairs = ReturnLadder.stairs(health: keeper.keep.health, settings: keeper.keep.settings, today: keeper.today)
        return ReturnLadder.status(stairs, illSince: keeper.keep.health.illSince, today: keeper.today, wellSince: keeper.keep.health.symptomFreeSince).map { ($0, stairs) }
    }

    /* 2.45: the way back ended yesterday — today alone a small "Back on your plan" note. */
    static func backToday(_ keeper: SuggestionKeeper) -> Bool {
        #if DEBUG
        if let flag = ProcessInfo.processInfo.environment["AMSWS_LADDER"] { return flag == "done" }
        #endif
        guard keeper.readable else { return false }
        return ReturnLadder.finished(health: keeper.keep.health, settings: keeper.keep.settings, today: keeper.today)
    }

    /* 2.46: what the way back came to (nil unless today is the note day). */
    static func summary(_ keeper: SuggestionKeeper) -> ReturnLadder.Summary? {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_LADDER"] == "done" {
            // Invented: ill 30 days ago, 6 days away, 5 easy sessions, 14 sessions in all.
            let t = keeper.today
            return ReturnLadder.Summary(illSince: PlanView.addDays(t, -30), backOn: t, daysAway: 6,
                                        easySessions: 5, allSessions: 14, wayBackDays: 30, hardDays: [PlanView.addDays(t, -20)])
        }
        #endif
        guard keeper.readable else { return nil }
        return ReturnLadder.summary(health: keeper.keep.health, settings: keeper.keep.settings,
                                    sessions: keeper.input(.morning)?.sessions ?? [], today: keeper.today)
    }
}

extension IllnessNow {
    /* 2.48: every finished way back, newest first — for the Progress row and its list. */
    static func history(_ keeper: SuggestionKeeper) -> [ReturnLadder.Summary] {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_LADDER"] == "done", let now = summary(keeper) {
            // Invented: a second, shorter way back in spring.
            let t = keeper.today
            guard ProcessInfo.processInfo.environment["AMSWS_LADDER_HISTORY"] != nil else { return [now] }
            return [now, ReturnLadder.Summary(illSince: PlanView.addDays(t, -250), backOn: PlanView.addDays(t, -236), daysAway: 4,
                                              easySessions: 3, allSessions: 7, wayBackDays: 14)]
        }
        #endif
        guard keeper.readable else { return [] }
        return ReturnLadder.history(past: keeper.keep.pastIllness, health: keeper.keep.health, settings: keeper.keep.settings,
                                    sessions: keeper.input(.morning)?.sessions ?? [], today: keeper.today)
    }

    /* 2.48: the rest days of the illness that runs or just ended: their sessions are skipped, not "behind". */
    static func restDays(_ keeper: SuggestionKeeper) -> Set<String> {
        guard keeper.readable else { return [] }
        return ReturnLadder.restDays(health: keeper.keep.health, settings: keeper.keep.settings, today: keeper.today)
    }

    /* 2.48: whether the plan was really made lighter for the step he is on. */
    static func cardWords(_ keeper: SuggestionKeeper, step: RBLadder) -> String? {
        guard keeper.readable, let ill = keeper.keep.health.illSince else { return nil }
        return ReturnLadder.cardWords(step: step, illSince: ill, entries: keeper.keep.entries, cardsHere: keeper.cardsOn, today: keeper.today)
    }

    /* 2.48: on an easy-only step, the newest session of this way back that went hard. */
    static func hardNow(_ keeper: SuggestionKeeper) -> ReturnLadder.HardNow? {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_LADDER_HARD"] != nil {
            return ReturnLadder.HardNow(day: PlanView.addDays(keeper.today, -1), effort: 8)
        }
        #endif
        guard keeper.readable else { return nil }
        return ReturnLadder.hardNow(health: keeper.keep.health, settings: keeper.keep.settings,
                                    sessions: keeper.input(.morning)?.sessions ?? [], today: keeper.today)
    }

    /* 2.47: the last finished way back, any day after it — for the Progress row. */
    static func lastSummary(_ keeper: SuggestionKeeper) -> ReturnLadder.Summary? {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_LADDER"] == "done" { return summary(keeper) }
        #endif
        guard keeper.readable else { return nil }
        return ReturnLadder.lastSummary(health: keeper.keep.health, settings: keeper.keep.settings,
                                        sessions: keeper.input(.morning)?.sessions ?? [], today: keeper.today)
    }
}

/* 2.46: the short page behind the "Back on your plan" note — figures only, each with its name. */
struct WayBackSummaryPage: View {
    let summary: ReturnLadder.Summary
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            WayBackFigures(summary: summary)
            .navigationTitle("Your way back")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("wayback-summary-done")
                }
            }
        }
        .accessibilityIdentifier("wayback-summary")
    }
}

/* 2.48: the figures of one way back — on the summary page and behind each line of the list in Progress. */
struct WayBackFigures: View {
    let summary: ReturnLadder.Summary

    var body: some View {
            List {
                Section {
                    row("Ill since", ReturnLadder.dayWords(summary.illSince))
                    row("Back on your plan", ReturnLadder.dayWords(summary.backOn))
                    row("Way back took", days(summary.wayBackDays))
                }
                Section {
                    row("Days away from training", days(summary.daysAway))
                    row("Easy sessions trained", "\(summary.easySessions)")
                    row("All sessions on the way back", "\(summary.allSessions)")
                } footer: {
                    Text("Away = from your first ill day until your first session done again. Easy = the two easy days, a cold and week 1.")
                }
                if let note = summary.hardNote {
                    /* 2.47: a gentle note when an easy session went hard. */
                    Section {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.circle").foregroundStyle(Theme.coachWarning)
                            Text(note).font(.subheadline).foregroundStyle(Theme.text)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityIdentifier("wayback-hard-note")
                    }
                }
            }
    }

    private func days(_ n: Int) -> String { n == 1 ? "1 day" : "\(n) days" }

    private func row(_ name: String, _ value: String) -> some View {
        HStack {
            Text(name).foregroundStyle(Theme.text)
            Spacer()
            Text(value).font(.body.weight(.semibold).monospacedDigit()).foregroundStyle(Theme.today)
        }
    }
}

/* 2.48: every finished way back, newest first; a line opens its figures. */
struct WayBackHistoryPage: View {
    let all: [ReturnLadder.Summary]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(all, id: \.illSince) { s in
                        NavigationLink {
                            WayBackFigures(summary: s).navigationTitle("Your way back")
                        } label: {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Back on \(ReturnLadder.dayWords(s.backOn)) \(String(s.backOn.prefix(4)))")
                                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                                Text("Ill since \(ReturnLadder.dayWords(s.illSince)) \u{00B7} way back took \(s.wayBackDays) days")
                                    .font(.footnote).foregroundStyle(Theme.secondary)
                            }
                        }
                        .accessibilityIdentifier("wayback-history-\(s.illSince)")
                    }
                } footer: {
                    Text("Every way back after illness you finished, newest first. Tap one for its figures.")
                }
            }
            .navigationTitle("Your ways back")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("wayback-history-done")
                }
            }
        }
        .accessibilityIdentifier("wayback-history")
    }
}

/* The card or the band, and The way back under it when opened. */
struct IllnessStatusArea: View {
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @Binding var open: Bool
    @State private var askingSince = false
    @State private var showingSummary = Self.startOpen
    private static var startOpen: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_LADDER_SUMMARY"] == "1"
        #else
        return false
        #endif
    }

    var body: some View {
        if let (s, stairs) = IllnessNow.status(keeper) {
            VStack(alignment: .leading, spacing: 10) {
                if s.resting { restCard(s, stairs) } else { band(s, stairs) }
                if s.step == .cold {
                    /* 2.48: a cold ends only when he says so — the button is here, not three pages away. */
                    Button { askingSince = true } label: {
                        Text("The cold is gone")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.today))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("ill-cold-gone")
                    .confirmationDialog("Since when have you felt well?", isPresented: $askingSince, titleVisibility: .visible) {
                        ForEach(sinceChoices(), id: \.day) { c in
                            Button(c.label) { keeper.symptomFree(since: c.day) }
                        }
                        Button("Cancel", role: .cancel) {}
                    }
                }
                if open { ReturnLadderCard(onToday: true, gap: 0) }
            }
        } else if IllnessNow.backToday(keeper) {
            backNote
        }
    }

    /* 2.45: the step's own picture (the same as on The way back list). */
    private func stepIcon(_ s: ReturnLadder.Status, ink: Color) -> some View {
        Glyph(name: ReturnLadderCard.icon(s.step), size: 26).foregroundStyle(ink)
            .accessibilityIdentifier("ill-step-icon")
    }

    /* 2.45: one day only, the day after the last step — words, no button. */
    private var backNote: some View {
        let sum = IllnessNow.summary(keeper)
        return Button { showingSummary = sum != nil } label: {
        HStack(alignment: .center, spacing: 10) {
            Glyph(name: "icon-plan", size: 24).foregroundStyle(Theme.today)
            VStack(alignment: .leading, spacing: 1) {
                Text("Back on your plan").font(.subheadline.weight(.bold)).foregroundStyle(Theme.text)
                Text("Your way back after illness is done. Train as your plan says.")
                    .font(.footnote).foregroundStyle(Theme.text.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
                if sum != nil {
                    /* 2.46: the screen says what a tap does. */
                    Text("See how it went \u{203A}").font(.footnote.weight(.semibold)).foregroundStyle(Theme.today)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.today.opacity(0.16)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.today, lineWidth: 1.5))
        .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("ill-back-note")
        .sheet(isPresented: $showingSummary) {
            if let sum { WayBackSummaryPage(summary: sum).presentationDetents([.height(640), .large]).presentationBackground(Theme.bg) }
        }
    }

    private func steps(_ stairs: [ReturnLadder.Stair], now: Color, ahead: Color) -> some View {
        HStack(spacing: 4) {
            ForEach(stairs) { st in
                Capsule()
                    .fill(st.state == .ahead ? Color.clear : now)
                    .overlay(Capsule().strokeBorder(st.state == .ahead ? ahead : .clear, lineWidth: 1))
                    .frame(height: 7)
                    .opacity(st.state == .done ? 0.55 : 1)
            }
        }
        .accessibilityHidden(true)
    }

    private func restCard(_ s: ReturnLadder.Status, _ stairs: [ReturnLadder.Stair]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                stepIcon(s, ink: Theme.illInk)
                VStack(alignment: .leading, spacing: 1) {
                    Text(s.title).font(.headline).foregroundStyle(Theme.text)
                    Text(s.line).font(.footnote.weight(.semibold)).foregroundStyle(Theme.illInk)
                }
                Spacer(minLength: 0)
            }
            Text("No training today.").font(.subheadline.weight(.bold)).foregroundStyle(Theme.text)
            if let well = ReturnLadder.wellWords(s, today: keeper.today) {
                /* 2.44.1: his tap shows at once — a green tick line with since when and the day back. */
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.today)
                    Text(well).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("ill-well-line")
            } else {
                Text("The next step starts once you have felt well for 2 full days. Your planned sessions are skipped while you rest. You do not make them up.")
                    .font(.footnote).foregroundStyle(Theme.text.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button { askingSince = true } label: {
                Text(s.wellSince == nil ? "I feel well again" : "Change since when")
                    .font(.headline).foregroundStyle(s.wellSince == nil ? .white : Theme.illInk)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(s.wellSince == nil ? Theme.ill : Theme.ill.opacity(0.14)))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("ill-well-again")
            .confirmationDialog("Since when have you felt well?", isPresented: $askingSince, titleVisibility: .visible) {
                ForEach(sinceChoices(), id: \.day) { c in
                    Button(c.label) { keeper.symptomFree(since: c.day) }
                }
                Button("Cancel", role: .cancel) {}
            }
            Button { withAnimation(.easeInOut(duration: 0.15)) { open.toggle() } } label: {
                VStack(alignment: .leading, spacing: 4) {
                    steps(stairs, now: Theme.ill, ahead: Theme.today)
                    HStack {
                        Text(open ? "Hide the steps back" : "Show the steps back")
                            .font(.footnote.weight(.semibold)).foregroundStyle(Theme.illInk)
                        Spacer()
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("ill-steps-toggle")
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.illSurface))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.ill, lineWidth: 1.5))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ill-status-card")
    }

    private func band(_ s: ReturnLadder.Status, _ stairs: [ReturnLadder.Stair]) -> some View {
        Button { withAnimation(.easeInOut(duration: 0.15)) { open.toggle() } } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .center, spacing: 10) {
                    stepIcon(s, ink: Theme.today)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(s.title).font(.subheadline.weight(.bold)).foregroundStyle(Theme.text)
                            .lineLimit(1).minimumScaleFactor(0.8)
                        Text(s.line).font(.footnote.weight(.semibold)).foregroundStyle(Theme.today)
                    }
                    Spacer(minLength: 2)
                    Text(open ? "Hide steps" : "Show steps").font(.caption.weight(.semibold)).foregroundStyle(Theme.today)
                }
                steps(stairs, now: Theme.today, ahead: Theme.today)
                if let hard = IllnessNow.hardNow(keeper) {
                    /* 2.48: the gentle note while it still helps — the same sign and colour as on the summary. */
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "exclamationmark.circle").font(.footnote).foregroundStyle(Theme.coachWarning)
                        Text(hard.words(today: keeper.today)).font(.footnote).foregroundStyle(Theme.text)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("ill-hard-now")
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.today.opacity(0.16)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.today, lineWidth: 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("ill-status-band")
    }

    private func sinceChoices() -> [(day: String, label: String)] {
        let today = keeper.today
        let ill = keeper.keep.health.illSince ?? today
        return [(today, "Today"), (PlanView.addDays(today, -1), "Yesterday"), (PlanView.addDays(today, -2), "2 days ago")]
            .filter { $0.0 >= ill }
            .map { (day: $0.0, label: $0.1) }
    }
}

/* The Today tab's mark while a return runs: coral "Rest", or green "2/5". */
struct IllnessTabMark: View {
    @ObservedObject private var keeper = SuggestionKeeper.shared

    var body: some View {
        if let (s, _) = IllnessNow.status(keeper) {
            /* 2.46: the step's picture in place of "2/5"; resting keeps the word Rest. */
            Group {
                if s.resting {
                    Text("Rest").font(.system(size: 9, weight: .bold)).lineLimit(1).fixedSize()
                } else {
                    Glyph(name: ReturnLadderCard.icon(s.step), size: 11)
                }
            }
                .foregroundStyle(.white)
                .padding(.horizontal, s.resting ? 4 : 3).padding(.vertical, s.resting ? 1 : 2)
                .background(Capsule().fill(s.resting ? Theme.ill : Theme.today))
                .overlay(Capsule().stroke(Theme.bg, lineWidth: 1))
                .accessibilityIdentifier("ill-tab-mark")
                .accessibilityLabel(s.resting ? "Resting after illness" : "Back from illness, step \(s.number) of \(s.count)")
        }
    }
}

/* "Easy only" on a session card while the step says so. */
struct EasyOnlyTag: View {
    var body: some View {
        Text("Easy only")
            .font(.caption2.weight(.bold))
            .foregroundStyle(Theme.today)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .background(Capsule().fill(Theme.today.opacity(0.16)))
            .accessibilityIdentifier("easy-only-tag")
    }
}
