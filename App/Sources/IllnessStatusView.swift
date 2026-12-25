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
            let h = debugTaps(flag, today: today)
            let stairs = ReturnLadder.stairs(health: h, settings: RuleBookSettings(), today: today)
            return ReturnLadder.status(stairs, illSince: h.illSince, today: today, wellSince: h.symptomFreeSince).map { ($0, stairs) }
        }
        #endif
        guard keeper.readable else { return nil }
        guard keeper.ladderStatus != nil || keeper.ladder.step == .back else { return nil }
        let stairs = ReturnLadder.stairs(health: keeper.keep.health, settings: keeper.keep.settings, today: keeper.today)
        return ReturnLadder.status(stairs, illSince: keeper.keep.health.illSince, today: keeper.today, wellSince: keeper.keep.health.symptomFreeSince).map { ($0, stairs) }
    }

    #if DEBUG
    /* Invented taps for pictures: AMSWS_LADDER = rest | well | long | notright | week2 | relapse | anything else (step 2). */
    static func debugTaps(_ flag: String, today: String) -> RBHealthTaps {
        switch flag {
        case "rest": return RBHealthTaps(illSince: PlanView.addDays(today, -6), illness: .belowNeck)
        case "well": return RBHealthTaps(illSince: PlanView.addDays(today, -6), illness: .belowNeck, symptomFreeSince: today)
        // 2.49: away 26 days, on day 3 of a 13-day week 1.
        case "long": return RBHealthTaps(illSince: PlanView.addDays(today, -28), illness: .belowNeck, symptomFreeSince: PlanView.addDays(today, -7))
        // 2.49: week 2, and "Just not right yet" tapped today.
        case "notright": return RBHealthTaps(illSince: PlanView.addDays(today, -19), illness: .belowNeck,
                                             symptomFreeSince: PlanView.addDays(today, -14), stillNotRight: [today])
        // 2.54: week 2 ("Three quarters"), nothing else tapped.
        case "week2": return RBHealthTaps(illSince: PlanView.addDays(today, -19), illness: .belowNeck,
                                          symptomFreeSince: PlanView.addDays(today, -14))
        // 2.49: "The illness is back" tapped today.
        case "relapse": return RBHealthTaps(illSince: PlanView.addDays(today, -9), illness: .belowNeck, illBack: [today])
        default: return RBHealthTaps(illSince: PlanView.addDays(today, -9), illness: .belowNeck,
                                     symptomFreeSince: PlanView.addDays(today, -3))
        }
    }
    #endif

    /* The taps the status on Today is drawn from (invented ones for a picture). */
    static func taps(_ keeper: SuggestionKeeper) -> RBHealthTaps? {
        #if DEBUG
        if let flag = ProcessInfo.processInfo.environment["AMSWS_LADDER"], flag != "done" { return debugTaps(flag, today: keeper.today) }
        #endif
        return keeper.readable ? keeper.keep.health : nil
    }

    /* 2.49: after "Not well after all" — what changed and what happens next. */
    static func notWellWords(_ keeper: SuggestionKeeper) -> String? {
        taps(keeper).flatMap { ReturnLadder.notWellWords(health: $0, settings: keeper.keep.settings, today: keeper.today) }
    }

    /* 2.49: away three weeks or more — the plan's later weeks may be too much. */
    static func longAwayWords(_ keeper: SuggestionKeeper) -> String? {
        taps(keeper).flatMap { ReturnLadder.longAwayWords(health: $0, settings: keeper.keep.settings, today: keeper.today) }
    }

    /* 2.49: ill close to the race (AMSWS_ILL_RACE=<days to go> draws it for a picture). */
    static func raceNote(_ keeper: SuggestionKeeper, raceDay: String?) -> ReturnLadder.RaceNote? {
        var day = raceDay
        var h = taps(keeper)
        #if DEBUG
        if let n = ProcessInfo.processInfo.environment["AMSWS_ILL_RACE"].flatMap({ Int($0) }) {
            day = PlanView.addDays(keeper.today, n)
            if h?.illSince == nil { h = debugTaps("step2", today: keeper.today) }
        }
        #endif
        guard let h else { return nil }
        return ReturnLadder.raceNote(health: h, settings: keeper.keep.settings, today: keeper.today, raceDay: day)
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
                                    sessions: keeper.input(.morning)?.sessions ?? [], today: keeper.today, past: keeper.keep.pastIllness)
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
        return ReturnLadder.restDays(health: keeper.keep.health, settings: keeper.keep.settings, today: keeper.today, past: keeper.keep.pastIllness)
    }

    /* 2.48: whether the plan was really made lighter for the step he is on. */
    static func cardWords(_ keeper: SuggestionKeeper, step: RBLadder) -> String? {
        guard keeper.readable, let ill = keeper.keep.health.illSince else { return nil }
        // 2.53: the app makes the days lighter itself, on every device — the line no longer says "on your iPhone".
        // A card he took on 2.52 still speaks for its days.
        if keeper.cardsOn, let old = ReturnLadder.cardWords(step: step, illSince: ill, entries: keeper.keep.entries, cardsHere: true, today: keeper.today,
                                                            since: keeper.ladder.from, coldRound: keeper.keep.health.illBack.count),
           old == "Your plan is made lighter for these days." { return old }
        let now = keeper.back
        return ReturnLadder.lighterWords(step: step, made: now.lighter, stopped: now.stopped && !now.lighter, waiting: now.waiting)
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
                                        sessions: keeper.input(.morning)?.sessions ?? [], today: keeper.today, past: keeper.keep.pastIllness)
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
                    Text("Away = from your first ill day until your first session done again. Easy = the steps Two easy days, Cold, and Half and all easy.")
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
                    Text(HereWords253.here("Every way back after illness you finished, newest first. Tap one for its figures."))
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
struct IllnessStatusArea<Title: View>: View {
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @Binding var open: Bool
    /* 2.50.1: the page's title row; "Not well after all" sits at its right while a way back runs. */
    @ViewBuilder var title: () -> Title
    @EnvironmentObject var store: Store
    @State private var askingSince = false
    /* 2.49: "Not well after all" asks "What is it?" first. */
    @State private var askingNotWell = false
    /* 2.53: the one sheet behind the Not well button. AMSWS_NOTWELL=1 opens it for a picture. */
    @State private var notWellPage: NotWellPill.Page? = {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_NOTWELL"] != nil { return .plate }
        #endif
        return nil
    }()
    /* 2.49: "I said it too early" leaves no mark of its own: its one line stays until the card changes again. */
    @State private var tookBack = false
    @State private var showingSummary = Self.startOpen
    private static var startOpen: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_LADDER_SUMMARY"] == "1"
        #else
        return false
        #endif
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .bottom, spacing: 8) {
                title()
                // 2.53 (his pick "One button, one sheet"): ONE Not well button, always here, wherever the plan lives in the app.
                if store.planLivesHere {
                    notWellButton(minHeight: 30, small: true).fixedSize().layoutPriority(1)
                }
            }
            area
        }
        .notWellSheet($notWellPage)
    }

    @ViewBuilder
    private var area: some View {
        let race = IllnessNow.raceNote(keeper, raceDay: RaceInfo.current(store)?.day)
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
                if let waits = keeper.back.waitingStep {
                    /* 2.53: a step moves on only after a session on it, or by his own tap. */
                    HStack(alignment: .center, spacing: 10) {
                        Text(BackPlan253.waitingLine(waits))
                            .font(.footnote).foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("ill-step-waits")
                        Button(BackPlan253.moveOnButton) { keeper.moveOn() }
                            .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 14).frame(minHeight: 34)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.today))
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("ill-move-on")
                    }
                    .padding(.horizontal, 2)
                }
                if keeper.back.due != nil, !keeper.back.lighter, keeper.back.stopped || keeper.back.waiting {
                    /* 2.53: the lighter days wait (for iCloud, or because he took them back): his own tap makes them. */
                    Button { keeper.lightenNow() } label: {
                        Text("Make the days lighter now")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.today))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("ill-lighten-now")
                }
                if !s.resting {
                    /* 2.49: on every step of the way back — the rest card carries its own. */
                    // The button itself is at the right of the title row (2.50.1); its answer line stays here.
                    notWellLine
                }
                if let long = IllnessNow.longAwayWords(keeper) {
                    /* 2.49: away three weeks or more — a gentle note (the orange sign), said for the whole way back. */
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "exclamationmark.circle").font(.footnote).foregroundStyle(Theme.coachWarning)
                        Text(long).font(.footnote).foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 2)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("ill-long-away")
                }
                if let race { IllRaceCard(note: race) }
                if open { ReturnLadderCard(onToday: true, gap: 0) }
            }
        } else if IllnessNow.backToday(keeper) {
            backNote
        } else if let race {
            /* The Stop sign alone, close to the race. */
            IllRaceCard(note: race)
        }
    }

    /* 2.49: what he may answer to "What is it?" on the step he is on (invented for a picture). */
    private var notWellChoices: [RBNotWell] {
        #if DEBUG
        if let h = IllnessNow.taps(keeper), ProcessInfo.processInfo.environment["AMSWS_LADDER"] != nil {
            return RuleBook.notWellChoices(h, keeper.keep.settings, today: keeper.today)
        }
        #endif
        return keeper.notWellChoices
    }

    /* 2.49: "Not well after all" — asks first, then the card says what changed. (Pale coral until 2.53.) */
    private func notWellButton(minHeight: CGFloat, small: Bool = false) -> some View {
        Button { notWellPage = .plate } label: {
            /* 2.49.5: a thermometer says "feeling ill" at a glance. 2.53: the words are "Not well" on every day. */
            Label(NotWellWords.door, systemImage: "thermometer.medium")
                // 2.54 (his ask, 25 Dec 2026): quiet, in the gear's colour — "I don't want the Not well button to pop".
                .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.settings)
                .lineLimit(1).minimumScaleFactor(0.8)
                .padding(.horizontal, small ? 14 : 0)
                .frame(maxWidth: small ? nil : .infinity, minHeight: minHeight)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.settings.opacity(0.14)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("ill-not-well")
    }

    @ViewBuilder
    private var notWellLine: some View {
        // "Taken back" is said only while he is resting again and has not said he feels well.
        let resting = IllnessNow.status(keeper).map { $0.0.resting && $0.0.wellSince == nil } ?? false
        if let words = IllnessNow.notWellWords(keeper) ?? ((tookBack || keeper.tookBackOn == keeper.today) && resting ? ReturnLadder.tookBackWords : nil) {
            Text(words).font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 2)
                .accessibilityIdentifier("ill-not-well-line")
        }
    }

    /* 2.45: the step's own picture (the same as on The way back list). */
    private func stepIcon(_ s: ReturnLadder.Status, ink: Color) -> some View {
        Glyph(name: ReturnLadderCard.icon(s.step), size: 26).foregroundStyle(ink)
            .accessibilityIdentifier("ill-step-icon")
    }

    /*
     * 2.54 (his ask): the band's own sign — the three growing bars, white on a round ground in the
     * way back's colour, the same on every step (the steps keep their own pictures in the list).
     */
    private var wayBackMark: some View {
        Glyph(name: "icon-progress", size: 22).foregroundStyle(.white)
            .frame(width: 38, height: 38)
            .background(Circle().fill(Theme.wayBackFill))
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
                Text("The next step starts once you have felt well for 2 full days. Your planned sessions are skipped while you rest. They are gone for good.")
                    .font(.footnote).foregroundStyle(Theme.text.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
            /* 2.49: what "Not well after all" changed (the illness is back, or the tap taken back). */
            notWellLine
            HStack(spacing: 8) {
                Button { askingSince = true } label: {
                    Text(s.wellSince == nil ? "I feel well again" : "Change since when")
                        .font(s.wellSince == nil ? .headline : .subheadline.weight(.semibold))
                        .foregroundStyle(s.wellSince == nil ? .white : Theme.illInk)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(s.wellSince == nil ? Theme.ill : Theme.ill.opacity(0.14)))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("ill-well-again")
                .confirmationDialog("Since when have you felt well?", isPresented: $askingSince, titleVisibility: .visible) {
                    ForEach(sinceChoices(), id: \.day) { c in
                        Button(c.label) { tookBack = false; keeper.symptomFree(since: c.day) }
                    }
                    if keeper.earliestWellDay == nil { Button(RuleBook.notWellTodayWords) {}.disabled(true) }
                    Button("Cancel", role: .cancel) {}
                }
                // 2.53: taking it back is behind the ONE Not well button beside the title (no second door here).
            }
            Button { withAnimation(.easeInOut(duration: 0.15)) { open.toggle() } } label: {
                VStack(alignment: .leading, spacing: 4) {
                    steps(stairs, now: Theme.ill, ahead: Theme.wayBack)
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
                    wayBackMark
                    VStack(alignment: .leading, spacing: 1) {
                        // 2.55 (his asks, 25 Dec 2026): the title is never cut (before: "step 4 o\u{2026}"), and "Show steps"
                        // is a small pill with an arrow, no words, in the title's row. The whole band is the button.
                        HStack(alignment: .center, spacing: 8) {
                            Text(s.title).font(.subheadline.weight(.bold)).foregroundStyle(Theme.text)
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                            Image(systemName: open ? "chevron.up" : "chevron.down")
                                .font(.footnote.weight(.bold)).foregroundStyle(.white)
                                .padding(.horizontal, 11).frame(minHeight: 20)
                                .background(Capsule().fill(Theme.wayBackFill))
                                .accessibilityHidden(true)
                        }
                        Text(s.line).font(.footnote.weight(.semibold)).foregroundStyle(Theme.wayBack)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        if let next = s.next {
                            /* 2.49.5: a step can last days; this says when the next one starts, by itself. */
                            Text(next).font(.caption).foregroundStyle(Theme.text.opacity(0.8))
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("ill-next-step")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                steps(stairs, now: Theme.wayBack, ahead: Theme.wayBack)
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
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.wayBack.opacity(0.16)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.wayBack, lineWidth: 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(open ? "Hides the steps" : "Shows the steps")
        .accessibilityIdentifier("ill-status-band")
    }

    private func sinceChoices() -> [(day: String, label: String)] {
        let today = keeper.today
        // After "The illness is back" no day before that tap may be chosen: the rest starts over from it.
        // 2.53: nor a day he answered "Not well" in the morning, nor one before it (SuggestionKeeper.earliestWellDay).
        let ill = keeper.earliestWellDay ?? PlanView.addDays(today, 1)
        return [(today, "Today"), (PlanView.addDays(today, -1), "Yesterday"), (PlanView.addDays(today, -2), "2 days ago")]
            .filter { $0.0 >= ill }
            .map { (day: $0.0, label: $0.1) }
    }
}

/*
 * 2.49: ill close to the race — one calm card under the illness status on Today. Fixed words from the
 * rule book (ReturnLadder.raceNote): what the steps mean for race day, and whose decision starting is.
 * No button: it changes nothing.
 */
struct IllRaceCard: View {
    let note: ReturnLadder.RaceNote

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Glyph(name: "icon-race", size: 20).foregroundStyle(RaceLook.ink)
                Text(note.title).font(.subheadline.weight(.bold)).foregroundStyle(Theme.text)
            }
            ForEach(Array(note.lines.enumerated()), id: \.offset) { i, line in
                Text(line)
                    .font(i == note.lines.count - 1 ? .caption.italic() : .footnote)
                    .foregroundStyle(i == note.lines.count - 1 ? Theme.secondary : Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("ill-race-card")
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
                    Glyph(name: "icon-progress", size: 11)
                }
            }
                .foregroundStyle(.white)
                .padding(.horizontal, s.resting ? 4 : 3).padding(.vertical, s.resting ? 1 : 2)
                .background(Capsule().fill(s.resting ? Theme.ill : Theme.wayBackFill))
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
            .foregroundStyle(Theme.wayBack)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .background(Capsule().fill(Theme.wayBack.opacity(0.16)))
            .accessibilityIdentifier("easy-only-tag")
    }
}
