import SwiftUI
import WorkoutCore

/*
 * 2.38 Coach: a chat with Claude about his training, on its own tab.
 * 2.42: the chat is shared by all his devices (CoachDoc in iCloud, coach.json
 * beside diary.json); this device keeps its own copy in coach.json under
 * Application Support. It never changes the plan without his tap on the card.
 * A warning sign, pain or an injury in his question is answered here with the
 * doctor line, nothing sent. 2.53: a plain "I have been ill" is put to the Coach
 * (training only), and the app adds its own doctor line under the answer.
 */
@MainActor
final class CoachModel: ObservableObject {
    /* One for the whole app: leaving the tab mid-answer and coming back finds the same chat and the same busy state. */
    static let shared = CoachModel()
    /* Where 2.38–2.41 kept the chat on this device only: taken over once by 2.42, then left as a backup. */
    static let key = "coach-chat"
    static let takenOverKey = "coach-taken-over-242"
    static let triesKey = "coach-checkin-tries"

    @Published private(set) var doc: CoachDoc
    @Published var text = ""
    /* Waiting for Claude: this device only. */
    @Published private(set) var busy = false
    @Published private(set) var writingCheckin = false
    @Published var message: String?
    /* 2.42: the session he came from with "Ask the Coach"; its chips show above the field. */
    @Published var focus: CoachFocus?
    /* 2.42: counts up when something asks for the Coach to open (a session page, Today's week card). */
    @Published private(set) var openRequest = 0
    /* 2.42: why there is no Sunday check-in this week, for Today's week card. */
    @Published private(set) var checkinSkip: CoachCheckin.Skip?

    /* A change here: iCloud is met a moment later. */
    var onChange: (() -> Void)?
    /* Pictures show invented chats and never keep them. */
    private var inMemory = false
    /* 2.48: the chat's file was there at the start but could not be read (see KeptFile). */
    private static var unread = false

    var chat: [CoachMessage] { doc.visible }

    private static var fileURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(CoachDoc.fileName)
    }

    init() {
        #if DEBUG
        let env = ProcessInfo.processInfo.environment
        if env["AMSWS_RESET"] != nil {
            UserDefaults.standard.removeObject(forKey: Self.key)
            UserDefaults.standard.removeObject(forKey: Self.takenOverKey)
            UserDefaults.standard.removeObject(forKey: Self.triesKey)
            try? FileManager.default.removeItem(at: Self.fileURL)
        }
        if ClaudeKey.isFake, env["AMSWS_COACH"] == "ill" {
            // 2.53 pictures: "I've been ill" — the Coach's training answer with the app's doctor line under it. Invented.
            let start = Date().addingTimeInterval(-120)
            doc = CoachDoc(messages: [
                CoachMessage(role: .you, text: ClaudeCoach.inventedIllQuestion, at: start),
                CoachMessage(role: .coach, text: ClaudeCoach.inventedIllAnswer + "\n\n" + ClaudeAsk.doctorPointer, at: start.addingTimeInterval(60)),
            ])
            inMemory = true
            return
        }
        if ClaudeKey.isFake, env["AMSWS_COACH"] == "chat" || env["AMSWS_COACH"] == "checkin" {
            doc = CoachDoc(messages: ClaudeCoach.inventedChat)
            if env["AMSWS_COACH"] == "checkin" {
                // Unread from the start, so the dot shows on the tab; the card joins it when the Coach opens.
                let week = ClaudeReview.week(today: env["AMSWS_TODAY"] ?? PlanView.todayKey())
                doc.put(CoachCheckin.message(week: week, text: CoachCheckin.inventedText, card: nil))
            }
            inMemory = true
            return
        }
        #endif
        var loaded = CoachDoc()
        if let read = (try? Data(contentsOf: Self.fileURL)).flatMap({ try? CoachDoc.decoded($0) }) {
            loaded = read
        } else if FileManager.default.fileExists(atPath: Self.fileURL.path) {
            // 2.48: there, but not readable (cut short, or from a newer version): kept aside before any write.
            Self.unread = true
        }
        // 2.42's first start here: the chat this device kept alone joins the shared one. The old copy stays as a backup.
        if !UserDefaults.standard.bool(forKey: Self.takenOverKey) {
            if let data = UserDefaults.standard.data(forKey: Self.key),
               let old = try? JSONDecoder().decode([CoachMessage].self, from: data), !old.isEmpty {
                loaded = CoachDoc.takingOver(old, into: loaded)
            }
            doc = loaded
            if Self.write(loaded) { UserDefaults.standard.set(true, forKey: Self.takenOverKey) }
            return
        }
        doc = loaded
    }

    @discardableResult
    private static func write(_ doc: CoachDoc) -> Bool {
        // 2.48: never a fresh chat over one that could not be read — that one is kept under a dated name first.
        if unread {
            guard KeptFile.putAside(fileURL, readsNow: { (try? CoachDoc.decoded($0)) != nil }) else { return false }
            unread = false
        }
        guard let data = try? doc.encoded() else { return false }
        return (try? data.write(to: fileURL, options: .atomic)) != nil
    }

    var canSend: Bool { !busy && ClaudeCoach.cleanQuestion(text) != nil }

    private func keep() {
        if !inMemory { saveAgain() }
        onChange?()
    }

    func saveAgain() {
        // 2.64: it reads now (the device was locked at the start): what was said since joins it.
        if Self.unread, let held = (try? Data(contentsOf: Self.fileURL)).flatMap({ try? CoachDoc.decoded($0) }) {
            Self.unread = false
            doc = CoachDoc.merged(doc, held)
            DispatchQueue.main.async { self.onChange?() }   // the other devices get it too
        }
        SaveTrouble264.shared.report("your Coach chat", saved: Self.write(doc))
    }

    private func put(_ m: CoachMessage) {
        doc.put(m)
        keep()
    }

    /* The chat joined with the other devices', put in place here (iCloud is not met again for it). */
    func takeFromCloud(_ joined: CoachDoc) {
        guard !inMemory else { return }
        doc = joined
        saveAgain()
    }

    // MARK: opening

    /* 2.42: open the Coach tab (side row on iPad and Mac), with a session's chips when it comes from one. */
    func open(focus: CoachFocus? = nil) {
        self.focus = focus
        openRequest += 1
    }

    /* The Coach is on screen: the dot goes, on every device. */
    func seen() {
        guard let w = doc.unreadCheckin else { return }
        doc.markSeen(w)
        keep()
    }

    func setCheckin(on: Bool) {
        doc.setCheckin(on: on)
        keep()
    }

    // MARK: 2.39 change cards

    /* Only the newest applied card offers Undo: one Undo. */
    var undoable: UUID? { chat.last(where: { $0.card?.state == .applied })?.id }

    private func setCard(_ id: UUID, _ change: (inout CoachCard) -> Void) {
        guard var m = doc.messages.first(where: { $0.id == id }), var c = m.card else { return }
        change(&c)
        m.card = c
        // A mark that never goes backwards, so this state wins over the copy on another device.
        m.changedAt = max(Date(), m.mark.addingTimeInterval(0.001))
        put(m)
    }

    func cancel(_ id: UUID) { setCard(id) { $0.state = .cancelled } }

    func apply(_ id: UUID, store: Store) {
        guard let card = chat.first(where: { $0.id == id })?.card, card.canApply else { return }
        guard let input = CoachBreak253Now.input(.morning), CoachChange.stillFits(card, input: input) else {
            message = CoachChange.changedSince
            return
        }
        // The card first (state + ids), as a suggestion logs first: the Undo handle is never lost.
        guard let ids = store.applySuggestion(card.moves, input: input, why: CoachChange.why(card.headline), first: { ids in
            self.setCard(id) { $0.state = .applied; $0.changeIDs = ids; $0.appliedOn = Device.word }
            return true
        }),
              !ids.isEmpty else {
            setCard(id) { $0.state = .open; $0.changeIDs = []; $0.appliedOn = nil }
            message = store.lastProblem ?? CoachChange.changedSince
            return
        }
        message = nil
    }

    /* 2.42: Undo is offered only when it can work on this device. */
    func undoReadiness(_ card: CoachCard, store: Store) -> CoachCard.UndoReadiness? {
        guard card.state == .applied else { return nil }
        guard let book = store.book else { return .notArrived }
        return card.undoReadiness(in: book)
    }

    func undo(_ id: UUID, store: Store) {
        guard id == undoable, let card = chat.first(where: { $0.id == id })?.card, let book = store.book else { return }
        guard card.undoReadiness(in: book) == .ready, store.undoSuggestion(card.changeIDs) else {
            message = SuggestionKeeper.changedAgainWords
            return
        }
        message = nil
        setCard(id) { $0.state = .undone }
    }

    #if DEBUG
    private var debugFocusShown = false

    /* AMSWS_COACH=card / applied / refused / checkin: an invented card on the first open session of the next days (pictures only). */
    func debugCard(store: Store) {
        let env = ProcessInfo.processInfo.environment
        let mode = env["AMSWS_COACH"]
        if ClaudeKey.isFake, let raw = env["AMSWS_COACH_FOCUS"], !debugFocusShown {
            debugFocusShown = true
            let state = CoachFocus.State(rawValue: raw) ?? .open
            focus = CoachFocus(key: "debug", label: CoachAsk.label(sport: "Run", day: store.today), about: "", state: state)
        }
        guard ClaudeKey.isFake, mode == "card" || mode == "applied" || mode == "refused" || mode == "checkin", !doc.messages.contains(where: { $0.card != nil }),
              let input = SuggestionKeeper.shared.input(.morning) else { return }
        if mode == "checkin" {
            let week = ClaudeReview.week(today: store.today)
            let next = CoachCheckin.nextMonday(week: week)
            var card: CoachCard?
            if let s = input.sessions.first(where: { $0.day >= next && $0.counts && $0.status == .open && $0.plannedMin >= 40 }) {
                let moves: [Move] = [.shorten(session: s.id, minutes: RuleBook.percent(s.plannedMin, 75))]
                card = CoachCheckin.card(headline: "A calmer start to next week", moves: moves, input: input,
                                         why: "Body Battery under 50 on two mornings", nextMonday: next, lighter: false)
            }
            doc.put(CoachCheckin.message(week: week, text: CoachCheckin.inventedText, card: card))
            return
        }
        guard let s = input.sessions.first(where: { $0.day > input.today && $0.counts && $0.status == .open && $0.plannedMin >= 40
                  && CoachChange.problem([.shorten(session: $0.id, minutes: RuleBook.percent($0.plannedMin, 70))], input: input) == nil }) else { return }
        var card = CoachChange.card(headline: "A third off one session this week",
                                    moves: [.shorten(session: s.id, minutes: RuleBook.percent(s.plannedMin, 70))], input: input,
                                    why: "Sleep under 6 h three nights running, Body Battery 38 this morning")
        if mode == "refused" {
            // 2.53 pictures: a card the app refuses — its reason, "Nothing changes", and no Change my plan.
            card.broken = CoachChange.notAllowedPrefix + CoachChange.restingWords
            doc = CoachDoc(messages: [])
            doc.put(CoachMessage(role: .you, text: "Can you shorten tomorrow for me?"))
            doc.put(CoachMessage(role: .coach, text: "While you rest I would leave training alone. This card would shorten one session; the card shows whether the app allows it.", at: Date().addingTimeInterval(1), card: card))
            return
        }
        doc = CoachDoc(messages: ClaudeCoach.inventedChat)
        doc.put(CoachMessage(role: .you, text: "My legs are heavy. Can you make this week a bit lighter?"))
        doc.put(CoachMessage(role: .coach, text: "Yes. Your sleep has been short three nights running, so I would trim one session by about a third and keep the rest as it is. Here is the change:", at: Date().addingTimeInterval(1), card: card))
        if mode == "applied", let id = chat.last?.id { apply(id, store: store) }
    }
    #endif

    /* "New chat": hidden on every device; nothing is deleted, so it never comes back from another device. */
    func newChat() {
        doc.clear()
        message = nil
        focus = nil
        keep()
    }

    // MARK: asking

    /* What Claude is given besides the chat: plan, done sessions, mornings, the sessions it may change, his past card answers. */
    private func background(store: Store) async -> String {
        let today = store.today
        await GarminReader.shared.readHistoryIfDue(.weeks4, today: today)
        let plan = store.book.map { ClaudeAsk.plan(book: $0, today: today) }
            ?? ClaudeAskPlan(today: today, phase: "", days: [], zoneNames: [])
        let done = store.view.map { ClaudeCoach.done(DoneTable.rows($0), today: today) } ?? []
        let mornings = ClaudeCoach.mornings(today: today, feel: Diary.shared.feel, notes: Diary.shared.notes,
                                            history: GarminReader.shared.history, battery: GarminReader.shared.bodyBatteryDays)
        let input = SuggestionKeeper.shared.input(.morning)
        return ClaudeCoach.backgroundText(CoachBackground(plan: plan, done: done, mornings: mornings),
                                          changeable: input.map(CoachChange.sessionsText),
                                          choices: CoachChange.pastChoices(doc.messages),
                                          health: CoachBreak253Now.coachLines())
    }

    /* 2.42: one of a session's chips. */
    func ask(_ chip: String, store: Store) async {
        text = chip
        await send(store: store)
    }

    func send(store: Store) async {
        guard !busy, let question = ClaudeCoach.cleanQuestion(text) else { return }
        message = nil
        text = ""
        let about = focus
        focus = nil
        // A warning sign, pain or an injury never leaves the phone: the doctor line, nothing sent.
        let gate = ClaudeAsk.gate(question)
        if gate == .doctor {
            put(CoachMessage(role: .you, text: question, local: true, aboutLabel: about?.label))
            put(CoachMessage(role: .coach, text: ClaudeAsk.doctorLine, at: Date().addingTimeInterval(0.001), local: true))
            return
        }
        // 2.53: "I have been ill" is asked; Claude is told to coach about training only, and the app adds the doctor line below.
        let ill = gate == .coach
        // Also while the app knows he is ill, resting or coming back, whatever his sentence says.
        let pointer = ill || CoachBreak253Now.needsDoctorLine()
        let told = [about?.about, ill ? ClaudeAsk.coachIllNote : nil].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
        put(CoachMessage(role: .you, text: question, about: told.isEmpty ? nil : told, aboutLabel: about?.label))
        busy = true
        defer { busy = false }
        let background = await background(store: store)
        let body = ClaudeCoach.body(chat: chat, background: background)
        let result = await ClaudeClient.shared.run(kind: "coach", label: "Answered in the Coach", body: body,
                                                   fake: ill ? ClaudeCoach.inventedIllAnswer : ClaudeCoach.inventedChat[1].text,
                                                   timeout: ClaudeCoach.requestTimeout, read: ClaudeCoach.read)
        switch result {
        case .answer(let answer):
            let (words, block) = CoachChange.split(answer)
            var card: CoachCard?
            // A session in the past, done or missed: words only (the card check would refuse it anyway).
            if about.map({ $0.state == .open }) ?? true,
               let block, let parsed = CoachChange.parse(block), let now = CoachBreak253Now.input(.morning) {
                card = CoachChange.card(headline: parsed.headline, moves: parsed.moves, input: now, why: parsed.why)
            }
            var text = words.isEmpty ? (card?.headline ?? ClaudeCoach.didNotPass) : words
            if pointer, !text.contains(ClaudeAsk.doctorPointer) { text += "\n\n" + ClaudeAsk.doctorPointer }
            put(CoachMessage(role: .coach, text: text, card: card))
        case .notPassed:
            message = ClaudeCoach.didNotPass
        case .none:
            message = ClaudeClient.shared.trouble?.restLine ?? ClaudeCoach.nothingCame
        }
    }

    // MARK: 2.42 Sunday check-in

    /*
     * Called after this device has met iCloud (so it knows whether another
     * device wrote this week's check-in already), or at the front when iCloud
     * is off. Writes at most one check-in per week; a few tries when no answer came.
     */
    func checkinIfDue(store: Store, now: Date = Date()) async {
        guard !inMemory, !busy, !writingCheckin, CoachCheckin.due(now: now, isPhone: Device.isPhone) else { return }
        let week = ClaudeReview.week(today: store.today)
        guard doc.checkin(week: week) == nil else { checkinSkip = nil; return }
        let client = ClaudeClient.shared
        if let skip = CoachCheckin.skip(switchOn: !doc.checkinOff, claudeOn: client.isOn,
                                        capReached: client.trouble == .capReached, hasPlan: store.book != nil) {
            checkinSkip = skip
            return
        }
        guard let input = SuggestionKeeper.shared.input(.evening) else { checkinSkip = .noPlan; return }
        checkinSkip = nil
        var tries = UserDefaults.standard.dictionary(forKey: Self.triesKey) as? [String: Int] ?? [:]
        guard tries[week, default: 0] < CoachCheckin.triesPerWeek else { return }
        tries = tries.filter { $0.key >= PlanView.addDays(week, -21) }
        tries[week, default: 0] += 1
        UserDefaults.standard.set(tries, forKey: Self.triesKey)

        let next = CoachCheckin.nextMonday(week: week)
        let allowed = CoachCheckin.cardAllowed(input: input, nextMonday: next)
        let today = store.today
        var notes = (0..<3).compactMap { Diary.shared.notes[PlanView.addDays(today, -$0)] }
        if let v = store.view {
            notes += DoneTable.rows(v).filter { $0.dayKey > PlanView.addDays(today, -3) && $0.dayKey <= today }.map(\.notes)
        }
        let lighter = CoachCheckin.lighterOnly(unwellToday: Diary.shared.feel.answer(on: today) == .unwell, recentNotes: notes)
        let question = CoachCheckin.question(nextMonday: next, cardAllowed: allowed, lighter: lighter)

        let pointer = CoachBreak253Now.needsDoctorLine()
        writingCheckin = true
        defer { writingCheckin = false }
        let background = await background(store: store)
        let body = ClaudeCoach.body(chat: chat + [CoachMessage(role: .you, text: question)], background: background)
        let result = await client.run(kind: "checkin", label: "Wrote the Sunday check-in", body: body,
                                      fake: CoachCheckin.inventedText, timeout: ClaudeCoach.requestTimeout, read: ClaudeCoach.read)
        guard case .answer(let answer) = result else {
            if client.trouble == .capReached { checkinSkip = .capReached }
            return
        }
        let (words, block) = CoachChange.split(answer)
        var card: CoachCard?
        if allowed, let block, let parsed = CoachChange.parse(block), let fresh = CoachBreak253Now.input(.morning) {
            card = CoachCheckin.card(headline: parsed.headline, moves: parsed.moves, input: fresh, why: parsed.why,
                                     nextMonday: next, lighter: lighter)
        }
        var text = words.isEmpty ? (card?.headline ?? ClaudeCoach.didNotPass) : words
        if lighter, !text.contains(ClaudeAsk.doctorLine) { text += "\n\n" + ClaudeAsk.doctorLine }
        else if pointer, !text.contains(ClaudeAsk.doctorPointer) { text += "\n\n" + ClaudeAsk.doctorPointer }
        // Another device's may have arrived while this one was writing: the first one stays.
        guard doc.checkin(week: week) == nil else { return }
        put(CoachCheckin.message(week: week, text: text, card: card))
    }
}

struct CoachView: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var client = ClaudeClient.shared
    @ObservedObject private var model = CoachModel.shared
    @State private var showClaude = false
    @State private var showSent = false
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
                                                                  readiness: model.undoReadiness(c, store: store),
                                                                  cancel: { model.cancel(m.id) },
                                                                  apply: { model.apply(m.id, store: store) },
                                                                  undo: { model.undo(m.id, store: store) }) }
                            }
                            if model.writingCheckin {
                                HStack(spacing: 8) {
                                    SwiftUI.ProgressView().tint(Theme.coach)
                                    Text("The Coach is writing your Sunday check-in\u{2026}").font(.footnote).foregroundStyle(Theme.secondary)
                                }
                                .accessibilityIdentifier("coach-checkin-busy")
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
                    .onChange(of: model.chat) { _, _ in withAnimation { reader.scrollTo("end", anchor: .bottom) } }
                    .onChange(of: model.busy) { _, _ in withAnimation { reader.scrollTo("end", anchor: .bottom) } }
                    .onAppear {
                        #if DEBUG
                        model.debugCard(store: store)
                        #endif
                        reader.scrollTo("end", anchor: .bottom)
                        model.seen()
                        // Meet iCloud now, so a card answered on another device shows its state before he taps it here.
                        store.cloud.start()
                    }
                    #if DEBUG
                    // Pictures: the plan may not be ready at first sight; try the invented card again for a few seconds.
                    .task {
                        for _ in 0..<20 {
                            try? await Task.sleep(nanoseconds: 300_000_000)
                            model.debugCard(store: store)
                        }
                    }
                    #endif
                    .onChange(of: model.doc.unreadCheckin) { _, new in if new != nil { model.seen() } }
                    .onChange(of: model.focus) { _, new in if new != nil { withAnimation { reader.scrollTo("end", anchor: .bottom) } } }
                }
                if on {
                    if let f = model.focus { focusStrip(f) }
                    inputBar
                }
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
            .sheet(isPresented: $showSent) { sentSheet }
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

    private var sentWords: some View {
        Text(ClaudeCoach.sentWords + " " + ClaudeCoach.neverChanges)
            .font(.footnote).foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("coach-sent")
    }

    /* 2.53: the same words as on an empty chat, reachable at any time. */
    private var sentSheet: some View {
        NavigationStack {
            ScrollView {
                sentWords.frame(maxWidth: .infinity, alignment: .leading).padding(16)
            }
            .background(Theme.coachGround.ignoresSafeArea())
            .navigationTitle("What is sent")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showSent = false }.keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("coach-sent-close")
                }
            }
        }
        .tint(Theme.coach)
        .presentationDetents([.medium, .large])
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
            Button("Open Settings \u{203A} Connections \u{203A} Claude") { showClaude = true }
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
            sentWords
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
                if m.isCheckin {
                    HStack(spacing: 5) {
                        Glyph(name: "icon-walk", size: 14).foregroundStyle(Theme.coach)
                        Text(CoachCheckin.title.uppercased()).font(.caption.weight(.bold)).tracking(0.8).foregroundStyle(Theme.coach)
                    }
                    .accessibilityIdentifier("coach-checkin-head")
                }
                if mine, let label = m.aboutLabel {
                    Text("About " + label).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
                        .accessibilityIdentifier("coach-you-about")
                }
                Text(mine ? m.text : m.text.bikeWords).font(.subheadline)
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
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(mine ? "coach-you" : (m.isCheckin ? "coach-checkin" : "coach-answer"))
    }

    /* 2.42: the session he came from, with its ready questions; × puts the chat back to plain questions. */
    private func focusStrip(_ f: CoachFocus) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Glyph(name: "icon-walk", size: 14).foregroundStyle(Theme.coach)
                Text("About " + f.label).font(.footnote.weight(.semibold)).foregroundStyle(Theme.coach)
                    .accessibilityIdentifier("coach-focus-label")
                Spacer()
                Button { model.focus = nil } label: {
                    Text("Clear").font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered).tint(Theme.coach).controlSize(.small)
                .accessibilityIdentifier("coach-focus-clear")
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(f.chips.enumerated()), id: \.offset) { i, chip in
                        Button {
                            Task { await model.ask(chip, store: store) }
                        } label: {
                            Text(chip).font(.subheadline).foregroundStyle(.white)
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .background(Capsule().fill(Theme.coachFill))
                        }
                        .buttonStyle(.plain)
                        .disabled(model.busy)
                        .accessibilityIdentifier("coach-chip-\(i + 1)")
                    }
                }
            }
            if f.state != .open {
                Text("Words only: this session can no longer be changed.").font(.caption).foregroundStyle(Theme.secondary)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.coachSurface)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("coach-focus")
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
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(client.monthLine).font(.caption2).foregroundStyle(Theme.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("coach-month")
                // 2.53: on an empty chat the words stand on the page; with a chat, they are one tap away.
                if !model.chat.isEmpty {
                    Button { showSent = true } label: {
                        Text("What is sent").font(.caption.weight(.semibold)).foregroundStyle(Theme.coach)
                            .padding(.vertical, 4).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("coach-sent-open")
                }
            }
            .padding(.horizontal, 4)
        }
        .padding(.horizontal, 12).padding(.top, 6).padding(.bottom, 6)
        .background(Theme.coachGround)
    }
}

/*
 * 2.39: a change the Coach proposes — before → after per session, two buttons, then one Undo.
 * 2.53 (his "Where is the accept button?"): the two buttons look as on Today's suggestion card —
 * equally wide, the one that takes the change first and in full colour, the other outlined —
 * with the same two words (RuleBookWords). A card the app refuses says why in one line, says
 * that nothing changes, and has no button that takes it: only Close.
 */
struct CoachCardView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let card: CoachCard
    let undoable: Bool
    /* 2.42: whether Undo can work on this device (the plan with the change may not have arrived yet). */
    var readiness: CoachCard.UndoReadiness? = .ready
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
        .accessibilityElement(children: .contain)   // 2.53: so the buttons and lines inside keep their own identifiers
        .accessibilityIdentifier("coach-card")
    }

    /* "Changed your plan", or "Changed on your Mac" when another device did it. */
    private var appliedWords: String {
        guard let on = card.appliedOn, on != Device.word else { return "Changed your plan" }
        return "Changed on your " + on
    }

    /* Why there is no Undo here, in one line; nil when there is one. */
    private var waitLine: String? {
        switch readiness {
        case .notArrived?: return "Undo shows here once the changed plan has reached this \(Device.word)."
        case .undoneElsewhere?: return "Already undone under Changes to the plan."
        case .changedAgain?: return "Changed again since \u{2014} undo it under Changes to the plan."
        default: return nil
        }
    }

    @ViewBuilder private var footer: some View {
        switch card.state {
        case .open:
            if card.broken == nil {
                // Side by side and equally wide; one above the other at the largest text sizes.
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
                layout {
                    CoachEqualButton(title: RuleBookWords.takeIt, id: "coach-card-apply", filled: true, action: apply)
                    CoachEqualButton(title: RuleBookWords.keepMyPlan, id: "coach-card-cancel", action: cancel)
                }
                .padding(.top, 2)
            } else {
                // Refused: the reason stands above; here what it means, and the one way to put the card away.
                Text(CoachCardView.refusedWords).font(.footnote).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("coach-card-refused")
                CoachEqualButton(title: "Close", id: "coach-card-cancel", action: cancel)
            }
        case .applied:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Label(appliedWords, systemImage: "checkmark.circle.fill")
                        .font(.footnote.weight(.semibold)).foregroundStyle(Theme.today)
                        .accessibilityIdentifier("coach-card-applied")
                    Spacer()
                    if undoable, readiness == .ready {
                        Button("Undo", action: undo).buttonStyle(.bordered).tint(Theme.coach)
                            .accessibilityIdentifier("coach-card-undo")
                    }
                }
                if undoable, let line = waitLine {
                    Text(line).font(.caption).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("coach-card-undo-wait")
                }
            }
        case .cancelled:
            // A refused card he closed was never his to take: it does not say "You kept your plan".
            Text(card.broken == nil ? "You kept your plan." : "Closed. Nothing changed.").font(.footnote).foregroundStyle(Theme.secondary)
                .accessibilityIdentifier("coach-card-cancelled")
        case .undone:
            Text("Undone \u{2014} your plan is as it was.").font(.footnote).foregroundStyle(Theme.secondary)
                .accessibilityIdentifier("coach-card-undone")
        }
    }
}

extension CoachCardView {
    /* Under the reason of a card the app refused. */
    static let refusedWords = "Nothing changes. Your plan stays as it is."
}

/*
 * 2.53: one look for "take a change", as on Today's suggestion card (SuggestionCard's EqualButton):
 * equal width, the taking button filled, the other outlined — here in the Coach's indigo.
 */
private struct CoachEqualButton: View {
    let title: String
    let id: String
    var filled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(filled ? Color.white : Theme.coach)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(filled ? Theme.coachFill : Color.clear))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(filled ? Theme.coachFill : Theme.coach, lineWidth: 1.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}
