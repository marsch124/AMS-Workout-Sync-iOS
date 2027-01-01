import SwiftUI
import WorkoutCore

/*
 * "Log this session" — and, on a session already done, "Edit this session".
 *
 * 2.53: one page, and he picks instead of types. Time (hours and minutes),
 * distance, average pulse and effort are rows with wheels or steps; nothing
 * there can be "not a number". A session not yet done opens with the plan's
 * time already in, and with the watch's time, distance and pulse when Garmin
 * has the activity. The boxes that are still typed (pace, power …) are checked
 * before anything is saved.
 *
 * Saving writes only the boxes that were altered (changedOnly), so correcting
 * one number never puts an older value back over a newer one. A box he emptied
 * is really emptied (LogEntry.cleared). The button always says "Save"; the line
 * above it says what Save will change. The page closes only when it was saved.
 *
 * Fix round: an empty pick row that is opened is NOT filled in. Its wheels only
 * stand at a sensible figure (pulse 130, 5 km); the box is written when he turns
 * a wheel or taps "Use 130". Closed any other way it stays empty, and the line
 * above Save says so while the row is open. A stored effort that is not 1 to 10
 * is shown as it stands, with Clear.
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
    /* Why Save did not save (red), and a calm word when there was nothing to save (grey). */
    @State private var problem: String?
    @State private var nothing: String?
    /* A photograph added here is already kept; Save has nothing to write. */
    @State private var addedPhoto = false
    @State private var photosLoading = false
    @ObservedObject private var health = HealthImport.shared
    /* Round 28: the four extra notes (shelf), saved with the log. */
    @State private var extras = LogExtrasDraft()
    /* A second tap on Save while the page closes logs nothing again. */
    @State private var saved = false
    /* 2.53: the row whose wheels are open (one at a time). */
    @State private var open: String?
    /* 2.53: the boxes as the app filled them for a session not yet done (the plan's time, the watch's numbers) — to know he has not changed them. */
    @State private var prefilled: [String: String] = [:]
    /* 2.53: the watch's activity that filled the boxes, and what it filled in. */
    @State private var fromGarmin: GarminActivitySummary?
    @State private var watchFilled: [String: String] = [:]
    /* The unit the watch's distance came in (km, or m for a swim); nil when it filled no distance. */
    @State private var watchUnit: String?
    /* 2.53: "Apple Health is not connected" is said once; after that it lives in Settings › Connections. */
    @AppStorage("log.healthOffSaid") private var healthOffSaid = false
    @State private var showHealthOff = false
    /* After a Save that found a wrong box: each wrong box says so. */
    @State private var checked = false

    init(workout: Workout, mapping: Mapping) {
        self.workout = workout
        self.mapping = mapping
        _distanceUnit = State(initialValue: LogForm.distanceUnit(for: workout.discipline.id))
    }

    private static let picked = ["actualDuration", "actualDistance", "avgHr", "rpe"]

    private var fields: (primary: [FormField], all: [FormField]) { LogForm.fields(for: workout, mapping) }
    private var shown: [FormField] { showAll ? fields.all : fields.primary }
    private var hiddenCount: Int { fields.all.count - fields.primary.count }
    private var changes: [String: String] { LogForm.changedOnly(values, openedWith: openedWith) }
    private var adjusting: Bool { workout.loggedInSheet || store.isWaiting(workout.key) }
    private func field(_ id: String) -> FormField? { shown.first { $0.id == id } }
    private var plannedMinutes: Int? {
        Plan.plannedSeconds(workout, mapping).flatMap { $0 > 0 ? Int(($0 / 60 + 0.5).rounded(.down)) : nil }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(workout.discipline.label.uppercased() + " · " + Dates.short(workout.dayKey))
                        .font(.caption.weight(.bold)).tracking(0.6)
                        .foregroundStyle(Theme.sportInk(workout.discipline.id))
                    Text(ShortName273.short(workout.title.bikeWords, sport: workout.discipline.label)).font(.headline).foregroundStyle(Theme.secondary).lineLimit(2)

                    if let fromGarmin {
                        Text(Self.garminLine(fromGarmin, sport: workout.discipline.id))
                            .font(.footnote).foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("log-from-garmin")
                    }

                    if !healthWorkouts.isEmpty {
                        HealthSuggestions(workouts: healthWorkouts, disciplineId: workout.discipline.id) { picked in
                            usedHealth = true
                            for (id, value) in picked.formValues(for: workout.discipline.id) { values[id] = value }
                            if workout.discipline.id == "swim" { distanceUnit = "m" }
                        }
                    } else if health.inUse {
                        if healthChecked { HealthEmptyNote(what: "this day and sport") }
                    } else if showHealthOff {
                        HealthOffNote()
                    }

                    picks

                    // 2.57: the landing spot, right after the figures (his ask: in the same flow as the data).
                    PhotoStrip(owner: PhotoOwner(workout), canAdd: true, onAdded: { addedPhoto = true }, onLoading: { photosLoading = $0; if !$0, problem == PhotoStrip.waitLine { problem = nil } },
                               moment: workout.dayKey <= store.today ? WorkoutMoment258(day: workout.dayKey, window: { await photoWindow() }, known: healthWorkouts.count + (fromGarmin == nil ? 0 : 1000)) : nil)

                    ForEach(shown.filter { !Self.picked.contains($0.id) }) { field in
                        FieldBox(field: field,
                                 text: binding(field.id),
                                 changed: changes[field.id] != nil,
                                 unitPicker: nil,
                                 problem: checked && changes[field.id] != nil ? LogPick.problem(field, values[field.id] ?? "") : nil)
                    }

                    LogExtrasSection(workout: workout, draft: $extras,
                                     seconds: parseDuration(values["actualDuration"]) ?? Plan.plannedSeconds(workout, mapping),
                                     duration: fields.all.contains { $0.id == "actualDuration" } ? binding("actualDuration") : nil)

                    if !showAll && hiddenCount > 0 {
                        Button("Show \(hiddenCount) more box\(hiddenCount == 1 ? "" : "es")") { showAll = true }
                            .font(.subheadline.weight(.semibold)).tint(Theme.today)
                            .accessibilityIdentifier("log-show-more")
                    }
                }
                .padding(16)
                .padding(.bottom, 90)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(adjusting ? "Edit this session" : "Log this session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("log-cancel")
                }
            }
            // The bar with Save sits on the keyboard's top edge when the keyboard is up: Save is never covered.
            .safeAreaInset(edge: .bottom) {
                // Never grey: the button that does the thing is always the
                // green one, and pressing it early says what is missing
                // rather than going dead ("attempt after attempt", 2026-09-26).
                VStack(spacing: 6) {
                    if let problem {
                        Text(problem).font(.footnote).foregroundStyle(Theme.danger)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("log-problem")
                    } else if let line = LogPick.savesLine(changes: changes, fields: fields.all, distanceUnit: distanceUnit, unsetOpen: unsetOpen) {
                        Text(line).font(.footnote).foregroundStyle(Theme.secondary)
                            .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("log-saves")
                    } else if let nothing {
                        Text(nothing).font(.footnote).foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("log-nothing")
                    }
                    Button(action: save) {
                        Text("Save").font(.headline).frame(maxWidth: .infinity, minHeight: 48)
                    }
                    .buttonStyle(.borderedProminent).tint(Theme.mainButton)
                    .accessibilityIdentifier("log-save")
                }
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(Theme.bg)
                // A soft fade above Save: a box running under it reads as "more below", not as cut off.
                .background(alignment: .top) {
                    LinearGradient(colors: [Theme.bg.opacity(0), Theme.bg], startPoint: .top, endPoint: .bottom)
                        .frame(height: 28).offset(y: -28).allowsHitTesting(false)
                }
            }
            .onAppear(perform: load)
            .onDisappear { if showHealthOff { healthOffSaid = true } }
            .onChange(of: values) { _, _ in problem = nil; nothing = nil }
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
            .task { await fillFromGarmin() }
        }
    }

    // MARK: the four picks

    @ViewBuilder private var picks: some View {
        let rows = Self.picked.filter { field($0) != nil }
        if !rows.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element) { i, id in
                    if i > 0 { Rectangle().fill(Theme.border).frame(height: 1).padding(.leading, 12) }
                    switch id {
                    case "actualDuration": timeRow
                    case "actualDistance": distanceRow
                    case "avgHr": pulseRow
                    default: effortRow
                    }
                }
            }
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("log-picks")
        }
    }

    /* Opens or closes a row's wheels. It never writes: an empty box stays empty until he turns a wheel or taps "Use …". */
    private func toggle(_ id: String) { open = open == id ? nil : id }

    private func isUnset(_ id: String) -> Bool { (values[id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    /* Where the wheels of an empty row stand — as the box would hold it. */
    private func start(_ id: String) -> String {
        LogPick.start(id, sport: workout.discipline.id, unit: distanceUnit, plannedMinutes: plannedMinutes) ?? ""
    }
    /* What a row's wheels stand at: his value, or the start figure while the box is empty. */
    private func wheelText(_ id: String) -> String { isUnset(id) ? start(id) : (values[id] ?? "") }
    /* The start figure in words ("130", "5 km") while the box is empty; nil once it holds something. */
    private func startWords(_ id: String) -> String? {
        isUnset(id) ? LogPick.rowWords(id, start(id), unit: distanceUnit) : nil
    }
    private func use(_ id: String) { values[id] = start(id); open = nil }
    /* The row that stands open with its box still empty: Save will not write the figure on its wheels. */
    private var unsetOpen: FormField? {
        guard let open, open != "rpe", Self.picked.contains(open), isUnset(open) else { return nil }
        return field(open)
    }

    private var timeRow: some View {
        let id = "actualDuration"
        let minutes = LogPick.minutes(values[id] ?? "")
        return LogPickRow(id: id, label: field(id)?.label ?? "Time", value: minutes.map(LogPick.timeWords), changed: changes[id] != nil,
                          isOpen: open == id, start: startWords(id), toggle: { toggle(id) },
                          clear: { values[id] = ""; open = nil }, use: { use(id) }) {
            let hours = Binding<Int>(get: { (LogPick.minutes(wheelText(id)) ?? 0) / 60 },
                                     set: { values[id] = LogPick.timeText(hours: $0, minutes: (LogPick.minutes(wheelText(id)) ?? 0) % 60) })
            let mins = Binding<Int>(get: { (LogPick.minutes(wheelText(id)) ?? 0) % 60 },
                                    set: { values[id] = LogPick.timeText(hours: (LogPick.minutes(wheelText(id)) ?? 0) / 60, minutes: $0) })
            HStack(spacing: 0) {
                Picker("Hours", selection: hours) {
                    ForEach(0...max(LogPick.hourChoices.last ?? 12, hours.wrappedValue), id: \.self) { Text("\($0) h").tag($0) }
                }
                .pickerStyle(.wheel).frame(maxWidth: .infinity).clipped().contentShape(Rectangle()).accessibilityIdentifier("pick-actualDuration-hours")
                Picker("Minutes", selection: mins) {
                    ForEach(LogPick.minuteChoices, id: \.self) { Text("\($0) min").tag($0) }
                }
                .pickerStyle(.wheel).frame(maxWidth: .infinity).clipped().contentShape(Rectangle()).accessibilityIdentifier("pick-actualDuration-minutes")
            }
        }
    }

    private var distanceRow: some View {
        let id = "actualDistance"
        return LogPickRow(id: id, label: field(id)?.label ?? "Distance", value: LogPick.distanceWords(values[id] ?? "", unit: distanceUnit),
                          changed: changes[id] != nil, isOpen: open == id, start: startWords(id), toggle: { toggle(id) },
                          clear: { values[id] = ""; open = nil }, use: { use(id) }) {
            VStack(spacing: 4) {
                Picker("Unit", selection: unitBinding) {
                    Text("km").tag("km")
                    Text("m").tag("m")
                }
                .pickerStyle(.segmented).frame(width: 140)
                .accessibilityIdentifier("pick-actualDistance-unit")
                if distanceUnit == "m" {
                    let metres = Binding<Int>(get: { LogPick.metreChoice(LogPick.number(wheelText(id)) ?? 0) },
                                              set: { values[id] = String($0) })
                    Picker("Metres", selection: metres) {
                        ForEach(LogPick.metreChoices, id: \.self) { Text("\($0) m").tag($0) }
                    }
                    .pickerStyle(.wheel).frame(maxWidth: .infinity).clipped().contentShape(Rectangle()).accessibilityIdentifier("pick-actualDistance-metres")
                } else {
                    let km = Binding<Int>(get: { LogPick.kmParts(LogPick.number(wheelText(id)) ?? 0).km },
                                          set: { values[id] = LogPick.kmText(km: $0, tenths: LogPick.kmParts(LogPick.number(wheelText(id)) ?? 0).tenths) })
                    let tenths = Binding<Int>(get: { LogPick.kmParts(LogPick.number(wheelText(id)) ?? 0).tenths },
                                              set: { values[id] = LogPick.kmText(km: LogPick.kmParts(LogPick.number(wheelText(id)) ?? 0).km, tenths: $0) })
                    HStack(spacing: 0) {
                        Picker("Kilometres", selection: km) {
                            ForEach(LogPick.kmChoices, id: \.self) { Text("\($0)").tag($0) }
                        }
                        .pickerStyle(.wheel).frame(maxWidth: .infinity).clipped().contentShape(Rectangle()).accessibilityIdentifier("pick-actualDistance-km")
                        Picker("Tenths", selection: tenths) {
                            ForEach(LogPick.tenthChoices, id: \.self) { Text(".\($0) km").tag($0) }
                        }
                        .pickerStyle(.wheel).frame(maxWidth: .infinity).clipped().contentShape(Rectangle()).accessibilityIdentifier("pick-actualDistance-tenths")
                    }
                }
            }
        }
    }

    /* km or m: the number follows the unit (1500 m is 1.5 km), so the distance itself never changes by switching. */
    private var unitBinding: Binding<String> {
        Binding(get: { distanceUnit }, set: { new in
            guard new != distanceUnit else { return }
            if let n = LogPick.number(values["actualDistance"] ?? "") {
                let turned = new == "m" ? n * 1000 : n / 1000
                values["actualDistance"] = jsNumberString((turned * 1000).rounded() / 1000)
            }
            distanceUnit = new
        })
    }

    private var pulseRow: some View {
        let id = "avgHr"
        let n = LogPick.number(values[id] ?? "")
        return LogPickRow(id: id, label: field(id)?.label ?? "Average pulse", value: n.map { "\(Int($0.rounded()))" }, changed: changes[id] != nil,
                          isOpen: open == id, start: startWords(id), toggle: { toggle(id) },
                          clear: { values[id] = ""; open = nil }, use: { use(id) }) {
            let pulse = Binding<Int>(get: { min(220, max(40, Int((LogPick.number(wheelText(id)) ?? Double(LogPick.pulseStart)).rounded()))) },
                                     set: { values[id] = String($0) })
            Picker("Average pulse", selection: pulse) {
                ForEach(LogPick.pulseChoices, id: \.self) { Text("\($0)").tag($0) }
            }
            .pickerStyle(.wheel).frame(maxWidth: .infinity).clipped().contentShape(Rectangle()).accessibilityIdentifier("pick-avgHr-wheel")
        }
    }

    private var effortRow: some View {
        let id = "rpe"
        let text = values[id] ?? ""
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(field(id)?.label ?? "Effort").font(.body).foregroundStyle(Theme.text)
                Spacer(minLength: 0)
                // Also an effort that is stored but is not 1 to 10 ("12 · not 1 to 10"): seen, and Clear takes it out.
                if let words = LogPick.effortShown(text) {
                    Text(words).font(.body.weight(.semibold)).foregroundStyle(Theme.today)
                        .accessibilityIdentifier("pick-rpe-value")
                    Button("Clear") { values[id] = "" }
                        .settingsButton(tint: Theme.today)
                        .accessibilityIdentifier("pick-rpe-clear")
                }
            }
            EffortSteps(selected: LogPick.effortStep(text)?.figure, idPrefix: "log-effort-step") { values[id] = String($0) }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
    }

    private func binding(_ id: String) -> Binding<String> {
        Binding(get: { values[id] ?? "" }, set: { values[id] = $0 })
    }

    // MARK: opening

    private func load() {
        guard !loaded else { return }
        loaded = true
        #if DEBUG
        GearSeed.forPicture(today: store.today)
        if let row = ProcessInfo.processInfo.environment["AMSWS_LOG_OPEN"] { open = row }
        #endif
        showHealthOff = !healthOffSaid
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_RESET"] != nil { showHealthOff = true }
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
        // 2.53: a session not yet done opens with the plan's time in — Save alone logs it as planned.
        if !adjusting, (filled["actualDuration"] ?? "").isEmpty, fields.all.contains(where: { $0.id == "actualDuration" }),
           let plannedMinutes {
            values["actualDuration"] = String(plannedMinutes)
        }
        prefilled = values
        // A session with values in the extra fields opens showing them.
        let primaryIds = Set(fields.primary.map(\.id))
        if fields.all.contains(where: { !primaryIds.contains($0.id) && !(filled[$0.id] ?? "").isEmpty }) { showAll = true }
    }

    /* 2.53: the watch's numbers, already filled in — only for a session not yet done, and only while he has changed nothing. */
    private func fillFromGarmin() async {
        load()
        guard !adjusting, !workout.missed else { return }
        var found: GarminActivitySummary?
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_LOG_GARMIN"] != nil {
            found = GarminActivitySummary(id: 917_100, typeKey: "running", day: workout.dayKey, startGMT: Date(), seconds: 44 * 60, metres: 8100, avgHr: 141)
        }
        #endif
        if found == nil {
            found = await GarminRecent.shared.activity(for: workout, plannedSeconds: Plan.plannedSeconds(workout, mapping),
                                                       used: NeighbourRules.garminIdsUsed(store.displayed), today: store.today)
        }
        guard let found, loaded, values == prefilled, !saved else { return }
        let mark = GarminMark.Mark(key: workout.key, activities: [found])
        guard let entry = GarminMark.entry(for: mark, sport: workout.discipline.id) else { return }
        let has = Set(fields.all.map(\.id))
        var filled: [String: String] = [:]
        if has.contains("actualDuration"), let t = entry.actualDuration { filled["actualDuration"] = t }
        if has.contains("actualDistance"), let d = entry.actualDistance { filled["actualDistance"] = d; distanceUnit = entry.distanceUnit ?? distanceUnit; watchUnit = distanceUnit }
        if has.contains("avgHr"), let hr = entry.avgHr { filled["avgHr"] = hr }
        for (id, v) in filled { values[id] = v }
        watchFilled = filled
        prefilled = values
        fromGarmin = found
    }

    /* 2.58: when this workout was, by the watch (Garmin, else Apple Health); nil when neither knows it. */
    private func photoWindow() async -> ClosedRange<Date>? {
        let length = Stats.actualSeconds(workout, mapping) ?? Plan.plannedSeconds(workout, mapping)
        var there = GarminRecent.shared.activities.filter { $0.day == workout.dayKey }
        if there.isEmpty, GarminKey.isSaved, !GarminKey.isFake {
            // Not longer than six seconds: without an answer the photos of the day are offered.
            let day = workout.dayKey
            there = await withCheckedContinuation { c in
                var answered = false
                func answer(_ list: [GarminActivitySummary]) { if !answered { answered = true; c.resume(returning: list) } }
                Task { @MainActor in answer((try? await GarminClient.shared.activities(from: day, to: day)) ?? []) }
                Task { @MainActor in try? await Task.sleep(nanoseconds: 6_000_000_000); answer([]) }
            }
        }
        if let a = fromGarmin ?? GarminActivity.match(day: workout.dayKey, sport: workout.discipline.id, seconds: length, among: there), let start = a.startGMT {
            return PhotoWindow258.around(start: start, seconds: a.seconds)
        }
        return healthWorkouts.first(where: Self.matches(workout.discipline.id)).map { PhotoWindow258.around(start: $0.start, seconds: $0.seconds) }
    }

    static func garminLine(_ a: GarminActivitySummary, sport: String) -> String {
        var parts = [WeekPace.duration(a.seconds)]
        if let m = a.metres, m > 0 { parts.append(sport == "swim" ? "\(SafeNumbers264.whole(m)) m" : jsNumberString((m / 100).rounded() / 10) + " km") }
        if let hr = a.avgHr, hr > 0 { parts.append("pulse \(Int(hr.rounded()))") }
        return "Filled in from your watch: " + parts.joined(separator: " \u{00B7} ") + "."
    }

    /* The workouts that are this session's own sport. */
    static func matches(_ sport: String) -> (HealthWorkout) -> Bool {
        { h in sport == "other" || sport == "brick" || h.sport == sport || (sport == "run" && h.sport == "walk") }
    }

    // MARK: Save

    private func save() {
        guard !saved else { return }
        problem = nil; nothing = nil
        guard !photosLoading else { problem = PhotoStrip.waitLine; return }
        // A typed box that is not a number is never saved, and never silently dropped: the box says so and the page stays.
        // Only a box he changed is checked: an old value he did not touch is not written and never stops Save.
        if let bad = fields.all.first(where: { changes[$0.id] != nil && LogPick.problem($0, values[$0.id] ?? "") != nil }) {
            if !shown.contains(where: { $0.id == bad.id }) { showAll = true }
            checked = true
            problem = "\(bad.label): " + (LogPick.problem(bad, values[bad.id] ?? "") ?? "") + " Nothing was saved."
            return
        }
        let extrasApply = LogExtrasDraft.applies(workout, seconds: parseDuration(values["actualDuration"]) ?? Plan.plannedSeconds(workout, mapping))
        // Round 28 safety: the notes beside the log are kept FIRST. If they cannot be kept, nothing is logged and he
        // is told, so a second Save never queues the log twice; notes alone never touch the log (LogSave.step).
        let notKept = "The notes could not be saved on this \(Device.word), so nothing was saved. Try again, or clear the notes."
        switch LogSave.step(logChanges: !changes.isEmpty, notesDiffer: extras.differs(for: workout.key, extrasApply), photoAdded: addedPhoto) {
        case .nothingChanged:
            nothing = "Nothing has changed, so there is nothing to save. Cancel closes this page."
        case .closeOnly:
            dismiss()
        case .notesOnly:
            guard extras.apply(to: workout.key, extrasApply) else { problem = notKept; return }
            SuggestionKeeper.shared.ache(extras.niggle, on: workout)   // 2.84
            saved = true
            dismiss()
        case .logAndNotes:
            // 2.53: the page never closes as if saved when this device may not log just now.
            guard store.canLog else {
                problem = "The plan cannot take a log on this \(Device.word) just now, so nothing was saved. Try again in a moment."
                return
            }
            guard extras.apply(to: workout.key, extrasApply) else { problem = notKept; return }
            if usedHealth { HealthMark.remember(workout) }
            var entry = LogForm.entry(from: changes, distanceUnit: distanceUnit)
            // The watch's numbers, saved as they came: the activity is used, so it marks no other session.
            // (While any of time, distance or pulse is still the watch's, and no other session took the activity meanwhile.)
            var own: LogEntry?
            if let fromGarmin, !adjusting, !NeighbourRules.garminIdsUsed(store.displayed).contains(fromGarmin.id) {
                let kept = LogHand253.stillWatch(values: values, watch: watchFilled, unit: distanceUnit, watchUnit: watchUnit)
                let source = NeighbourRules.garminSource(fromGarmin)
                let parts = LogHand253.entries(changes: changes, kept: kept, distanceUnit: distanceUnit, source: source)
                if store.planLivesHere, parts.count == 2 {
                    // A number he corrected, his effort and his note are his own hand: they travel right after the
                    // watch's boxes, so each keeps its own time (LogHand253).
                    entry = parts[0]; own = parts[1]
                } else if !kept.isEmpty {
                    entry.tickedFrom = source
                }
            }
            // 2.49: a session logged with details for the first time is recorded for Today's list (no line since 2.57);
            // a correction of one already done is not a new action. Saved with the watch's numbers it is
            // "Marked from Garmin" there instead (one line for one thing, with its own Undo).
            if entry.tickedFrom == nil, !workout.logged || workout.missed {
                TodayActionLog.shared.done(workout, seconds: parseDuration(values["actualDuration"]) ?? Plan.plannedSeconds(workout, mapping),
                                           today: store.today)
            }
            store.log(workout, entry)
            if let own { store.log(workout, own) }
            SuggestionKeeper.shared.ache(extras.niggle, on: workout)   // 2.84: after the log, so a card never targets the session just done
            saved = true
            dismiss()
        }
    }
}

/* 2.53: one pick row — the name, the value as a small button, and under it (when open) its wheels and "Clear". */
struct LogPickRow<Wheels: View>: View {
    let id: String
    let label: String
    /* The value in words ("45 min"); nil when the box is empty. */
    let value: String?
    let changed: Bool
    let isOpen: Bool
    /* While the box is empty: the figure its wheels stand at, in words ("130", "5 km"). Nil once the box holds something. */
    let start: String?
    let toggle: () -> Void
    let clear: () -> Void
    /* Takes the start figure as his own and closes the row. */
    let use: () -> Void
    @ViewBuilder var wheels: () -> Wheels

    /* Open, and nothing set yet: the wheels show a start figure that Save will not write. */
    private var unset: String? { value == nil ? start : nil }

    var body: some View {
        VStack(spacing: 0) {
            Button(action: toggle) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(label).font(.body).foregroundStyle(Theme.text)
                    Spacer(minLength: 0)
                    Text(value ?? "Pick")
                        .font(.body.weight(.semibold).monospacedDigit())
                        .foregroundStyle(isOpen ? Color.white : Theme.today)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(isOpen ? Theme.mainButton : Theme.surface2))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(changed && !isOpen ? Theme.today : Color.clear, lineWidth: 1.5))
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("pick-" + id)
            .accessibilityLabel("\(label), \(value ?? "not set")")
            if isOpen {
                wheels()
                    .frame(maxWidth: .infinity).frame(maxHeight: 150)
                    .clipped()
                if let unset {
                    // The box is still empty: the screen itself says that the figure on the wheels is not his yet.
                    Text(LogPick.unsetWords(start: unset))
                        .font(.footnote).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12).padding(.bottom, 6)
                        .accessibilityIdentifier("pick-" + id + "-unset")
                    HStack(spacing: 8) {
                        // Side by side, equally wide (half each); only Save is full colour on this page.
                        Button(action: clear) { Text("Leave empty").frame(maxWidth: .infinity) }
                            .settingsButton(tint: Theme.today)
                            .accessibilityIdentifier("pick-" + id + "-clear")
                        Button(action: use) { Text("Use \(unset)").frame(maxWidth: .infinity) }
                            .settingsButton(tint: Theme.today)
                            .accessibilityIdentifier("pick-" + id + "-done")
                    }
                    .padding(.horizontal, 12).padding(.bottom, 8)
                } else {
                    HStack(spacing: 8) {
                        Spacer(minLength: 0)
                        // Side by side, equally wide; only Save is full colour on this page.
                        Button(action: clear) { Text("Clear").frame(minWidth: 52) }
                            .settingsButton(tint: Theme.today)
                            .accessibilityIdentifier("pick-" + id + "-clear")
                        Button(action: toggle) { Text("Done").frame(minWidth: 52) }
                            .settingsButton(tint: Theme.today)
                            .accessibilityIdentifier("pick-" + id + "-done")
                    }
                    .padding(.horizontal, 12).padding(.bottom, 8)
                }
            }
        }
    }
}

struct FieldBox: View {
    let field: FormField
    @Binding var text: String
    let changed: Bool
    var unitPicker: Binding<String>?
    /* 2.53: why this box cannot be saved as it stands; nil when it can. */
    var problem: String?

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
                // Return makes a new line here; only Save saves.
                TextField(field.placeholder, text: $text, axis: .vertical)
                    .lineLimit(3...6)
                    .textFieldStyle(.plain)
                    .padding(12)
                    .background(box)
                    .accessibilityIdentifier("field-" + field.id)
            } else {
                TextField(field.placeholder, text: $text)
                    .keyboardType(field.keys == .decimal ? .decimalPad : (field.keys == .digits ? .numberPad : .numbersAndPunctuation))
                    .autocorrectionDisabled()
                    .padding(12)
                    .background(box)
                    .accessibilityIdentifier("field-" + field.id)
            }
            if let problem {
                Text(problem).font(.footnote).foregroundStyle(Theme.danger)
                    .accessibilityIdentifier("field-" + field.id + "-problem")
            } else if !field.hint.isEmpty {
                Text(field.hint).font(.caption).foregroundStyle(Theme.secondary)
            }
        }
    }

    private var box: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Theme.surface)
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(problem != nil ? Theme.danger : (changed ? Theme.today : Theme.fieldEdge), lineWidth: changed || problem != nil ? 2 : 1))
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

/* Health is on and had nothing. 2.67 (his ask): said in one line; where to look is in Settings and the guide. */
struct HealthEmptyNote: View {
    let what: String

    var body: some View {
        Text("Nothing in Apple Health for \(what).").font(.caption).foregroundStyle(Theme.secondary)
            .accessibilityIdentifier("health-empty")
    }
}

/* The day's workouts from Apple Health, one tap each to fill the boxes. */
struct HealthSuggestions: View {
    let workouts: [HealthWorkout]
    let disciplineId: String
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
        }
    }
}
