import SwiftUI
import WorkoutCore

/*
 * 2.49 Sunday: one place for next week's changes. Under ONE heading, "Next
 * week": first the rules' offer ("Next week, tuned"), then the card of the
 * Coach's Sunday check-in, if it has one. The two engines stay two; Core's
 * NextWeekPair decides how they stand together: once he applies the Coach's
 * card the rules' offer is withdrawn with a line, and once he takes the rules'
 * offer the Coach's card is judged again against the changed plan and says so.
 *
 * The Coach's words stay in Coach (one button leads there); only its change
 * card is shown here, with the same Apply, Cancel and Undo as in the chat.
 */
struct NextWeekPairArea: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var tuner = NextWeekTuner.shared
    @ObservedObject private var shelf = ShelfStore.shared
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @ObservedObject private var coach = CoachModel.shared

    /* The Monday the offers are about: all of Sunday and all of Monday. */
    private var monday: String? {
        #if DEBUG
        // AMSWS_PAIR=1: both offers whatever the weekday (with AMSWS_TUNED and AMSWS_COACH=checkin), for pictures.
        if ProcessInfo.processInfo.environment["AMSWS_PAIR"] != nil {
            return CoachCheckin.nextMonday(week: ClaudeReview.week(today: store.today))
        }
        #endif
        return NextWeekPair.monday(today: store.today)
    }

    var body: some View {
        let rulesShown = tuner.shown(store: store)
        let message = monday.flatMap { coach.doc.checkin(week: PlanView.addDays($0, -7)) }
        let card = message?.card
        let rules: NextWeekPair.Rules = {
            switch rulesShown {
            case .card?: return .open
            case .stays?: return .stays
            case .changed?: return .taken
            case nil: return monday.map { tuner.taken(monday: $0, store: store) } == true ? .taken : .none
            }
        }()
        let coachState: NextWeekPair.Coach = {
            switch card?.state {
            case .open?: return .open
            case .applied?: return .applied
            case .cancelled?, .undone?: return .closed
            case nil: return .none
            }
        }()
        let fits = card.flatMap { c in CoachBreak253Now.input(.morning).map { CoachChange.stillFits(c, input: $0) } } ?? false
        let shown = NextWeekPair.judge(rules: rules, coach: coachState, coachFits: fits)
        let rulesVisible = shown.rules && rulesShown != nil

        Group {
            if rulesVisible || shown.rulesLine != nil || shown.coach || tuner.notice != nil {
                SectionHeading(text: NextWeekPair.heading)
                    .accessibilityIdentifier("next-week-heading")
                if rulesVisible || tuner.notice != nil { NextWeekTunedArea() }
                if let line = shown.rulesLine {
                    Text(line)
                        .font(.footnote).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 2)
                        .accessibilityIdentifier("tuned-withdrawn")
                }
                if shown.coach, let message, let card { coachPart(message, card, shown) }
                if let monday, rules == .open || coachState == .open {
                    NextLine(text: TodayNext.nextWeekOffers(monday: monday), id: "next-week-next").padding(.horizontal, 2)
                }
            } else {
                // Nothing to show: no room taken either (the page spaces its rows 14 apart).
                Color.clear.frame(height: 0).padding(.top, -14).accessibilityHidden(true)
            }
        }
        #if DEBUG
        // 2.49.4: tried again for a few seconds: on a fresh start the morning numbers it needs may not be read yet.
        .task {
            guard ProcessInfo.processInfo.environment["AMSWS_PAIR"] != nil else { return }
            for _ in 0..<20 where !coach.doc.messages.contains(where: { $0.card != nil }) {
                coach.debugCard(store: store)
                try? await Task.sleep(nanoseconds: 300_000_000)
            }
        }
        #endif
    }

    @ViewBuilder
    private func coachPart(_ message: CoachMessage, _ card: CoachCard, _ shown: NextWeekPair.Shown) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("FROM THE COACH\u{2019}S SUNDAY CHECK-IN")
                    .font(.caption2.weight(.bold)).tracking(0.8).foregroundStyle(Theme.coach)
                Spacer(minLength: 0)
                Button("Read it in Coach") { coach.open() }
                    .settingsButton(tint: Theme.coach)
                    .accessibilityIdentifier("next-week-open-coach")
            }
            if let line = shown.coachLine, shown.coachMayApply {
                Text(line)
                    .font(.footnote).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("next-week-coach-line")
            }
            CoachCardView(card: judged(card, shown), undoable: coach.undoable == message.id,
                          readiness: coach.undoReadiness(card, store: store),
                          cancel: { coach.cancel(message.id) },
                          apply: { coach.apply(message.id, store: store) },
                          undo: { coach.undo(message.id, store: store) })
                // The chat leaves room at the right of a card; Today does not.
                .padding(.trailing, -24)
            // Apply or Undo was refused: the Coach's own reason, never a silent tap.
            if card.state != .cancelled, let problem = coach.message {
                Text(problem)
                    .font(.footnote).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("next-week-coach-problem")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("next-week-coach")
    }

    /* A card that no longer fits the changed plan says so in its own warning line and offers no Apply (only here; the kept card is untouched). */
    private func judged(_ card: CoachCard, _ shown: NextWeekPair.Shown) -> CoachCard {
        guard card.state == .open, card.broken == nil, !shown.coachMayApply, let line = shown.coachLine else { return card }
        var c = card
        c.broken = line
        return c
    }
}
