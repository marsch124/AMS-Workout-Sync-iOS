import SwiftUI
import WorkoutCore

/*
 * One page for changing a planned session and for adding a new one. Laid out
 * like the log form: small labelled boxes, Cancel at the top, the full-colour
 * Save at the bottom — never grey; when something is missing it says so in red.
 */
struct SessionEditView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    /* The session being changed; nil when adding. */
    let key: String?
    /* Told after the session was taken out, so its own page can close. */
    var onRemoved: () -> Void = {}

    @State private var day: Date
    @State private var sport: String
    @State private var title: String
    @State private var minutes: String
    @State private var zone: String
    @State private var purpose: String
    @State private var isKey: Bool
    @State private var problem: String?
    @State private var asking = false
    @State private var repeatUntil: String?   // nil = does not repeat (the Repeat row)
    @State private var saved = false          // a second tap on Save while the page closes adds nothing again
    @FocusState private var focused: Bool
    private let initial: SessionDraft

    static let sports: [Discipline] = Disciplines.five + Disciplines.compound + [Disciplines.rest, Disciplines.other]

    init(key: String?, draft: SessionDraft, onRemoved: @escaping () -> Void = {}) {
        self.key = key
        self.onRemoved = onRemoved
        self.initial = draft
        _day = State(initialValue: parseDayKey(draft.dayKey) ?? Date())
        _sport = State(initialValue: draft.sport)
        _title = State(initialValue: draft.title.bikeWords)
        _minutes = State(initialValue: draft.minutes.map { jsNumberString($0) } ?? "")
        _zone = State(initialValue: draft.intensity)
        _purpose = State(initialValue: draft.purpose.bikeWords)
        _isKey = State(initialValue: draft.isKey)
    }

    private var adding: Bool { key == nil }
    @ObservedObject private var keeper = SuggestionKeeper.shared
    /* The grey line, worked out a moment after he stops typing, never on every keystroke. */
    @State private var ownNote: String?

    /* The page as it stands, for the grey line; the same draft Save would make. */
    private var liveDraft: SessionDraft {
        let length: Double?
        switch SafeNumbers264.sessionLength(minutes) {
        case .none: length = nil
        case .minutes(let m): length = m
        case .refused: length = initial.minutes
        }
        return SessionDraft(dayKey: dayKey(day) ?? initial.dayKey, sport: sport,
                            title: Self.kept(title.trimmingCharacters(in: .whitespacesAndNewlines), as: initial.title),
                            minutes: length,
                            intensity: zone.trimmingCharacters(in: .whitespacesAndNewlines),
                            purpose: Self.kept(purpose, as: initial.purpose), isKey: isKey)
    }

    /* 2.57: the fields show bike where the plan says ride; words he did not change are saved as they were. */
    private static func kept(_ shown: String, as stored: String) -> String {
        shown == stored.bikeWords.trimmingCharacters(in: .whitespacesAndNewlines) || shown == stored.bikeWords ? stored : shown
    }

    /* 2.53: a session whose day has passed keeps its day, done or not (Core SessionRules253.dayStays); the reason, or nil. */
    private var dayStays: String? {
        guard let key, let w = store.workout(key) else { return nil }
        return SessionRules253.dayStays(day: w.dayKey, today: store.today, logged: w.logged, missed: w.missed)
    }
    private var current: Discipline { Self.sports.first { $0.id == sport } ?? Disciplines.other }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if adding {
                        FavouritesBlock { f in
                            sport = f.sport; title = f.title; zone = f.zone; purpose = f.purpose
                            minutes = f.minutes.map { jsNumberString($0) } ?? ""
                        }
                    }
                    labelled("Day") {
                        if let why = dayStays {
                            Text(Dates.long(initial.dayKey)).font(.body).foregroundStyle(Theme.text)
                                .accessibilityIdentifier("edit-day-fixed")
                            Text(why).font(.footnote).foregroundStyle(Theme.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("edit-day-why")
                        } else {
                            DatePicker("Day", selection: $day, displayedComponents: .date)
                                .labelsHidden()
                                .environment(\.timeZone, TimeZone(identifier: "UTC") ?? .current)
                                .accessibilityIdentifier("edit-day")
                        }
                    }
                    labelled("Sport") {
                        Menu {
                            ForEach(Self.sports, id: \.id) { d in
                                Button(d.label) { sport = d.id }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Glyph(name: Theme.icon(current), size: 16)
                                    .foregroundStyle(Theme.sportInk(current.id))
                                Text(current.label).font(.body).foregroundStyle(Theme.text)
                                Spacer(minLength: 0)
                            }
                            .padding(10)
                            .background(box)
                        }
                        .accessibilityIdentifier("edit-sport")
                    }
                    labelled("What you do") {
                        TextField("What the session is", text: $title, axis: .vertical)
                            .lineLimit(1...2)
                            .focused($focused)
                            .padding(10).background(box(title != initial.title.bikeWords))
                            .accessibilityIdentifier("edit-title")
                    }
                    HStack(alignment: .top, spacing: 12) {
                        labelled("Length (minutes)") {
                            TextField("40", text: $minutes)
                                .keyboardType(.decimalPad)
                                .focused($focused)
                                .padding(10).background(box(minutes != (initial.minutes.map { jsNumberString($0) } ?? "")))
                                .accessibilityIdentifier("edit-minutes")
                        }
                        labelled("Zone or effort") {
                            TextField("Like Z2 or Z4–Z5", text: $zone)
                                .autocorrectionDisabled()
                                .focused($focused)
                                .padding(10).background(box(zone != initial.intensity))
                                .accessibilityIdentifier("edit-zone")
                        }
                    }
                    labelled("Purpose") {
                        TextField("What it is for", text: $purpose, axis: .vertical)
                            .lineLimit(2...6)
                            .focused($focused)
                            .padding(10).background(box(purpose != initial.purpose.bikeWords))
                            .accessibilityIdentifier("edit-purpose")
                    }
                    Toggle("Main session \u{2605}", isOn: $isKey)
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                        .tint(Theme.plan)
                        .accessibilityIdentifier("edit-key")

                    if adding { RepeatSection(base: liveDraft, until: $repeatUntil).id("repeat-section") }

                    if !adding {
                        Button("Take out of the plan") { asking = true }
                            .settingsButton(tint: Theme.danger)
                            .padding(.top, 10)
                            .accessibilityIdentifier("edit-remove")
                    }
                }
                .padding(16)
                .padding(.bottom, 90)
            }
            .background(Theme.bg.ignoresSafeArea())
            #if DEBUG
            .onAppear {
                if adding, ProcessInfo.processInfo.environment["AMSWS_REPEAT"] != nil {
                    repeatUntil = RepeatSession.defaultUntil(liveDraft.dayKey, store: store)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { proxy.scrollTo("repeat-section", anchor: .top) }
                }
            }
            #endif
            }
            .navigationTitle(adding ? "New session" : "Change session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("edit-cancel")
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focused = false }.accessibilityIdentifier("edit-keyboard-done")
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    // His own change against the rule book: one grey line, never a block.
                    OwnEditNote(text: ownNote)
                    if let problem {
                        Text(problem).font(.footnote).foregroundStyle(Theme.danger)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("edit-problem")
                    }
                    Button(action: save) {
                        Text("Save").font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(.borderedProminent).tint(Theme.mainButton)
                    .accessibilityIdentifier("edit-save")
                    // On the button that is always there: the note itself may be empty.
                    .task(id: liveDraft) {
                        try? await Task.sleep(nanoseconds: 350_000_000)
                        guard !Task.isCancelled else { return }
                        ownNote = keeper.note(forChanging: key, to: liveDraft)
                    }
                }
                .padding(16)
                .background(Theme.bg)
            }
            .confirmationDialog("Take this session out of the plan?", isPresented: $asking, titleVisibility: .visible) {
                Button("Take out", role: .destructive) { remove() }
                Button("Keep it", role: .cancel) {}
            } message: {
                Text("It stays in Settings › Changes to the plan, where Undo brings it back.")
            }
        }
    }

    private func box(_ changed: Bool) -> some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface)
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(changed && !adding ? Theme.today : Theme.fieldEdge, lineWidth: changed && !adding ? 2 : 1))
    }

    private var box: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface)
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.fieldEdge, lineWidth: 1))
    }

    private func labelled<C: View>(_ label: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func save() {
        let words = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if words.isEmpty {
            problem = "Write a few words for the session first."
            return
        }
        var length: Double?
        switch SafeNumbers264.sessionLength(minutes) {
        case .none: break
        case .minutes(let m): length = m
        case .refused(let why): problem = why; return
        }
        let draft = SessionDraft(dayKey: dayKey(day) ?? "", sport: sport, title: Self.kept(words, as: initial.title),
                                 minutes: length,
                                 intensity: zone, purpose: Self.kept(purpose, as: initial.purpose), isKey: isKey)
        // The keyboard goes first: a page closed with it still up left the
        // swipe pages underneath stuck half-way between two tabs.
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        if let key {
            guard let w = store.workout(key), let was = store.draft(of: key) else {
                problem = "This session is no longer in the plan. Nothing was saved."
                return
            }
            if let why = SessionRules253.refuseDay(from: was.dayKey, to: draft.dayKey, today: store.today, logged: w.logged, missed: w.missed) {
                problem = why
                return
            }
            // Nil is either "nothing was different" (close) or "it could not be saved" (stay, and say why).
            if store.changeSession(key, to: draft) != nil || Self.same(draft, was) { dismiss() }
            else { problem = store.lastProblem ?? "The change could not be saved. Nothing was changed." }
        } else if let until = repeatUntil {
            guard !saved else { return }
            if RepeatSession.save(draft, until: until, store: store, includingBase: true) { saved = true; dismiss() }
            else { problem = store.lastProblem ?? "The sessions could not be added." }
        } else if store.addSession(draft) != nil {
            dismiss()
        } else {
            problem = store.lastProblem ?? "The session could not be added."
        }
    }

    /* As the plan compares them (PlanBook.change): spaces round the words are no change. */
    private static func same(_ a: SessionDraft, _ b: SessionDraft) -> Bool {
        var a = a
        a.title = a.title.trimmingCharacters(in: .whitespacesAndNewlines)
        a.intensity = a.intensity.trimmingCharacters(in: .whitespacesAndNewlines)
        a.purpose = a.purpose.trimmingCharacters(in: .whitespacesAndNewlines)
        return a == b
    }

    private func remove() {
        guard let key else { return }
        guard store.removeSession(key) != nil else {
            problem = store.lastProblem ?? "The session could not be taken out. Nothing was changed."
            return
        }
        dismiss()
        onRemoved()
    }
}
