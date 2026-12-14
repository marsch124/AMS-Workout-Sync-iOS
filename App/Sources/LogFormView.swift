import SwiftUI
import WorkoutCore

/*
 * "How did it go?" — and, on a session already recorded, "Adjust logged data".
 *
 * The form opens filled in with what the sheet holds. Saving writes only the
 * boxes that were altered (changedOnly), so correcting one number never puts
 * a value the phone read before the last Excel edit back over a newer one.
 * The Save button says how many changes it is about to write, and is disabled
 * while that number is nought.
 */
struct LogFormView: View {
    /* Set when a workout from Health filled the boxes, so the session can stop offering it. */
    @State private var usedHealth = false

    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let workout: Workout
    let mapping: Mapping

    @State private var values: [String: String] = [:]
    @State private var openedWith: [String: String] = [:]
    // Once you have asked for the full set, you probably want it every time.
    @AppStorage("log.showAllFields") private var showAll = false
    @State private var distanceUnit: String
    @State private var loaded = false
    @State private var healthWorkouts: [HealthWorkout] = []
    @State private var healthChecked = false
    @State private var problem: String?
    /* A photograph added here is already kept; Save has nothing to write. */
    @State private var addedPhoto = false
    @ObservedObject private var health = HealthImport.shared
    /* Round 28: the four extra notes (shelf), saved with the log. */
    @State private var extras = LogExtrasDraft()
    /* A second tap on Save while the page closes logs nothing again. */
    @State private var saved = false

    init(workout: Workout, mapping: Mapping) {
        self.workout = workout
        self.mapping = mapping
        _distanceUnit = State(initialValue: LogForm.distanceUnit(for: workout.discipline.id))
    }

    private var fields: (primary: [FormField], all: [FormField]) { LogForm.fields(for: workout, mapping) }
    private var shown: [FormField] { showAll ? fields.all : fields.primary }
    private var hiddenCount: Int { fields.all.count - fields.primary.count }
    private var changes: [String: String] { LogForm.changedOnly(values, openedWith: openedWith) }
    private var adjusting: Bool { workout.loggedInSheet || store.isWaiting(workout.key) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(workout.discipline.label.uppercased() + " · " + Dates.short(workout.dayKey))
                        .font(.caption.weight(.bold)).tracking(0.6)
                        .foregroundStyle(Theme.sportInk(workout.discipline.id))
                    Text(workout.title).font(.headline).foregroundStyle(Theme.secondary).lineLimit(2)

                    if !healthWorkouts.isEmpty {
                        HealthSuggestions(workouts: healthWorkouts, disciplineId: workout.discipline.id) { picked in
                            usedHealth = true
                            for (id, value) in picked.formValues(for: workout.discipline.id) { values[id] = value }
                            if workout.discipline.id == "swim" { distanceUnit = "m" }
                        }
                    } else if health.inUse {
                        if healthChecked { HealthEmptyNote(what: "this day and sport") }
                    } else {
                        HealthOffNote()
                    }

                    ForEach(shown) { field in
                        FieldBox(field: field,
                                 text: binding(field.id),
                                 changed: changes[field.id] != nil,
                                 unitPicker: field.id == "actualDistance" ? $distanceUnit : nil)
                    }

                    // The same for a session: its pictures are added here, behind
                    // the pen, rather than sitting on the session screen at rest.
                    PhotoStrip(owner: PhotoOwner(workout), canAdd: true, onAdded: { addedPhoto = true })

                    LogExtrasSection(workout: workout, draft: $extras,
                                     seconds: parseDuration(values["actualDuration"]) ?? Plan.plannedSeconds(workout, mapping),
                                     duration: fields.all.contains { $0.id == "actualDuration" } ? binding("actualDuration") : nil)

                    if !showAll && hiddenCount > 0 {
                        Button("Show \(hiddenCount) more field\(hiddenCount == 1 ? "" : "s")") { showAll = true }
                            .font(.subheadline.weight(.semibold)).tint(Theme.today)
                    }
                }
                .padding(16)
                .padding(.bottom, 90)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(adjusting ? "Adjust logged data" : "How did it go?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction) }
            }
            .safeAreaInset(edge: .bottom) {
                // Never grey: the button that does the thing is always the
                // green one, and pressing it early says what is missing
                // rather than going dead ("attempt after attempt", 2026-09-26).
                VStack(spacing: 8) {
                    if let problem {
                        Text(problem).font(.footnote).foregroundStyle(Theme.danger)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("log-problem")
                    }
                    Button(action: save) {
                        Text(saveLabel).font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(.borderedProminent).tint(Theme.mainButton)
                    .accessibilityIdentifier("log-save")
                }
                .padding(16)
                .background(Theme.bg)
                // A soft fade above Save: a box running under it reads as "more below", not as cut off.
                .background(alignment: .top) {
                    LinearGradient(colors: [Theme.bg.opacity(0), Theme.bg], startPoint: .top, endPoint: .bottom)
                        .frame(height: 28).offset(y: -28).allowsHitTesting(false)
                }
            }
            .onAppear(perform: load)
            .task(id: health.inUse) {
                guard health.inUse || ProcessInfo.processInfo.environment["AMSWS_FAKE_HEALTH"] != nil else { return }
                let all = await HealthImport.shared.workouts(on: workout.dayKey)
                // Every workout Health has for that day, the sport that matches
                // first. Dropping the rest hid a run Health had filed as
                // something else, and the form then said there was nothing —
                // "I checked in the Apple Health app, and there is run
                // information" (2026-09-29). What it is, is his to judge.
                let mine = Self.matches(workout.discipline.id)
                healthWorkouts = all.filter(mine) + all.filter { !mine($0) }
                healthChecked = true
            }
        }
    }

    private var saveLabel: String {
        let n = changes.count
        if n == 0 { return addedPhoto ? "Done" : "Save" }
        return "Save \(n) change\(n == 1 ? "" : "s")"
    }

    private func binding(_ id: String) -> Binding<String> {
        Binding(get: { values[id] ?? "" }, set: { values[id] = $0 })
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        #if DEBUG
        GearSeed.forPicture(today: store.today)
        #endif
        extras = LogExtrasDraft.load(workout.key)
        let waiting = store.queue.last { $0.workoutKey == workout.key }?.entry
        var filled: [String: String] = [:]
        for field in fields.all {
            filled[field.id] = LogForm.recordedValue(workout, field.id, mapping, waiting: waiting)
        }
        if let unit = waiting?.distanceUnit, !unit.isEmpty { distanceUnit = unit }
        values = filled
        openedWith = filled
        // A session with values in the extra fields opens showing them.
        let primaryIds = Set(fields.primary.map(\.id))
        if fields.all.contains(where: { !primaryIds.contains($0.id) && !(filled[$0.id] ?? "").isEmpty }) { showAll = true }
    }

    /* The workouts that are this session's own sport. */
    static func matches(_ sport: String) -> (HealthWorkout) -> Bool {
        { h in sport == "other" || sport == "brick" || h.sport == sport || (sport == "run" && h.sport == "walk") }
    }

    private func save() {
        guard !saved else { return }
        let extrasApply = LogExtrasDraft.applies(workout, seconds: parseDuration(values["actualDuration"]) ?? Plan.plannedSeconds(workout, mapping))
        // Round 28 safety: the notes beside the log are kept FIRST. If they cannot be kept, nothing is logged and he
        // is told, so a second Save never queues the log twice; notes alone never touch the log (LogSave.step).
        let notKept = "The notes beside the log could not be saved on this device, so nothing was saved. Try again, or clear the notes."
        switch LogSave.step(logChanges: !changes.isEmpty, notesDiffer: extras.differs(for: workout.key, extrasApply), photoAdded: addedPhoto) {
        case .nothingChanged:
            problem = "Nothing has changed yet — fill in the time you did, or a number you want to correct."
        case .closeOnly:
            dismiss()
        case .notesOnly:
            guard extras.apply(to: workout.key, extrasApply) else { problem = notKept; return }
            saved = true
            dismiss()
        case .logAndNotes:
            guard extras.apply(to: workout.key, extrasApply) else { problem = notKept; return }
            if usedHealth { HealthMark.remember(workout) }
            let entry = LogForm.entry(from: changes, distanceUnit: distanceUnit)
            // 2.49: a session logged with details for the first time is "Marked done" on Today, with Undo;
            // a correction of one already done is not a new action.
            if store.canLog, !workout.logged || workout.missed {
                TodayActionLog.shared.done(workout, seconds: parseDuration(values["actualDuration"]) ?? Plan.plannedSeconds(workout, mapping),
                                           today: store.today)
            }
            store.log(workout, entry)
            saved = true
            dismiss()
        }
    }
}

struct FieldBox: View {
    let field: FormField
    @Binding var text: String
    let changed: Bool
    var unitPicker: Binding<String>?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(field.label).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                if !field.unit.isEmpty, unitPicker == nil {
                    Text("(\(field.unit))").font(.subheadline).foregroundStyle(Theme.secondary)
                }
                Spacer()
                if let unitPicker {
                    Picker("Unit", selection: unitPicker) {
                        Text("km").tag("km")
                        Text("m").tag("m")
                    }
                    .pickerStyle(.segmented).frame(width: 110)
                }
            }
            if field.keys == .multiline {
                TextField(field.placeholder, text: $text, axis: .vertical)
                    .lineLimit(3...6)
                    .textFieldStyle(.plain)
                    .padding(12)
                    .background(box)
            } else if field.id == "rpe" {
                HStack(alignment: .center, spacing: 12) {
                    TextField("1–10", text: $text)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.center)
                        .padding(12).frame(width: 82).background(box)
                    Text(LogForm.rpeNote(text).isEmpty ? field.placeholder : LogForm.rpeNote(text))
                        .font(.footnote).foregroundStyle(Theme.secondary)
                }
            } else {
                TextField(field.placeholder, text: $text)
                    .keyboardType(field.keys == .decimal ? .decimalPad : (field.keys == .digits ? .numberPad : .default))
                    .autocorrectionDisabled()
                    .padding(12)
                    .background(box)
                    .accessibilityIdentifier("field-" + field.id)
            }
            if !field.hint.isEmpty {
                Text(field.hint).font(.caption).foregroundStyle(Theme.secondary)
            }
        }
    }

    private var box: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Theme.surface)
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(changed ? Theme.today : Theme.border, lineWidth: changed ? 2 : 1))
    }
}


/*
 * Why there is nothing from Health to offer.
 *
 * Off was invisible: the form simply showed no suggestions and the only way
 * to find out was to go looking in Settings — "I have the impression that the
 * health sync doesn't work anymore" (2026-09-29). It says which it is, and
 * mends it where it stands.
 */
struct HealthOffNote: View {
    @ObservedObject private var health = HealthImport.shared

    var body: some View {
        if health.isAvailable, health.status != .denied {
            HStack(spacing: 8) {
                Glyph(name: "icon-heart", size: 13).foregroundStyle(Theme.secondary)
                Text(health.status == .asked ? "Apple Health is switched off, so nothing is offered here."
                                             : "Apple Health is not connected, so nothing is offered here.")
                    .font(.caption).foregroundStyle(Theme.secondary)
                Spacer(minLength: 0)
                Button(health.status == .asked ? "Use it" : "Connect") {
                    if health.status == .asked {
                        health.enabled = true
                    } else {
                        Task { await health.requestAccess(); health.enabled = true }
                    }
                }
                .settingsButton(tint: Theme.today)
                .accessibilityIdentifier("health-turn-on")
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
        }
    }
}

/* Health is on and had nothing — worth saying where the watch's workouts live. */
struct HealthEmptyNote: View {
    let what: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Nothing in Apple Health for \(what).").font(.caption).foregroundStyle(Theme.secondary)
            Text("If your watch has it, look in Health → your picture → Apps → Triathlon.")
                .font(.caption2).foregroundStyle(Theme.secondary)
        }
        .accessibilityIdentifier("health-empty")
    }
}

/* The day's workouts from Apple Health, one tap each to fill the boxes. */
struct HealthSuggestions: View {
    let workouts: [HealthWorkout]
    let disciplineId: String
    var note = "Everything Health has for this day, the matching sport first. Use fills time, distance and heart rate; the pace is yours to type. Nothing is saved until you press Save."
    let use: (HealthWorkout) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("FROM APPLE HEALTH").font(.caption.weight(.bold)).tracking(0.8).foregroundStyle(Theme.secondary)
            ForEach(workouts) { w in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(w.typeName + " · " + w.start.formatted(date: .omitted, time: .shortened))
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                        Text(w.summary + " · " + w.source).font(.caption).foregroundStyle(Theme.secondary)
                    }
                    Spacer()
                    Button("Use") { use(w) }
                        .accessibilityIdentifier("health-use-" + w.sport)
                        .buttonStyle(.bordered).controlSize(.small).tint(Theme.today)   // only Save is full colour on this page
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
            }
            Text(note).font(.caption).foregroundStyle(Theme.secondary)
        }
    }
}
