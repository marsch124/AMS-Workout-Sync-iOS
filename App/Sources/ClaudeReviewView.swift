import SwiftUI
import WorkoutCore

/* DEBUG picture switches for the two Claude pages (AMSWS_FAKE_CLAUDE goes with them: no network, no key). */
enum ClaudeDebug {
    /* AMSWS_CLAUDE_REVIEW=1: the card with an invented answer; =write: the card before it, with its button. */
    static var review: String? {
        #if DEBUG
        guard ClaudeKey.isFake else { return nil }
        return ProcessInfo.processInfo.environment["AMSWS_CLAUDE_REVIEW"]
        #else
        return nil
        #endif
    }

    /* AMSWS_CLAUDE_ASK=1: the page with one invented question and answer; =empty: the page with nothing asked yet. */
    static var ask: String? {
        #if DEBUG
        guard ClaudeKey.isFake else { return nil }
        return ProcessInfo.processInfo.environment["AMSWS_CLAUDE_ASK"]
        #else
        return nil
        #endif
    }

    static var forced: Bool { review != nil || ask != nil || ClaudeKey.isFake }
}

extension ClaudeClient {
    /* Claude is on (with a key), or a picture switch stands in for it. */
    var canWrite: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_ASK_BUTTON"] != nil { return true }
        #endif
        return isOn || ClaudeDebug.forced
    }
}

/* The reviews, one per week: a copy on this device, and since 2.75 on the shelf, so all his devices show the same ones. */
@MainActor
final class ClaudeReviewKeeper: ObservableObject {
    static let shared = ClaudeReviewKeeper()

    @Published private var own: [ClaudeSavedReview]
    @Published private(set) var busy = false
    @Published private(set) var message: String?
    private let storing: ClaudeReviewStoring
    /* A picture shows an invented answer and never keeps it. */
    private var inMemory: Bool { ClaudeDebug.review != nil }

    init(storing: ClaudeReviewStoring = UserDefaultsReviewStore()) {
        self.storing = storing
        own = storing.load()
    }

    private var shared: [ClaudeSavedReview] {
        if inMemory { return [] }
        let shelf = ShelfStore.shared
        return shelf.keys(prefix: ClaudeReviewShare.prefix).compactMap { shelf.value(ClaudeSavedReview.self, for: $0) }
    }

    /* Views that read this also observe the shelf, so a week written on another device appears by itself. */
    var saved: [ClaudeSavedReview] { ClaudeReviewShare.joined(own: own, shared: shared) }

    /*
     * Weeks written before 2.75 go on the shelf, after the first meeting with iCloud, so a week that is there
     * already stays. Once per launch: when nothing can be saved he is not told again at every meeting.
     */
    private var sharedOwn = false
    func shareOwn() {
        guard !sharedOwn, !inMemory else { return }
        sharedOwn = true
        share()
    }

    private func share() {
        let shelf = ShelfStore.shared
        let todo = ClaudeReviewShare.changes(own: own, shared: shared)
        for r in todo.add { guard shelf.set(r, for: ClaudeReviewShare.key(r.week)) else { return } }
        for week in todo.remove { shelf.remove(for: ClaudeReviewShare.key(week)) }
    }

    func review(for week: String) -> ClaudeSavedReview? {
        if ClaudeDebug.review == "1" {
            return own.first { $0.week == week } ?? ClaudeSavedReview(week: week, writtenAt: Date(), answer: ClaudeReview.invented)
        }
        if !inMemory, let r = ShelfStore.shared.value(ClaudeSavedReview.self, for: ClaudeReviewShare.key(week)) { return r }
        return own.first { $0.week == week }
    }

    /* `lookFirst` meets iCloud: a week another device has just written is shown, not paid for again. */
    func write(week: String, input: () -> RuleBookInput?, lookFirst: () async -> Void) async {
        guard !busy else { return }
        let client = ClaudeClient.shared
        busy = true
        message = nil
        await lookFirst()
        guard review(for: week) == nil else { busy = false; return }
        // Read after the look, so what another device has just brought is in the numbers.
        let facts = input().map { ClaudeReview.userText(from: $0, monday: week) } ?? ""
        guard !facts.isEmpty || ClaudeKey.isFake else {
            busy = false
            message = "The plan is not ready yet. Try again in a moment."
            return
        }
        let result = await client.run(kind: "review", label: "Wrote the week review",
                                      body: ClaudeReview.body(system: ClaudeReview.system, user: facts),
                                      fake: ClaudeReview.invented, read: { ClaudeReview.read($0, facts: facts) })
        busy = false
        switch result {
        case .answer(let answer):
            // Another device's week that came in meanwhile stays: the words never change under his eyes.
            guard review(for: week) == nil else { return }
            own = own.adding(ClaudeSavedReview(week: week, writtenAt: Date(), answer: answer))
            if !inMemory { storing.save(own); share() }
        case .notPassed(let why):
            message = why
        case .none:
            // A refusal only he can set right is said by the card's own calm line; a hiccup is said here.
            message = client.trouble == nil ? ClaudeReview.nothingCame : nil
        }
    }
}

/*
 * "Your week with Claude" on Today, from Sunday 17:00 until Monday night.
 * Off and invisible without a saved key and the switch on. The head is filled
 * with Today's green and holds the one question; the three to five lines stand under it.
 */
struct ClaudeReviewCard: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var client = ClaudeClient.shared
    @ObservedObject private var keeper = ClaudeReviewKeeper.shared
    @ObservedObject private var shelf = ShelfStore.shared
    @ObservedObject private var coach = CoachModel.shared

    var body: some View {
        let week = ClaudeReview.week(today: store.today)
        let shown = keeper.review(for: week)
        if client.canWrite, ClaudeDebug.review != nil || (ClaudeReview.inWindow(now: Date()) && store.book != nil) {
            card(week: week, review: shown)
        }
    }

    @ViewBuilder
    private func card(week: String, review: ClaudeSavedReview?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("YOUR WEEK WITH CLAUDE").font(.caption.weight(.bold)).tracking(1).opacity(0.85)
                if let review, !review.answer.question.isEmpty {   // 2.74: a question that failed the check is left out
                    Text(review.answer.question).font(.title3.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("claude-review-question")
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14).padding(.vertical, 12)
            .background(Theme.mainButton)

            VStack(alignment: .leading, spacing: 8) {
                if let review {
                    ForEach(Array(review.answer.lines.enumerated()), id: \.offset) { i, line in
                        Text(line).font(.subheadline).foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("claude-review-line-\(i + 1)")
                    }
                    Text("Written by Claude from this week\u{2019}s numbers. Kept under Settings \u{203A} Connections \u{203A} Claude.")
                        .font(.caption).foregroundStyle(Theme.secondary)
                } else {
                    Text(ClaudeReview.sentWords + " " + ClaudeReview.costWords)
                        .font(.footnote).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("claude-review-sent")
                    if let trouble = client.trouble {
                        Text(trouble.restLine).font(.footnote).foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("claude-review-trouble")
                    } else {
                        Button {
                            Task { await keeper.write(week: week, input: { SuggestionKeeper.shared.input(.evening) },
                                                      lookFirst: { await store.cloud.lookNow() }) }
                        } label: {
                            Text(keeper.busy ? "Writing\u{2026}" : "Write my week").font(.body.weight(.semibold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent).tint(Theme.mainButton)
                        .disabled(keeper.busy)
                        .accessibilityIdentifier("claude-review-write")
                    }
                    if let message = keeper.message {
                        Text(message).font(.footnote).foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("claude-review-message")
                    }
                }
                checkinRow(week: week)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Theme.surface)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("claude-review-card")
    }
}

extension ClaudeReviewCard {
    /* 2.42: the Sunday check-in lives in the Coach; this row leads there, or says why there is none this week. */
    @ViewBuilder
    fileprivate func checkinRow(week: String) -> some View {
        let written = coach.doc.checkin(week: week) != nil
        if let line = coach.checkinSkip?.words, !written {
            Text(line).font(.footnote).foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("claude-review-checkin-skip")
        }
        if written || !coach.doc.checkinOff {
            Button { coach.open() } label: {
                HStack(spacing: 6) {
                    Glyph(name: "icon-walk", size: 16)
                    Text(written ? "Open your Sunday check-in in Coach" : "Open in Coach")
                    if coach.doc.unreadCheckin == week { CheckinDot() }
                }
            }
            .settingsButton(tint: Theme.coach)
            .accessibilityIdentifier("claude-review-open-coach")
        }
    }
}

/* Settings → Claude, under the log: every week Claude has written about, newest first. */
struct ClaudeReviewList: View {
    @ObservedObject private var keeper = ClaudeReviewKeeper.shared
    @ObservedObject private var shelf = ShelfStore.shared

    var body: some View {
        SectionHeading(text: "Your weeks with Claude")
        let saved = keeper.saved
        let all = ClaudeDebug.review != nil && saved.isEmpty
            ? [ClaudeSavedReview(week: "2026-09-14", writtenAt: Date(), answer: ClaudeReview.invented)] : saved
        if all.isEmpty {
            Text("Nothing yet. On Sunday evening Today offers to write your week.")
                .font(.footnote).foregroundStyle(Theme.secondary).padding(.horizontal, 2)
        } else {
            ForEach(all) { r in
                Card {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("WEEK OF " + Dates.short(r.week).uppercased()).font(.caption.weight(.bold)).tracking(0.8)
                            .foregroundStyle(Theme.today)
                        ForEach(Array(r.answer.lines.enumerated()), id: \.offset) { _, line in
                            Text(line).font(.footnote).foregroundStyle(Theme.text)
                        }
                        if !r.answer.question.isEmpty { Text(r.answer.question).font(.footnote.weight(.semibold)).foregroundStyle(Theme.text) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("claude-review-saved-row")
            }
        }
    }
}
