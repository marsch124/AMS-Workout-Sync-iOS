import SwiftUI
import WorkoutCore

/*
 * The suggestion on Today, directly under the morning question, in the
 * plain voice: one change line, one reason line, and two buttons of the same
 * size in the plan's blue (blue means changing the plan, everywhere): "Take it"
 * filled, "Keep my plan" outlined (2.43, his pick; before both were outlined).
 * "Other choice" shows at most two more that also passed every limit.
 *
 * After "Take it" one line under the card's place says "Changed your plan: … · Undo"
 * until the day ends (2.49, TodayActionLine).
 */
struct SuggestionArea: View {
    @ObservedObject private var keeper = SuggestionKeeper.shared

    var body: some View {
        // 2.49: a taken card ("Changed … · Undo") and a kept one are lines of TodayActionsArea, right below.
        // 2.50.1: the ladder line counts only when it is drawn (during a way back the band says it) — else an empty card took room.
        let ladderShown = keeper.ladderStatus != nil && IllnessNow.status(keeper) == nil
        if ladderShown || keeper.card != nil || keeper.todaysNotice != nil {
            VStack(alignment: .leading, spacing: 10) {
                LadderLine()
                if let entry = keeper.card {
                    SuggestionCardView(entry: entry)
                }
                if let notice = keeper.todaysNotice {
                    Text(notice.text)
                        .font(.footnote).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier(notice.id)
                }
            }
            .onAppear { keeper.todayAppeared() }
        } else {
            // Nothing to show: no room taken either (the page spaces its rows 14 apart).
            Color.clear.frame(height: 0).padding(.top, -14)
                .accessibilityHidden(true)
                .onAppear { keeper.todayAppeared() }
        }
    }
}

struct SuggestionCardView: View {
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @ObservedObject private var claude = ClaudeClient.shared
    let entry: SuggestionEntry
    @State private var showingOthers = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            /* 2.49.5: a small "Suggestion" above, and the illness card asks its heading as a question. */
            Text(RuleBookWords.suggestionLabel.uppercased())
                .font(.caption.weight(.bold)).tracking(0.8).foregroundStyle(Theme.plan)
                .accessibilityIdentifier("suggestion-label")
            Text(entry.record.trigger == .section5 ? RuleBookWords.illProposal(entry.headline) : entry.headline)
                .font(.headline).foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("suggestion-headline")
            Text(entry.why)
                .font(.subheadline).foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("suggestion-why")
            if entry.claudePicked {
                Text("Picked by Claude from the rule book\u{2019}s choices")
                    .font(.caption).foregroundStyle(Theme.secondary)
                    .accessibilityIdentifier("suggestion-claude")
            } else if !entry.isReview, let trouble = claude.trouble {
                // Claude is on but could not choose, and only he can set it right: one calm line, the card works as ever.
                Text(trouble.cardLine)
                    .font(.caption).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("suggestion-claude-trouble")
            }

            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
            layout {
                if !entry.isReview {
                    EqualButton(title: RuleBookWords.takeWord(entry.record, choice: 0), id: "suggestion-take", filled: true) { keeper.take(0) }
                }
                EqualButton(title: RuleBookWords.keepWord(entry.record.trigger), id: "suggestion-keep") { keeper.keepPlan() }
            }
            .padding(.top, 2)

            if !entry.isReview && !entry.otherHeadlines.isEmpty {
                if showingOthers || debugOthers {
                    ForEach(Array(entry.otherHeadlines.prefix(2).enumerated()), id: \.offset) { i, words in
                        Button { keeper.take(i + 1) } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(words).font(.subheadline).foregroundStyle(Theme.text)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 4)
                                Text(RuleBookWords.takeWord(entry.record, choice: i + 1)).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.plan)
                            }
                            .padding(.horizontal, 10).padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.surface2))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("suggestion-other-\(i + 1)")
                    }
                } else {
                    Button(RuleBookWords.otherChoice) {
                        keeper.touched(entry.id)
                        withAnimation(.easeInOut(duration: 0.15)) { showingOthers = true }
                    }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.plan)
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("suggestion-other")
                }
            }

            // 2.49: what happens if he does not answer, and when.
            NextLine(text: TodayNext.card(closesOn: entry.record.closesOn, today: keeper.today, illness: entry.record.trigger == .section5), id: "suggestion-next")
            Text(RuleBookWords.footer)
                .font(.caption2).foregroundStyle(Theme.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        // Any touch on the card: Claude's late answer may no longer change its words.
        .simultaneousGesture(TapGesture().onEnded { keeper.touched(entry.id) })
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("suggestion-card")
    }

    private var debugOthers: Bool {
        #if DEBUG
        return keeper.debugShowsOthers
        #else
        return false
        #endif
    }
}

/* The two answers: same size. 2.43, his pick: "Take it" is filled (the one that changes the plan), "Keep my plan" outlined. */
private struct EqualButton: View {
    let title: String
    let id: String
    var filled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(filled ? Color.white : Theme.plan)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(filled ? Theme.plan : Color.clear))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.plan, lineWidth: 1.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

/*
 * While a pause or an illness step is on: one grey line on Today. 2.49: for the Stop sign's pause the
 * line is a button that opens the Stop sign page (where the pause ends), and it says what happens next.
 */
struct LadderLine: View {
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @State private var showingStop = false

    var body: some View {
        // 2.44: while a return runs, the status at the top of Today says it; the grey line stays for a pause.
        if let line = keeper.ladderStatus, IllnessNow.status(keeper) == nil {
            if keeper.paused {
                Button { showingStop = true } label: {
                    HStack(alignment: .center, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(line)
                                .font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("ladder-line")
                            NextLine(text: TodayNext.paused(since: keeper.ladder.from), id: "ladder-next")
                        }
                        Text("Open")
                            .font(.caption.weight(.semibold)).foregroundStyle(Theme.today)
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .overlay(Capsule().strokeBorder(Theme.today, lineWidth: 1))
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("ladder-open-stop")
                .sheet(isPresented: $showingStop) { StopSignView() }
            } else {
                Text(line)
                    .font(.footnote).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("ladder-line")
            }
        }
    }

    static func label(_ step: RBLadder) -> String? {
        switch step {
        case .paused: return RuleBookWords.pausedLabel
        case .rest: return RuleBookWords.restLabel
        default: return nil
        }
    }
}

/*
 * One small grey pill, "Not well?", at the foot of every session page (on Today the
 * Unwell face of "How do you feel?" opens the same plate since 2.35). It
 * opens a plate with the two ways in: "Stop sign" (2.49: opening it changes
 * nothing; its button pauses suggestions) and "I'm ill", which opens only the illness questions — a cold
 * never has to read the stop sign's words. The plate and both pages are one
 * sheet whose content changes, so nothing is dismissed and presented twice.
 * 2.50 (T10): every door says "Not well" (NotWellWords); the plate is titled "Not well",
 * its rows are "Stop sign" (red, first) and "Illness" (was "I'm ill").
 */
struct NotWellPill: View {
    enum Page: String, Identifiable {
        case plate, stop, ill
        var id: String { rawValue }
    }
    @State private var page: Page?

    var body: some View {
        // Grey and at the foot of the page (2.4.2): there when it is needed, never the
        // first thing the eye meets ("very prominent … does not feel positive", 25 Nov 2026).
        Button(NotWellWords.door) { page = .plate }
            .font(.caption)
            .buttonStyle(.bordered).controlSize(.mini).tint(Theme.secondary)
            .accessibilityIdentifier("not-well")
            .notWellSheet($page)
    }
}

extension View {
    /* The plate and its two pages, as one sheet: from the pill, and from the Unwell face on Today. */
    func notWellSheet(_ page: Binding<NotWellPill.Page?>) -> some View {
        sheet(item: page) { p in
            switch p {
            case .plate: NotWellPlate(pick: { page.wrappedValue = $0 }).presentationDetents([.medium])
            case .stop: StopSignView()
            case .ill: IllnessView()
            }
        }
    }
}

/* The plate: two rows, each a button with one line under its words. */
struct NotWellPlate: View {
    let pick: (NotWellPill.Page) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                // 2.50 (T10): Stop sign first, its word in red (red = danger, as everywhere).
                row(NotWellWords.stopSignChoice,
                    "Chest pain, unusual breathlessness, dizziness, a racing or uneven heartbeat. Opens the stop sign; nothing is paused until you tap its button.",
                    id: "stop-sign", page: .stop, tint: Theme.danger)
                row(NotWellWords.illnessChoice,
                    "A cold, fever or stomach bug. Opens the illness questions and the steps back.",
                    id: "ill-button", page: .ill)
                Spacer(minLength: 0)
            }
            .padding(16)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(NotWellWords.pageTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("not-well-close")
                }
            }
        }
    }

    private func row(_ title: String, _ line: String, id: String, page: NotWellPill.Page, tint: Color = Theme.text) -> some View {
        Button { pick(page) } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline).foregroundStyle(tint)
                Text(line).font(.subheadline).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(tint == Theme.danger ? Theme.danger : .clear, lineWidth: 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

/* On a session page: what the session shows while paused or resting, then the pill. */
struct StopSignButton: View {
    @ObservedObject private var keeper = SuggestionKeeper.shared
    var showsState = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            if showsState, let label = LadderLine.label(keeper.ladder.step) {
                Text(label).font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                    .accessibilityIdentifier("session-ladder")
            }
            NotWellPill()
        }
    }
}

/* "Something hurts?" — offered once, under "How hard was it?". */
struct HurtsAsk: View {
    @ObservedObject private var keeper = SuggestionKeeper.shared
    let workout: Workout

    static let places: [(id: String, word: String)] = [("calf", "Calf"), ("achilles", "Achilles"), ("knee", "Knee"), ("other", "Other")]
    /* 2.49: the answer to his tap, said on the spot: what the app noted and what it will do. */
    @State private var reply: [String] = HurtsAsk.debugReply

    /* AMSWS_HURTS=reply: the reply to an invented "Knee" tap. */
    private static var debugReply: [String] {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_HURTS"] == "reply" { return HurtFollowUp.tapReply(place: "knee") }
        #endif
        return []
    }

    var body: some View {
        if !reply.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(reply.enumerated()), id: \.offset) { i, line in
                    Text(line)
                        .font(i == 0 ? .subheadline.weight(.semibold) : .footnote)
                        .foregroundStyle(i == 0 ? Theme.text : Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("hurts-reply")
        } else if keeper.asksHurts(workout) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Something hurts?")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                    .accessibilityIdentifier("hurts-ask")
                FlowRow(spacing: 6) {
                    ForEach(Self.places, id: \.id) { p in
                        Button(p.word) { reply = HurtFollowUp.tapReply(place: p.id); keeper.hurts(p.id, session: workout.key) }
                            .settingsButton(tint: Theme.today)
                            .accessibilityIdentifier("hurts-\(p.id)")
                    }
                    Button("Nothing hurts") { reply = HurtFollowUp.tapReply(place: nil); keeper.hurts(nil, session: workout.key) }
                        .settingsButton(tint: Theme.today)
                        .accessibilityIdentifier("hurts-none")
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        }
    }
}

/* The one calm grey line under his own change. Never a block, never red, never a question. */
struct OwnEditNote: View {
    let text: String?
    var body: some View {
        if let text {
            Text(text)
                .font(.footnote).foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("own-edit-note")
        }
    }
}
