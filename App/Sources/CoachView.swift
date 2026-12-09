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
        let background = ClaudeCoach.backgroundText(CoachBackground(plan: plan, done: done, mornings: mornings))
        let body = ClaudeCoach.body(chat: chat, background: background)
        let result = await ClaudeClient.shared.run(kind: "coach", label: "Answered in the Coach", body: body,
                                                   fake: ClaudeCoach.inventedChat[1].text,
                                                   timeout: ClaudeCoach.requestTimeout, read: ClaudeCoach.read)
        switch result {
        case .answer(let answer):
            chat = chat.adding(CoachMessage(role: .coach, text: answer))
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
                            ForEach(model.chat) { bubble($0) }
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
                    .onAppear { reader.scrollTo("end", anchor: .bottom) }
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
