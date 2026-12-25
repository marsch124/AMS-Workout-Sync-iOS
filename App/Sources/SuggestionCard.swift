import AMSIcons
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
        if keeper.card != nil || keeper.todaysNotice != nil {
            VStack(alignment: .leading, spacing: 10) {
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
            Text(entry.record.trigger == .section5 ? RuleBookWords.illProposal(entry.headline) : entry.headline.bikeWords)
                .font(.headline).foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("suggestion-headline")
            Text(entry.why.bikeWords)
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
