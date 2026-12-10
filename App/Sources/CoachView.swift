import SwiftUI
import WorkoutCore

/*
 * 2.38 Coach: a chat with Claude about his training, on its own tab.
 * The chat stays on this device (UserDefaults, newest 60). It never changes
 * the plan; illness and pain are answered here with the doctor line, nothing sent.
 */
@MainActor
final class CoachModel: ObservableObject {
    /* One for the whole app: leaving the tab mid-answer and coming back finds the same chat and the same busy state. */
    static let shared = CoachModel()
    static let key = "coach-chat"
    @Published var chat: [CoachMessage]
    @Published var text = ""
    @Published private(set) var busy = false
    @Published var message: String?

    init() {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_RESET"] != nil { UserDefaults.standard.removeObject(forKey: Self.key) }
        if ClaudeKey.isFake, ProcessInfo.processInfo.environment["AMSWS_COACH"] == "chat" {
            chat = ClaudeCoach.inventedChat
            return
        }
        #endif
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode([CoachMessage].self, from: data) { chat = saved } else { chat = [] }
    }

    var canSend: Bool { !busy && ClaudeCoach.cleanQuestion(text) != nil }

    private func keep() {
        if let data = try? JSONEncoder().encode(chat) { UserDefaults.standard.set(data, forKey: Self.key) }
    }

    // MARK: 2.39 change cards

    /* Only the newest applied card offers Undo: one Undo. */
    var undoable: UUID? { chat.last(where: { $0.card?.state == .applied })?.id }

    private func setCard(_ id: UUID, _ change: (inout CoachCard) -> Void) {
        guard let i = chat.firstIndex(where: { $0.id == id }), var c = chat[i].card else { return }
        change(&c)
        chat[i].card = c
        keep()
    }

    func cancel(_ id: UUID) { setCard(id) { $0.state = .cancelled } }

    func apply(_ id: UUID, store: Store) {
        guard let card = chat.first(where: { $0.id == id })?.card, card.canApply else { return }
        guard let input = SuggestionKeeper.shared.input(.morning), CoachChange.stillFits(card, input: input) else {
            message = CoachChange.changedSince
            return
        }
        // The card first (state + ids), as a suggestion logs first: the Undo handle is never lost.
        guard let ids = store.applySuggestion(card.moves, input: input, why: CoachChange.why(card.headline), first: { ids in
            self.setCard(id) { $0.state = .applied; $0.changeIDs = ids }
            return true
        }),
              !ids.isEmpty else {
            setCard(id) { $0.state = .open; $0.changeIDs = [] }
            message = store.lastProblem ?? CoachChange.changedSince
            return
        }
        message = nil
    }

    func undo(_ id: UUID, store: Store) {
        guard id == undoable, let card = chat.first(where: { $0.id == id })?.card, let book = store.book else { return }
        let live = SuggestionApply.liveIDs(card.changeIDs, in: book)
        if live.isEmpty {
            message = SuggestionKeeper.goneWords
        } else {
            guard live.count == card.changeIDs.count, live.allSatisfy({ book.canUndo($0) }), store.undoSuggestion(live) else {
                message = SuggestionKeeper.changedAgainWords
                return
            }
        }
        if !live.isEmpty { message = nil }
        setCard(id) { $0.state = .undone }
    }

    #if DEBUG
    /* AMSWS_COACH=card / applied: an invented card on the first open session of the next days (pictures only). */
    func debugCard(store: Store) {
        let mode = ProcessInfo.processInfo.environment["AMSWS_COACH"]
        guard ClaudeKey.isFake, mode == "card" || mode == "applied", !chat.contains(where: { $0.card != nil }),
              let input = SuggestionKeeper.shared.input(.morning),
              let s = input.sessions.first(where: { $0.day > input.today && $0.counts && $0.status == .open && $0.plannedMin >= 40
                  && CoachChange.problem([.shorten(session: $0.id, minutes: RuleBook.percent($0.plannedMin, 70))], input: input) == nil }) else { return }
        let card = CoachChange.card(headline: "A third off one session this week",
                                    moves: [.shorten(session: s.id, minutes: RuleBook.percent(s.plannedMin, 70))], input: input,
                                    why: "Sleep under 6 h three nights running, Body Battery 38 this morning")
        chat = ClaudeCoach.inventedChat + [
            CoachMessage(role: .you, text: "My legs are heavy. Can you make this week a bit lighter?"),
            CoachMessage(role: .coach, text: "Yes. Your sleep has been short three nights running, so I would trim one session by about a third and keep the rest as it is. Here is the change:", card: card)]
        if mode == "applied", let id = chat.last?.id { apply(id, store: store) }
    }
    #endif

    func newChat() {
        chat = []; message = nil
        UserDefaults.standard.removeObject(forKey: Self.key)
    }

    func send(store: Store) async {
        guard !busy, let question = ClaudeCoach.cleanQuestion(text) else { return }
        message = nil
        text = ""
        // Illness and pain never leave the phone.
        if ClaudeAsk.isAboutIllness(question) {
            chat = chat.adding(CoachMessage(role: .you, text: question, local: true))
            chat = chat.adding(CoachMessage(role: .coach, text: ClaudeAsk.doctorLine, local: true))
            keep()
            return
        }
        chat = chat.adding(CoachMessage(role: .you, text: question))
        keep()
        busy = true
        defer { busy = false }
        let today = store.today
        await GarminReader.shared.readHistoryIfDue(.weeks4, today: today)
        let plan = store.book.map { ClaudeAsk.plan(book: $0, today: today) }
            ?? ClaudeAskPlan(today: today, phase: "", days: [], zoneNames: [])
        let done = store.view.map { ClaudeCoach.done(DoneTable.rows($0), today: today) } ?? []
        let mornings = ClaudeCoach.mornings(today: today, feel: Diary.shared.feel, notes: Diary.shared.notes,
                                            history: GarminReader.shared.history, battery: GarminReader.shared.bodyBatteryDays)
        let input = SuggestionKeeper.shared.input(.morning)
        let background = ClaudeCoach.backgroundText(CoachBackground(plan: plan, done: done, mornings: mornings),
                                                    changeable: input.map(CoachChange.sessionsText),
                                                    choices: CoachChange.pastChoices(chat))
        let body = ClaudeCoach.body(chat: chat, background: background)
        let result = await ClaudeClient.shared.run(kind: "coach", label: "Answered in the Coach", body: body,
                                                   fake: ClaudeCoach.inventedChat[1].text,
                                                   timeout: ClaudeCoach.requestTimeout, read: ClaudeCoach.read)
        switch result {
        case .answer(let answer):
            let (words, block) = CoachChange.split(answer)
            var card: CoachCard?
            if let block, let parsed = CoachChange.parse(block), let now = SuggestionKeeper.shared.input(.morning) {
                card = CoachChange.card(headline: parsed.headline, moves: parsed.moves, input: now, why: parsed.why)
            }
            chat = chat.adding(CoachMessage(role: .coach, text: words.isEmpty ? (card?.headline ?? ClaudeCoach.didNotPass) : words, card: card))
            keep()
        case .notPassed:
            message = ClaudeCoach.didNotPass
        case .none:
            message = ClaudeClient.shared.trouble?.restLine ?? ClaudeCoach.nothingCame
        }
    }
}

struct CoachView: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var client = ClaudeClient.shared
    @ObservedObject private var model = CoachModel.shared
    @State private var showClaude = false
    @FocusState private var typing: Bool
    /* On with a key and the switch; DEBUG pictures with the fake key count as on. */
    private var on: Bool { client.isOn || ClaudeKey.isFake }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollViewReader { reader in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 10) {
                            head
                            if !on {
                                offLine
                            } else if model.chat.isEmpty {
                                starters
                            }
                            ForEach(model.chat) { m in
                                bubble(m)
                                if let c = m.card { CoachCardView(card: c, undoable: model.undoable == m.id,
                                                                  cancel: { model.cancel(m.id) },
                                                                  apply: { model.apply(m.id, store: store) },
                                                                  undo: { model.undo(m.id, store: store) }) }
                            }
                            if model.busy {
                                HStack(spacing: 8) {
                                    SwiftUI.ProgressView().tint(Theme.coach)
                                    Text("The Coach is thinking\u{2026}").font(.footnote).foregroundStyle(Theme.secondary)
                                }
                                .accessibilityIdentifier("coach-busy")
                            }
                            if let m = model.message {
                                Text(m).font(.footnote).foregroundStyle(Theme.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityIdentifier("coach-message")
                            }
                            Color.clear.frame(height: 1).id("end")
                        }
                        .padding(.horizontal, 16).padding(.bottom, 12)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: model.chat.count) { _, _ in withAnimation { reader.scrollTo("end", anchor: .bottom) } }
                    .onChange(of: model.busy) { _, _ in withAnimation { reader.scrollTo("end", anchor: .bottom) } }
                    .onAppear {
                        #if DEBUG
                        model.debugCard(store: store)
                        #endif
                        reader.scrollTo("end", anchor: .bottom)
                    }
                }
                if on { inputBar }
            }
            .background(Theme.coachGround.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Coach").font(.headline).foregroundStyle(Theme.coach)
                }
                if !model.chat.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("New chat") { model.newChat() }
                            .disabled(model.busy)
                            .accessibilityIdentifier("coach-new")
                    }
                }
            }
            .sheet(isPresented: $showClaude) {
                NavigationStack {
                    ClaudeSettingsView()
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { showClaude = false }.keyboardShortcut(.cancelAction)
                            }
                        }
                }
                .environmentObject(store)
            }
        }
        .tint(Theme.coach)
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("YOUR COACH").font(.caption.weight(.bold)).tracking(1).opacity(0.85)
            Text("Ask about your training: how it went, how you recover, what to focus on. Claude answers from your plan, your sessions and notes, and Garmin\u{2019}s morning numbers.")
                .font(.subheadline).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.coachFill))
        .padding(.top, 6)
    }

    private var offLine: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("The Coach needs your Claude key and the Claude switch on.")
                .font(.subheadline).foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            Button("Open Settings \u{203A} Claude") { showClaude = true }
                .buttonStyle(.borderedProminent).tint(Theme.coachFill)
                .accessibilityIdentifier("coach-open-claude")
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.coachSurface))
        .accessibilityIdentifier("coach-off")
    }

    private var starters: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(ClaudeCoach.sentWords + " " + ClaudeCoach.neverChanges)
                .font(.footnote).foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("coach-sent")
            Text("Tap a question to start, or type your own below.")
                .font(.footnote.weight(.semibold)).foregroundStyle(Theme.coach)
                .padding(.top, 4)
            ForEach(Array(ClaudeCoach.starters.enumerated()), id: \.offset) { i, s in
                Button {
                    model.text = s
                    Task { await model.send(store: store) }
                } label: {
                    Text(s).font(.subheadline).foregroundStyle(Theme.coach)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(Capsule().fill(Theme.coachSurface))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("coach-starter-\(i + 1)")
            }
        }
    }

    private func bubble(_ m: CoachMessage) -> some View {
        let mine = m.role == .you
        return HStack {
            if mine { Spacer(minLength: 40) }
            VStack(alignment: .leading, spacing: 4) {
                Text(m.text).font(.subheadline)
                    .foregroundStyle(mine ? .white : Theme.text)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                if m.local, !mine {
                    Text("Answered by the app. Nothing was sent.").font(.caption).foregroundStyle(Theme.secondary)
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(mine ? Theme.coachFill : Theme.coachSurface))
            if !mine { Spacer(minLength: 24) }
        }
        .accessibilityIdentifier(mine ? "coach-you" : "coach-answer")
    }

    private var inputBar: some View {
        VStack(spacing: 4) {
            HStack(alignment: .bottom, spacing: 8) {
                TextField("Ask your coach\u{2026}", text: $model.text, axis: .vertical)
                    .lineLimit(1...5)
                    .focused($typing)
                    .padding(.horizontal, 12).padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.coachSurface))
                    .accessibilityIdentifier("coach-field")
                Button {
                    Task { await model.send(store: store) }
                } label: {
                    Text("Send").font(.body.weight(.semibold))
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .foregroundStyle(.white)
                        .background(Capsule().fill(model.canSend ? Theme.coachFill : Theme.coachFill.opacity(0.4)))
                }
                .buttonStyle(.plain)
                .disabled(!model.canSend)
                .keyboardShortcut(.return, modifiers: .command)
                .accessibilityIdentifier("coach-send")
            }
            Text(client.monthLine).font(.caption2).foregroundStyle(Theme.secondary)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                .accessibilityIdentifier("coach-month")
        }
        .padding(.horizontal, 12).padding(.top, 6).padding(.bottom, 6)
        .background(Theme.coachGround)
    }
}

/* 2.39: a change the Coach proposes — before → after per session, Cancel and Apply, then one Undo. */
struct CoachCardView: View {
    let card: CoachCard
    let undoable: Bool
    let cancel: () -> Void
    let apply: () -> Void
    let undo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "calendar.badge.clock").foregroundStyle(Theme.coach)
                Text("Change to your plan").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.coach)
            }
            Text(card.headline).font(.footnote.weight(.medium)).foregroundStyle(Theme.text)
            if let why = card.why {
                (Text("Why: ").fontWeight(.semibold) + Text(why))
                    .font(.caption).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("coach-card-why")
            }
            ForEach(Array(card.rows.enumerated()), id: \.offset) { _, r in
                VStack(alignment: .leading, spacing: 1) {
                    Text(r.before).font(.footnote).foregroundStyle(Theme.secondary)
                        .strikethrough(card.state == .applied, color: Theme.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\u{2192}").font(.footnote.weight(.bold)).foregroundStyle(Theme.coach)
                        Text(r.after).font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("coach-card-row")
            }
            if let w = card.weekLine {
                Text(w).font(.caption.weight(.medium)).foregroundStyle(Theme.coach)
                    .accessibilityIdentifier("coach-card-week")
            }
            if let b = card.broken {
                Text(b).font(.footnote.weight(.medium)).foregroundStyle(Theme.coachWarning)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("coach-card-broken")
            }
            footer
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.coachSurface))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.coach.opacity(0.35), lineWidth: 1))
        .padding(.trailing, 24)
        .accessibilityIdentifier("coach-card")
    }

    @ViewBuilder private var footer: some View {
        switch card.state {
        case .open:
            HStack(spacing: 10) {
                Button(action: cancel) { Text(card.broken == nil ? "Cancel" : "Close").frame(maxWidth: .infinity) }
                    .buttonStyle(.bordered).tint(Theme.coach)
                    .accessibilityIdentifier("coach-card-cancel")
                if card.broken == nil {
                    Button(action: apply) { Text("Apply").fontWeight(.semibold).frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent).tint(Theme.coachFill)
                        .accessibilityIdentifier("coach-card-apply")
                }
            }
        case .applied:
            HStack {
                Label("Applied to your plan", systemImage: "checkmark.circle.fill")
                    .font(.footnote.weight(.semibold)).foregroundStyle(Theme.today)
                    .accessibilityIdentifier("coach-card-applied")
                Spacer()
                if undoable {
                    Button("Undo", action: undo).buttonStyle(.bordered).tint(Theme.coach)
                        .accessibilityIdentifier("coach-card-undo")
                }
            }
        case .cancelled:
            Text("Cancelled \u{2014} your plan is untouched.").font(.footnote).foregroundStyle(Theme.secondary)
                .accessibilityIdentifier("coach-card-cancelled")
        case .undone:
            Text("Undone \u{2014} your plan is as it was.").font(.footnote).foregroundStyle(Theme.secondary)
                .accessibilityIdentifier("coach-card-undone")
        }
    }
}
