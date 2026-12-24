import SwiftUI
import WorkoutCore

/*
 * The stop sign (spec section 5). Its words are fixed and come from the rule
 * book as they are — this page adds no advice of its own and never reads a
 * watch number. The heading alone is in the app's red.
 *
 * 2.49: opening the page changes nothing. The pause starts only when he taps
 * "Pause suggestions" (which also puts away a card that was open); before the
 * tap the page says what the tap does and how the pause ends. "I tapped this
 * by mistake" takes it back the same day; after that only "A doctor has seen
 * me" ends the pause. A pause an older build started by opening the page is
 * the same pause: it reads here the same and ends the same way.
 *
 * The illness questions have a page of their own (IllnessView): a cold never
 * has to read "Stop training now".
 */
struct StopSignView: View {
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if !keeper.notesReadable { UnreadableNotesLine() }
                    VStack(alignment: .leading, spacing: 8) {
                        Text(RuleBookWords.stopSignTitle)
                            .font(.title3.weight(.bold)).foregroundStyle(Theme.danger)
                            .accessibilityIdentifier("stop-title")
                        Text(RuleBookWords.stopSignSigns).font(.body).foregroundStyle(Theme.text)
                        Text(RuleBookWords.stopSignDoctor).font(.body).foregroundStyle(Theme.text)
                        if keeper.paused {
                            // Paused (by the button, or by an older build on opening): since when, and the one way out.
                            ForEach(TodayNext.whilePaused(since: keeper.ladder.from, today: keeper.today), id: \.self) { line in
                                Text(line).font(.subheadline).foregroundStyle(Theme.secondary)
                            }
                            HStack(spacing: 8) {
                                Text(RuleBookWords.pausedLabel).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                                    .accessibilityIdentifier("stop-paused")
                                Button(RuleBookWords.doctorSeenButton) { keeper.doctorSeen() }
                                    .settingsButton(tint: Theme.today, filled: true)
                                    .accessibilityIdentifier("stop-doctor")
                            }
                            .padding(.top, 2)
                        } else {
                            // Not paused: what the tap does and how the pause ends, then the tap itself.
                            ForEach(TodayNext.beforePause, id: \.self) { line in
                                Text(line).font(.subheadline).foregroundStyle(Theme.secondary)
                            }
                            Button { keeper.pauseForStopSign() } label: {
                                Text(TodayNext.pauseButton).font(.headline).frame(maxWidth: .infinity, minHeight: 40)
                            }
                            .buttonStyle(.borderedProminent).tint(Theme.mainButton)
                            .disabled(!keeper.notesReadable)
                            .accessibilityIdentifier("stop-pause")
                        }
                        Text(RuleBookWords.stopSignFooter).font(.caption).italic().foregroundStyle(Theme.secondary)
                        if keeper.mayUndoStopSign {
                            Button(TodayNext.pauseByMistake) {
                                keeper.stopSignByMistake()
                                dismiss()
                            }
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.secondary)
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("stop-mistake")
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
                }
                .padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Stop sign")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("stop-close")
                }
            }
        }
    }
}

/* "I'm ill": only the illness questions, and the steps back. */
struct IllnessView: View {
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @Environment(\.dismiss) private var dismiss
    @State private var freeSince = Date()
    @State private var illSince = Date()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if !keeper.notesReadable { UnreadableNotesLine() }
                    content
                    ReturnLadderCard(gap: 12)
                }
                .padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(NotWellWords.illnessChoice)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("ill-close")
                }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        let state = keeper.ladder
        let health = keeper.keep.health
        VStack(alignment: .leading, spacing: 10) {
            if state.step != .none && state.step != .paused {
                Text(state.text)
                    .font(.subheadline).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("stop-step")
            }

            // A new illness, or a relapse, can be told whenever he is not already resting or paused.
            if state.step != .rest && state.step != .paused && !keeper.mayUndoIll {
                // 2.53: the first ill day may be an earlier day (before: always today).
                HStack(spacing: 8) {
                    Text(NotWellWords.sinceWhen).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                    DatePicker(NotWellWords.sinceWhen, selection: $illSince,
                               in: (parseDayKey(RuleBook.illSinceChoices(today: keeper.today).lowerBound) ?? Date.distantPast)...(parseDayKey(keeper.today) ?? Date()),
                               displayedComponents: .date)
                        .labelsHidden()
                        .environment(\.timeZone, TimeZone(identifier: "UTC") ?? .current)
                        .accessibilityIdentifier("ill-since")
                }
                Text(RuleBookWords.illQuestion).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                FlowRow(spacing: 6) {
                    Button(RuleBookWords.illYes) { keeper.ill(.belowNeck, since: dayKey(illSince)) }
                        .settingsButton(tint: Theme.today)
                        .accessibilityIdentifier("stop-fever")
                    Button(RuleBookWords.illNo) { keeper.ill(.aboveNeck, since: dayKey(illSince)) }
                        .settingsButton(tint: Theme.today)
                        .accessibilityIdentifier("stop-neck")
                }
                .disabled(!keeper.notesReadable)
            }

            // Still ill: the day the symptoms went.
            if let since = health.illSince, health.symptomFreeSince == nil, state.step == .rest || state.step == .cold {
                HStack(spacing: 8) {
                    Text("I have felt well since").font(.subheadline).foregroundStyle(Theme.text)
                    DatePicker("I have felt well since", selection: $freeSince,
                               in: (parseDayKey(keeper.earliestWellDay ?? since) ?? Date.distantPast)...(parseDayKey(keeper.today) ?? Date()),
                               displayedComponents: .date)
                        .labelsHidden()
                        .environment(\.timeZone, TimeZone(identifier: "UTC") ?? .current)
                    Button("Save") { if let day = dayKey(freeSince) { keeper.symptomFree(since: day) } }
                        .settingsButton(tint: Theme.today, filled: true)
                        .accessibilityIdentifier("stop-free")
                        .disabled(keeper.earliestWellDay == nil)
                }
                if keeper.earliestWellDay == nil {
                    // 2.53: never a day he answered "Not well" in the morning.
                    Text(RuleBook.notWellTodayWords).font(.footnote).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("ill-well-refused")
                }
            }

            // 2.49: "Still not right" (week 1 only) is now "Not well after all" on Today's illness status, on every step.

            if keeper.mayUndoIll {
                Button(HereWords253.here("I tapped this by mistake")) { keeper.illByMistake() }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.secondary)
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("ill-mistake")
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .onAppear { freeSince = parseDayKey(keeper.today) ?? Date(); illSince = freeSince }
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
