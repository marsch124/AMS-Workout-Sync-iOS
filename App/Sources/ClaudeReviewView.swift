import SwiftUI
import WorkoutCore

/* DEBUG picture switches for the two Claude pages (AMSWS_FAKE_CLAUDE goes with them: no network, no key). */
enum ClaudeDebug {
    /* AMSWS_CLAUDE_REVIEW=1: an invented week; =answered: with his answer and the reply; =write: before it, with its button; =little: too little to ask about. */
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
     * After every meeting with iCloud: what the shelf lacks goes on it (weeks from before 2.75, and the copy of a
     * week that counts, when another device's stands there). The rule is the same everywhere, so it comes to rest.
     * After a save that failed he is not told again at every meeting: the next launch tries once more.
     */
    private var shareFailed = false
    func shareOwn() {
        guard !shareFailed, !inMemory else { return }
        share()
    }

    private func share() {
        let shelf = ShelfStore.shared
        let todo = ClaudeReviewShare.changes(own: own, shared: shared)
        for r in todo.add { guard shelf.set(r, for: ClaudeReviewShare.key(r.week)) else { shareFailed = true; return } }
        for week in todo.remove { shelf.remove(for: ClaudeReviewShare.key(week)) }
    }

    func review(for week: String) -> ClaudeSavedReview? {
        if let mode = ClaudeDebug.review, mode == "1" || mode == "answered" {
            if let r = own.first(where: { $0.week == week }) { return r }
            var letter = WeekAsk276.invented
            if mode == "answered" { letter.answer = letter.answers[1]; letter.reply = WeekAsk276.inventedReply }
            return ClaudeSavedReview(week: week, writtenAt: Date(timeIntervalSince1970: 0), letter: letter)
        }
        return saved.first { $0.week == week }
    }

    /* What the app works out for the week, with last Sunday's words and his answer to them. Breaks count up to the end of next week. */
    func study(week: String, onlyWhether: Bool = false) -> WeekStudy276? {
        let keeper = SuggestionKeeper.shared
        return keeper.input(.evening).map { input in
            WeekStudy276.make(from: input, monday: week, offDays: Set(keeper.breaks.flatMap { $0.days(today: PlanView.addDays(week, 13)) }),
                              before: review(for: PlanView.addDays(week, -7)), onlyWhether: onlyWhether)
        }
    }

    /* 2.77: Claude's words for this one session, for its page. */
    func advice(for key: String, today: String) -> String? {
        let keeper = SuggestionKeeper.shared
        guard ClaudeClient.shared.canWrite else { return nil }
        #if DEBUG
        // Picture: AMSWS_CLAUDE_ADVICE=1, the invented words on whatever session is open.
        if ClaudeKey.isFake, ProcessInfo.processInfo.environment["AMSWS_CLAUDE_ADVICE"] != nil {
            return keeper.input(.evening)?.sessions.first(where: { $0.id == key })?.status == .open ? WeekAsk276.invented.how : nil
        }
        #endif
        // Most pages have none: that is known before the plan is looked at.
        let named = saved.filter { $0.letter?.next?.session == key }
        guard !named.isEmpty, let s = keeper.input(.evening)?.sessions.first(where: { $0.id == key }) else { return nil }
        return WeekAdvice277.words(for: s, in: named, today: today, offDays: Set(keeper.breaks.flatMap { $0.days(today: s.day) }))
    }

    /* `lookFirst` meets iCloud: a week another device has just written is shown, not paid for again. */
    func write(week: String, lookFirst: () async -> Void) async {
        guard !busy else { return }
        let client = ClaudeClient.shared
        busy = true
        message = nil
        await lookFirst()
        guard review(for: week) == nil else { busy = false; return }
        // Worked out after the look, so what another device has just brought is in the numbers.
        guard let study = study(week: week) ?? (ClaudeKey.isFake ? WeekStudy276() : nil) else {
            busy = false
            message = "The plan is not ready yet. Try again in a moment."
            return
        }
        if study.tooLittle != nil, !ClaudeKey.isFake { busy = false; return }   // the card says why
        let result = await client.run(kind: "review", label: "Wrote the week review", body: WeekAsk276.body(study),
                                      fake: WeekAsk276.invented, read: { WeekAsk276.read($0, study: study) })
        busy = false
        switch result {
        case .answer(let letter):
            // Another device's week that came in meanwhile stays: the words never change under his eyes.
            guard review(for: week) == nil else { return }
            own = own.adding(ClaudeSavedReview(week: week, writtenAt: Date(), letter: letter))
            if !inMemory { storing.save(own); share() }
        case .notPassed(let why):
            message = why
        case .none:
            // A refusal only he can set right is said by the card's own calm line; a hiccup is said here.
            message = client.trouble == nil ? ClaudeReview.nothingCame : nil
        }
    }

    // MARK: his answer to Claude's question

    @Published private(set) var replying = false
    @Published private(set) var replyMessage: String?

    /* Kept first, then sent: closed in the middle, his answer is still there with "Send again". */
    func answer(week: String, _ raw: String) async {
        guard !replying, !busy, let words = WeekAsk276.cleanAnswer(raw), var r = review(for: week), var letter = r.letter, letter.reply == nil else { return }
        replying = true
        defer { replying = false }
        replyMessage = nil
        letter.answer = words
        letter.answeredAt = Date()
        // Pain and illness never leave the device: the app answers itself.
        let gate = WeekAsk276.gate(words)
        if gate != .open { letter.reply = gate == .doctor ? ClaudeAsk.doctorLine : ClaudeAsk.doctorPointer + " Your training you can talk about in Coach." }
        r.letter = letter
        keep(r)
        guard gate == .open else { return }
        guard let study = study(week: week) ?? (ClaudeKey.isFake ? WeekStudy276() : nil) else {
            replyMessage = "The plan is not ready yet. Try again in a moment."
            return
        }
        let client = ClaudeClient.shared
        let asked = letter, askedReview = r
        let result = await client.run(kind: "review", label: "Replied to your answer", body: WeekAsk276.replyBody(asked, answer: words, study: study),
                                      fake: WeekAsk276.inventedReply, read: { WeekAsk276.readReply($0, letter: asked, answer: words, study: study) })
        switch result {
        case .answer(let text):
            // Another device may have answered, or its own week may stand here now: a reply never goes under another question.
            guard var now = review(for: week), now.isSame(as: askedReview), now.letter?.reply == nil else { return }
            now.letter?.answer = words
            now.letter?.reply = text
            keep(now)
        case .notPassed(let why): replyMessage = why
        case .none: replyMessage = client.trouble?.restLine ?? "No reply came back. Your answer is kept."
        }
    }

    private func keep(_ r: ClaudeSavedReview) {
        own = own.adding(r)
        guard !inMemory else { return }
        storing.save(own)
        ShelfStore.shared.set(r, for: ClaudeReviewShare.key(r.week))
    }
}

/*
 * "Your week with Claude" on Today, from Sunday 17:00 until Monday night.
 * Off and invisible without a saved key and the switch on. Before: one button. After: the one thing worth
 * knowing in the head, what shows it, why it matters, the session of next week where it counts, and one
 * question he answers with a tap; Claude replies on the card.
 */
struct ClaudeReviewCard: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var client = ClaudeClient.shared
    @ObservedObject private var keeper = ClaudeReviewKeeper.shared
    @ObservedObject private var shelf = ShelfStore.shared
    @State private var sentOpen = false
    @State private var typing = false
    @State private var typed = ""
    @FocusState private var inField: Bool

    var body: some View {
        let week = ClaudeReview.week(today: store.today)
        if client.canWrite, ClaudeDebug.review != nil || (ClaudeReview.inWindow(now: Date()) && store.book != nil) {
            let review = keeper.review(for: week)
            if let review, let letter = review.letter {
                shell(letter.insight) { written(letter, week: week) }
            } else if let review {
                // A week written before 2.76 keeps its lines.
                shell(review.answer.question.isEmpty ? "What Claude saw" : review.answer.question) { lines(review.answer.lines) }
            } else if whether(week)?.nothingPlanned == true {
                EmptyView()
            } else if let why = tooLittle(week) {
                shell("Nothing to compare yet") {
                    Text(why).font(.subheadline).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("claude-review-little")
                }
            } else {
                shell("What did this week show?") { before(week) }
            }
        }
    }

    private func tooLittle(_ week: String) -> String? {
        if ClaudeDebug.review == "little" { return "You had 5 days off this week. Your next look back is on Sunday 27 Sep." }
        return whether(week)?.tooLittle
    }

    private func whether(_ week: String) -> WeekStudy276? {
        ClaudeKey.isFake || keeper.busy ? nil : keeper.study(week: week, onlyWhether: true)
    }

    private func shell<V: View>(_ title: String, @ViewBuilder _ inside: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text("YOUR WEEK WITH CLAUDE").font(.caption.weight(.bold)).tracking(1).opacity(0.85)
                Text(title).font(.title3.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("claude-review-title")
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(Theme.mainButton)
            VStack(alignment: .leading, spacing: 10) { inside() }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Theme.surface)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("claude-review-card")
    }

    // MARK: before

    @ViewBuilder private func before(_ week: String) -> some View {
        Text("Claude compares it with your last weeks and tells you one thing you may not have seen, and what to do with it next week.")
            .font(.subheadline).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
        if let trouble = client.trouble {
            Text(trouble.restLine).font(.footnote).foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("claude-review-trouble")
        } else {
            Button {
                Task { await keeper.write(week: week, lookFirst: { await store.cloud.lookNow() }) }
            } label: {
                HStack(spacing: 8) {
                    if keeper.busy { SwiftUI.ProgressView().tint(.white) }
                    Text(keeper.busy ? "Claude is reading your week\u{2026}" : (keeper.message == nil ? "Ask Claude" : "Try again")).font(.body.weight(.semibold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity).frame(minHeight: 40)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.mainButton))
            }
            .buttonStyle(.plain)
            .allowsHitTesting(!keeper.busy)
            .accessibilityIdentifier("claude-review-write")
        }
        if let message = keeper.message {
            Text(message).font(.footnote).foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("claude-review-message")
        }
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("Up to a minute \u{00B7} a few cents").font(.footnote).foregroundStyle(Theme.secondary)
            Spacer(minLength: 0)
            Button { sentOpen.toggle() } label: {
                HStack(spacing: 4) {
                    Text("What is sent")
                    Image(systemName: sentOpen ? "chevron.up" : "chevron.down").font(.caption2.weight(.bold))
                }
                .font(.footnote.weight(.semibold)).foregroundStyle(Theme.today).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("claude-review-what")
        }
        if sentOpen {
            Text(WeekAsk276.sentWords + " " + ClaudeReview.costWords)
                .font(.footnote).foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("claude-review-sent")
        }
    }

    private func lines(_ all: [String]) -> some View {
        ForEach(Array(all.enumerated()), id: \.offset) { i, line in
            Text(line).font(.subheadline).foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("claude-review-line-\(i + 1)")
        }
    }

    // MARK: written

    @ViewBuilder private func written(_ letter: WeekLetter276, week: String) -> some View {
        if let chart = letter.chart { WeekChartView(chart: chart).accessibilityIdentifier("claude-review-chart") }
        if letter.showsSeen { words(letter.seen).accessibilityIdentifier("claude-review-seen") }
        if !letter.matters.isEmpty {
            part("WHY IT MATTERS", Theme.today) { words(letter.matters).accessibilityIdentifier("claude-review-matters") }
        }
        if let next = letter.next, let title = letter.nextTitle {
            part("NEXT WEEK", Theme.plan) {
                HStack(alignment: .top, spacing: 10) {
                    Glyph(name: "icon-" + (["swim", "bike", "run", "strength"].contains(next.sport) ? next.sport : "progress"), size: 24)
                        .foregroundStyle(Theme.sportInk(next.sport))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                        words(letter.how)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("claude-review-next")
            }
            .padding(10).background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.tomorrow))
        }
        if !letter.question.isEmpty {
            part("CLAUDE ASKS YOU", Theme.coach) { question(letter, week: week) }
                .padding(10).background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.coachGround))
        }
    }

    @ViewBuilder private func question(_ letter: WeekLetter276, week: String) -> some View {
        Text(letter.question).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("claude-review-question")
        if let answer = letter.answer {
            Text(answer).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 11).padding(.vertical, 4).frame(minHeight: 28)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.coachFill))
                .accessibilityIdentifier("claude-review-answered")
            if let reply = letter.reply {
                words(reply).accessibilityIdentifier("claude-review-reply")
                Button { talkMore(letter, week: week) } label: {
                    HStack(spacing: 5) { Glyph(name: "icon-walk", size: 20); Text("Talk more in Coach") }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.coach).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("claude-review-open-coach")
            } else {
                // The device that did not ask looks again every few seconds: the reply may be on its way.
                TimelineView(.periodic(from: .now, by: 5)) { time in
                    if keeper.replying || (keeper.replyMessage == nil && (letter.answeredAt.map { time.date.timeIntervalSince($0) < 90 } ?? false)) {
                        HStack(spacing: 8) {
                            SwiftUI.ProgressView().tint(Theme.coach)
                            Text("Claude is replying\u{2026}").font(.footnote).foregroundStyle(Theme.secondary)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(keeper.replyMessage ?? "No reply came back. Your answer is kept.").font(.footnote).foregroundStyle(Theme.text)
                                .fixedSize(horizontal: false, vertical: true)
                            chip("Send again", id: "claude-review-again") { Task { await keeper.answer(week: week, answer) } }
                        }
                    }
                }
            }
        } else {
            FlowRow(spacing: 6) {
                ForEach(Array(letter.answers.enumerated()), id: \.offset) { i, a in
                    chip(a, id: "claude-review-chip-\(i + 1)") { typing = false; Task { await keeper.answer(week: week, a) } }
                }
                chip(letter.answers.isEmpty ? "Answer\u{2026}" : "Something else\u{2026}", id: "claude-review-own") { typing.toggle(); inField = typing }
            }
            if typing {
                HStack(spacing: 8) {
                    TextField("Your answer", text: $typed)
                        .textFieldStyle(.plain).focused($inField)
                        .font(.subheadline)
                        .padding(.horizontal, 10).frame(minHeight: 34)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.surface)).overlay(FieldEdge(radius: 10))
                        .onSubmit { sendTyped(week) }
                        .accessibilityIdentifier("claude-review-field")
                    Button("Send") { sendTyped(week) }
                        .buttonStyle(.borderedProminent).tint(Theme.coachFill)
                        .accessibilityIdentifier("claude-review-send")
                }
            }
            Text("Tap an answer. Claude replies here.").font(.footnote).foregroundStyle(Theme.secondary)
        }
    }

    private func sendTyped(_ week: String) {
        guard WeekAsk276.cleanAnswer(typed) != nil else { return }
        let words = typed
        typed = ""; typing = false
        Task { await keeper.answer(week: week, words) }
    }

    private func talkMore(_ letter: WeekLetter276, week: String) {
        CoachModel.shared.open(focus: CoachFocus(key: "week|" + week, label: "your week: " + letter.question,
                                                 about: WeekAsk276.about(letter, week: week), state: .open, chips: []))
    }

    private func chip(_ text: String, id: String, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.coach)
                .padding(.horizontal, 11).frame(minHeight: 30)
                .background(Capsule().fill(Theme.coachSurface))
                .overlay(Capsule().strokeBorder(Theme.coach, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private func words(_ text: String) -> some View {
        Text(text).font(.subheadline).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
    }

    private func part<V: View>(_ name: String, _ hue: Color, @ViewBuilder _ inside: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(name).font(.caption.weight(.bold)).tracking(0.8).foregroundStyle(hue)
            inside()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/* 2.77: the same blue box as NEXT WEEK on the card, on the page of the session it is about, until that is done. */
struct ClaudeAdviceBox: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var client = ClaudeClient.shared
    @ObservedObject private var keeper = ClaudeReviewKeeper.shared
    @ObservedObject private var shelf = ShelfStore.shared
    /* A day off entered while the page is open takes the box away at once. */
    @ObservedObject private var suggestions = SuggestionKeeper.shared
    let key: String

    var body: some View {
        if let words = keeper.advice(for: key, today: store.today) {
            VStack(alignment: .leading, spacing: 4) {
                Text("CLAUDE\u{2019}S ADVICE").font(.caption.weight(.bold)).tracking(0.8).foregroundStyle(Theme.plan)
                Text(words).font(.subheadline).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10).background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.tomorrow))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("session-claude-advice")
        }
    }
}

/* What shows it: this week in full colour beside the weeks before, or one bar per sport; the line is the plan. */
private struct WeekChartView: View {
    let chart: WeekChart276
    private let full: CGFloat = 78
    /* Effort uses half the scale of 1 to 10 at most weeks: the bars are drawn against the tallest thing shown. */
    private var top: Double { max(chart.bars.map(\.height).max() ?? 1, chart.line ?? 0, 0.01) }
    private var bySport: Bool { chart.bars.contains { !$0.label.isEmpty && $0.label != "now" } }
    private var wide: Bool { bySport || chart.bars.contains { $0.text.count > 2 } }

    var body: some View {
        HStack(alignment: .bottom, spacing: 14) {
            VStack(spacing: 3) {
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(Array(chart.bars.enumerated()), id: \.offset) { _, b in
                        VStack(spacing: 2) {
                            Text(b.text).font(.footnote.weight(.bold)).monospacedDigit().lineLimit(1).fixedSize()
                                .foregroundStyle(b.strong ? Theme.today : Theme.secondary)
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(b.strong ? Theme.mainButton : Theme.mainButton.opacity(0.3))
                                .frame(width: 26, height: max(2, full * b.height / top))
                        }
                        .frame(minWidth: wide ? 34 : 26)
                    }
                }
                .overlay(alignment: .bottom) {
                    if let line = chart.line {
                        Rectangle().fill(Theme.text).frame(height: 1.5).padding(.horizontal, -4).offset(y: -full * line / top)
                    }
                }
                if bySport {
                    HStack(spacing: 6) {
                        ForEach(Array(chart.bars.enumerated()), id: \.offset) { _, b in
                            Glyph(name: "icon-" + b.label, size: 20).foregroundStyle(Theme.sportInk(b.label)).frame(minWidth: 34)
                        }
                    }
                } else {
                    HStack { Text("3 weeks before"); Spacer(minLength: 0); Text("now").fontWeight(.bold) }
                        .font(.caption2).foregroundStyle(Theme.secondary)
                }
            }
            .fixedSize()
            VStack(alignment: .leading, spacing: 2) {
                Text(chart.title).font(.headline).foregroundStyle(Theme.text)
                Text(chart.note).font(.subheadline).foregroundStyle(Theme.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 18)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(chart.title). \(chart.note) " + chart.bars.map { ($0.label.isEmpty ? "before" : $0.label) + " " + $0.text }.joined(separator: ", "))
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
            ? [ClaudeSavedReview(week: "2026-09-14", writtenAt: Date(), letter: WeekAsk276.invented)] : saved
        if all.isEmpty {
            Text("Nothing yet. On Sunday evening Today offers to ask Claude about your week.")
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
                        if let answer = r.letter?.answer { Text("You: " + answer).font(.footnote).foregroundStyle(Theme.text) }
                        if let reply = r.letter?.reply { Text("Claude: " + reply).font(.footnote).foregroundStyle(Theme.text) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("claude-review-saved-row")
            }
        }
    }
}
