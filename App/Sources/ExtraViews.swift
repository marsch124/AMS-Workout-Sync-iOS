import SwiftUI
import WorkoutCore

/*
 * Something the plan did not ask for. It goes to the Extras sheet, never into
 * the plan, and "Counts as training" starts from the activity's kind — a walk
 * does not, a run does — but stays yours to override: a four-hour hike is
 * load whatever the list says.
 *
 * The same form corrects one already saved. It opens filled in with what the
 * sheet holds, and only the boxes that were altered are written — the row was
 * read before whatever was last done to the file in Excel, so writing all of
 * it back would put stale values over newer ones. The Save button says how
 * many changes it is about to make, as the log form's does.
 */
struct ExtraFormView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let day: String
    /* Set when this is correcting an extra already saved rather than adding one. */
    var editing: ExtraSummary?
    /* Told once the correction is queued, so the screen behind can step out of the way. */
    var onSaved: (() -> Void)?

    @State private var date: Date
    @State private var activity: String
    @State private var what: String
    @State private var duration: String
    @State private var distance: String
    @State private var avgHr: String
    @State private var effort: String
    @State private var notes: String
    @State private var isTraining: Bool?
    @State private var problem: String?
    /* A photograph was added while this was open. It is already kept — the
       workbook has nothing to write — so Save just closes (2026-09-30). */
    @State private var addedPhoto = false
    /* 2.57: a new extra takes photos too. They wait as PhotoOwner.draft until Save. */
    @ObservedObject private var photos = PhotoStore.shared
    @State private var photosLoading = false
    private var draftPhotos: Bool { editing == nil && (photosLoading || photos.count(for: .draft) > 0) }
    @State private var askingDrop = false
    private func leave() {
        photos.draftLeft()
        dismiss()
    }
    /* What the boxes held when the form opened. Only what differs from this is written. */
    @State private var openedWith: [String: String] = [:]
    /* The day's workouts from Apple Health — what Garmin sent — offered as for a session. */
    @State private var healthWorkouts: [HealthWorkout] = []
    @State private var healthChecked = false
    @State private var loaded = false
    @ObservedObject private var health = HealthImport.shared
    @Environment(\.dynamicTypeSize) private var typeSize
    /* 2.65: just wide enough for "90min"; it grows with the text size. */
    @ScaledMetric(relativeTo: .body) private var durationWidth: CGFloat = 84

    init(day: String, editing: ExtraSummary? = nil, onSaved: (() -> Void)? = nil) {
        self.day = day
        self.editing = editing
        self.onSaved = onSaved
        _date = State(initialValue: parseDayKey(editing?.dayKey ?? day) ?? Date())
        _activity = State(initialValue: editing?.activity ?? "walk")
        _what = State(initialValue: editing?.what ?? "")
        _duration = State(initialValue: editing?.minutes.map(jsNumberString) ?? "")
        _distance = State(initialValue: editing?.distance ?? "")
        _avgHr = State(initialValue: editing?.avgHr ?? "")
        _effort = State(initialValue: editing?.effort ?? "")
        _notes = State(initialValue: editing?.notes ?? "")
        _isTraining = State(initialValue: editing?.isTraining)
    }

    private var chosen: Activity { Extras.activity(activity) }
    private var training: Bool { isTraining ?? (chosen.kind == "training") }
    private var canSave: Bool {
        parseDuration(duration) != nil || !what.trimmingCharacters(in: .whitespaces).isEmpty
            || !notes.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /*
     * The boxes as the sheet would hold them, so that typing 1:15 over 75 is
     * not a change and neither is 4,2 over 4.2: what counts as changed is what
     * would reach a different cell value.
     */
    private var values: [String: String] {
        [ExtraField.date: dayKey(date) ?? "",
         ExtraField.activity: activity,
         ExtraField.what: trimmed(what),
         ExtraField.duration: parseDuration(duration).map { jsNumberString(jsRound($0 / 60)) } ?? "",
         ExtraField.distance: number(distance).map(jsNumberString) ?? "",
         ExtraField.avgHr: number(avgHr).map(jsNumberString) ?? "",
         ExtraField.effort: number(effort).map(jsNumberString) ?? "",
         ExtraField.isTraining: training ? "Yes" : "No",
         ExtraField.notes: trimmed(notes)]
    }

    private var changes: [String] {
        guard editing != nil, !openedWith.isEmpty else { return [] }
        return values.filter { openedWith[$0.key] != $0.value }.map(\.key).sorted()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    labelled("When") {
                        DatePicker("When", selection: $date, displayedComponents: .date)
                            .labelsHidden()
                            .environment(\.timeZone, TimeZone(identifier: "UTC") ?? .current)
                    }
                    // From Apple Health, as on a session's form: Use fills time, distance
                    // and heart rate — never a pace — and nothing is saved until Save.
                    if !healthWorkouts.isEmpty {
                        HealthSuggestions(workouts: healthWorkouts, disciplineId: activity) { picked in
                            useHealth(picked)
                        }
                    } else if health.inUse {
                        if healthChecked { HealthEmptyNote(what: "this day") }
                    } else {
                        HealthOffNote()
                    }
                    labelled("What kind of thing") {
                        // A field like the others, wearing the activity's own
                        // badge: bare green words beside boxed fields looked
                        // unfinished (his picture, 2026-09-30).
                        HStack(spacing: 12) {
                            ZStack {
                                Circle().fill(Theme.sport(chosen.colorId).opacity(0.22))
                                Glyph(name: chosen.icon, size: 19)
                                    .foregroundStyle(Theme.sportInk(chosen.colorId))
                            }
                            .frame(width: 36, height: 36)
                            Picker("Activity", selection: $activity) {
                                ForEach(Extras.defaultActivities) {
                                    Text($0.label).tag($0.id).accessibilityIdentifier("extra-activity-" + $0.id)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(Theme.sportInk(chosen.colorId))
                            .accessibilityIdentifier("extra-activity")
                            .onChange(of: activity) { _, _ in isTraining = nil }
                            Spacer(minLength: 0)
                        }
                        .padding(10)
                        .background(box(changed: changes.contains(ExtraField.activity)))
                    }
                    // 2.65 (his ask): one row, the duration only as wide as a duration. The largest text sizes keep two rows.
                    VStack(alignment: .leading, spacing: 6) {
                        let row = typeSize.isAccessibilitySize
                            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14)) : AnyLayout(HStackLayout(alignment: .bottom, spacing: 10))
                        row {
                            field("What it was", id: ExtraField.what, text: $what, placeholder: "e.g. Dog walk", keys: .default)
                            field("Duration", id: ExtraField.duration, text: $duration, placeholder: "e.g. 35", keys: .default)
                                .frame(width: typeSize.isAccessibilitySize ? nil : durationWidth)
                        }
                        Text("Just a number means minutes. Or 1:15, 1h20, 90min.").font(.caption).foregroundStyle(Theme.secondary)
                    }
                    if Extras.wantsMetrics(activity) {
                        field("Distance (km)", id: ExtraField.distance, text: $distance, placeholder: "e.g. 4.2", keys: .decimalPad)
                        field("Average heart rate (bpm)", id: ExtraField.avgHr, text: $avgHr, placeholder: "e.g. 135", keys: .numberPad)
                        field("Effort (1–10)", id: ExtraField.effort, text: $effort, placeholder: "1 easy — 10 all out", keys: .numberPad)
                    }
                    // 2.65 (his ask): icons, no words, yes first; beside the question, as the When icons on Today.
                    HStack(spacing: 6) {
                        Text("Counts as training?").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        countsButton(true)
                        countsButton(false)
                    }
                    // The landing spot, for a new extra as well (his ask, 25 December 2026: in the same flow as the data).
                    if let editing {
                        PhotoStrip(owner: PhotoOwner(extra: editing), canAdd: true, onAdded: { addedPhoto = true }, onLoading: { photosLoading = $0; if !$0, problem == PhotoStrip.waitLine { problem = nil } })
                    } else {
                        PhotoStrip(owner: .draft, canAdd: true, onAdded: { addedPhoto = true }, onLoading: { photosLoading = $0; if !$0, problem == PhotoStrip.waitLine { problem = nil } })
                    }
                    labelled("Notes") {
                        TextField("Anything worth remembering", text: $notes, axis: .vertical)
                            .lineLimit(3...6).padding(12).background(box(changed: changes.contains(ExtraField.notes)))
                    }
                }
                .padding(16).padding(.bottom, 90)
            }
            .background(Theme.bg.ignoresSafeArea())
            .task(id: (dayKey(date) ?? "") + (health.inUse ? " on" : " off")) { await loadHealth() }
            .navigationTitle(editing == nil ? "Extra workout" : "Adjust logged data")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if draftPhotos { askingDrop = true } else { dismiss() }
                    }
                    .keyboardShortcut(.cancelAction)
                    .confirmationDialog("Leave without saving? The photos you added here are removed from this app.",
                                        isPresented: $askingDrop, titleVisibility: .visible) {
                        Button("Leave", role: .destructive) { leave() }
                        Button("Stay", role: .cancel) {}
                    }
                }
            }
            .interactiveDismissDisabled(draftPhotos || photosLoading)
            .onAppear {
                guard !loaded else { return }
                loaded = true
                openedWith = values
            }
            .safeAreaInset(edge: .bottom) {
                // Never grey. A grey Save it is a dead end: the form looks
                // finished, the press does nothing, and the walk is simply
                // gone — which is how one of his went missing (2026-09-29).
                VStack(spacing: 8) {
                    if let problem {
                        Text(problem).font(.footnote).foregroundStyle(Theme.danger)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("extra-problem")
                    }
                    Button(action: save) {
                        Text(saveLabel).font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(.borderedProminent).tint(Theme.mainButton)
                    .accessibilityIdentifier("extra-save")
                }
                .padding(16).background(Theme.bg)
            }
        }
    }

    private var saveLabel: String {
        guard editing != nil else { return "Save" }
        let n = changes.count
        if n == 0 { return addedPhoto ? "Done" : "Save" }
        return "Save \(n) change\(n == 1 ? "" : "s")"
    }

    /* The chosen day's workouts, the ones of this activity's kind first. */
    private func loadHealth() async {
        guard health.inUse || ProcessInfo.processInfo.environment["AMSWS_FAKE_HEALTH"] != nil,
              let key = dayKey(date) else { return }
        let all = await HealthImport.shared.workouts(on: key)
        let mine = Self.healthSport(for: activity)
        healthWorkouts = all.filter { $0.sport == mine } + all.filter { $0.sport != mine }
        healthChecked = true
    }

    /* The Health sport an extra's activity would show up as. */
    static func healthSport(for activity: String) -> String {
        switch activity {
        case "swim", "bike", "run", "strength", "rowing": return activity
        case "mobility", "yoga": return "mobility"
        case "walk", "hike": return "walk"
        default: return "other"
        }
    }

    /*
     * Fill the boxes from what Garmin sent. A new extra also takes the workout's
     * kind when Health knows it; a saved one keeps the kind it has. Distance and
     * heart rate only where this kind of activity has those boxes.
     */
    private func useHealth(_ w: HealthWorkout) {
        if editing == nil {
            switch w.sport {
            case "swim", "bike", "run", "strength", "rowing", "mobility", "walk": activity = w.sport
            default: break
            }
        }
        duration = String(Int((w.seconds / 60).rounded()))
        if Extras.wantsMetrics(activity) {
            if let metres = w.metres, metres > 0 { distance = jsNumberString((metres / 1000 * 100).rounded() / 100) }
            if let hr = w.avgHr { avgHr = String(Int(hr.rounded())) }
        }
    }

    private func save() {
        guard let key = dayKey(date) else { return }
        // Else a photo still on its way would miss the workout it belongs to.
        guard !photosLoading else { problem = PhotoStrip.waitLine; return }
        // 2.64: a length the app cannot read is said, never left out without a word.
        if !trimmed(duration).isEmpty, parseDuration(duration) == nil {
            problem = "The duration cannot be read. Write it as 35 or 1:15."
            return
        }
        if let original = editing {
            let fields = changes
            guard !fields.isEmpty else {
                // The photograph is already kept; there is simply nothing for
                // the workbook to write.
                if addedPhoto { dismiss(); return }
                problem = "Nothing has changed yet — alter a box and Save writes just that."
                return
            }
            store.editExtra(original, entry(on: key, ref: original.ref), fields: fields)
            onSaved?()
            dismiss()
            return
        }
        guard canSave else { problem = "Give it at least a duration — \"35\", or 1:15 — or a word about what it was."; return }
        guard store.canLog else { problem = "The plan cannot be changed just now, so nothing was saved. Try again in a moment."; return }
        store.logExtra(entry(on: key, ref: ""), takesDraftPhotos: true)
        dismiss()
    }

    private func entry(on key: String, ref: String) -> ExtraEntry {
        var entry = ref.isEmpty ? ExtraEntry(date: key, activity: activity)
                                : ExtraEntry(date: key, activity: activity, ref: ref)
        entry.what = trimmed(what)
        entry.minutes = parseDuration(duration).map { jsRound($0 / 60) }
        entry.distance = number(distance)
        entry.avgHr = number(avgHr)
        entry.effort = number(effort)
        entry.isTraining = training
        entry.notes = trimmed(notes)
        return entry
    }

    private func trimmed(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    /* parseFloat with a decimal comma allowed, as the web app's toNumber. */
    private func number(_ text: String) -> Double? {
        let t = text.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { return nil }
        let n = Double(t.replacingOccurrences(of: ",", with: ".")) ?? jsParseFloat(t.replacingOccurrences(of: ",", with: "."))
        return SafeNumbers264.kept(n, most: 1e7)
    }

    private func labelled<Content: View>(_ label: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
            content()
        }
    }

    private func countsButton(_ yes: Bool) -> some View {
        let on = training == yes
        return Button { isTraining = yes } label: {
            Image(systemName: yes ? "checkmark" : "xmark").font(.subheadline.weight(.bold))
                .foregroundStyle(on ? Color.white : Theme.today)
                .frame(width: 44, height: 28)
                .background(Capsule().fill(on ? Theme.mainButton : Theme.today.opacity(0.14)))
                // The finger gets more room than the eye sees.
                .padding(.vertical, 8).contentShape(Rectangle()).padding(.vertical, -8)
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityLabel(yes ? "Yes, counts as training" : "No, does not count as training")
        .accessibilityIdentifier(yes ? "extra-counts-yes" : "extra-counts-no")
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityRemoveTraits(on ? [] : .isSelected)
    }

    private func field(_ label: String, id: String, text: Binding<String>, placeholder: String,
                       keys: UIKeyboardType) -> some View {
        labelled(label) {
            TextField(placeholder, text: text).keyboardType(keys).autocorrectionDisabled()
                .padding(12).background(box(changed: changes.contains(id)))
                .accessibilityIdentifier("extra-field-" + id)
        }
    }

    /* A box you have altered is edged in the app's green, as the log form's is. */
    private func box(changed: Bool) -> some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface)
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(changed ? Theme.today : Theme.border, lineWidth: changed ? 2 : 1))
    }
}

/* Everything outside the plan, newest first — an extra used to be visible only on its own day. */
struct ExtrasListView: View {
    @EnvironmentObject var store: Store
    @State private var adding = false
    @State private var open: ExtraSummary?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                let all = store.allExtras
                if all.isEmpty {
                    Text("Nothing outside the plan yet.").foregroundStyle(Theme.secondary).padding(.top, 24)
                }
                ForEach(grouped(all), id: \.0) { day, list in
                    SectionHeading(text: Dates.long(day))
                    ForEach(list) { x in
                        Button { open = x } label: { ExtraCard(extra: x) }.buttonStyle(.plain)
                    }
                }
            }
            .padding(16).padding(.bottom, 32)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("Extra workouts")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if store.canLog {
                ToolbarItem(placement: .primaryAction) { Button("Add") { adding = true } }
            }
        }
        .sheet(isPresented: $adding) { ExtraFormView(day: store.today).environmentObject(store) }
        .sheet(item: $open) { x in ExtraDetailView(extra: x).environmentObject(store) }
    }

    private func grouped(_ list: [ExtraSummary]) -> [(String, [ExtraSummary])] {
        var out: [(String, [ExtraSummary])] = []
        for x in list {
            if let last = out.last, last.0 == x.dayKey { out[out.count - 1].1.append(x) } else { out.append((x.dayKey, [x])) }
        }
        return out
    }
}
