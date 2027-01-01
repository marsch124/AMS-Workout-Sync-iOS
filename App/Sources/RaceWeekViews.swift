import SwiftUI
import UIKit
import WorkoutCore

/*
 * Round 30, lane raceweek: the tune-up race (12), race week (13) and the race report (15).
 * Cards and pages in the Body look: a head card filled with the page's colour, tiles, slim bars, a colour of
 * its own for each card (never green, red or teal as a card colour). A tune-up race is a race, so its tile is
 * the race's red, as everywhere. Nothing here changes his plan except "Take it" on the tune-up card, in one
 * batch with one Undo. Everything he types or ticks is on the shelf (raceweek/…), so it follows him.
 */

// MARK: - colours

enum RaceWeekLook {
    /* Filled cards carry white words, so their fill is the same deep colour by day and night. */
    static let weekFill = Color(hex: 0x4F46E5)
    static let reportFill = Color(hex: 0x7C3AED)
}

// MARK: - what is coming up

struct RaceWeekTarget: Equatable, Identifiable {
    let id: String
    let day: String
    let title: String
    let size: RaceSize?
    let start: String?
    let isTuneUp: Bool

    /* The plan's own race and every tune-up, soonest first. */
    @MainActor static func all(_ store: Store) -> [RaceWeekTarget] {
        let shelf = ShelfStore.shared
        var out: [RaceWeekTarget] = []
        if let r = RaceInfo.current(store) {
            let start = shelf.value(String.self, for: RaceWeekKeys.start(r.day))
            out.append(RaceWeekTarget(id: "main-" + r.day, day: r.day, title: r.words.name, size: RaceSize.from(title: r.title), start: start, isTuneUp: false))
        }
        for t in TuneUpList.sorted(shelf.value([TuneUp].self, for: RaceWeekKeys.tuneups) ?? []) {
            out.append(RaceWeekTarget(id: t.id, day: t.day, title: t.title, size: t.size, start: t.start.isEmpty ? nil : t.start, isTuneUp: true))
        }
        return out.sorted { $0.day < $1.day }
    }

    /* The race whose week it is: 0…7 days ahead, the soonest. */
    @MainActor static func inRaceWeek(_ store: Store) -> RaceWeekTarget? {
        all(store).first { RaceWeek.isOn(days: Stats.daysBetween(store.today, $0.day)) }
    }

    /* Races that were run in the last `within` days (0 = any time ago), newest first. */
    @MainActor static func past(_ store: Store, within: Int = 0) -> [RaceWeekTarget] {
        all(store).filter { $0.day <= store.today && (within == 0 || Stats.daysBetween($0.day, store.today) <= within) }.reversed()
    }

    static func invented(today: String) -> RaceWeekTarget {
        RaceWeekTarget(id: "invented", day: PlanView.addDays(today, 5), title: RaceWords281(RaceLook.sample).name, size: .half, start: "07:30", isTuneUp: false)
    }
}

// MARK: - small pieces

struct OutlineButton: View {
    let title: String
    let colour: Color
    let id: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(colour)
                .padding(.horizontal, 10).frame(minHeight: 28)
                .background(Capsule().stroke(colour.opacity(0.6), lineWidth: 1.2))
                .padding(.vertical, 6).contentShape(Rectangle()).padding(.vertical, -6)   // slim to look at, roomy to tap
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

/* A page with Cancel and Save (Escape = Cancel). */
struct SaveFrame<Content: View>: View {
    let title: String
    let idPrefix: String
    let ground: Color
    let canSave: Bool
    let save: () -> Void
    @ViewBuilder let content: Content
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) { content }
                    .padding(14).frame(maxWidth: 640).frame(maxWidth: .infinity)
            }
            .background(ground.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier(idPrefix + "-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save(); dismiss() }.disabled(!canSave).accessibilityIdentifier(idPrefix + "-save")
                }
            }
        }
        .tint(Theme.plan)
    }
}

func labelled(_ label: String, @ViewBuilder _ content: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: 3) {
        Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
        content()
    }
}

func textBox(_ prompt: String, _ text: Binding<String>, id: String, keyboard: UIKeyboardType = .default) -> some View {
    TextField(prompt, text: text)
        .keyboardType(keyboard)
        .textFieldStyle(.plain)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(RaceLook.box)).overlay(FieldEdge(radius: 10))
        .accessibilityIdentifier(id)
}

func year(_ day: String) -> String {
    parseDayKey(day).map { String(utc.component(.year, from: $0)) } ?? ""
}

// MARK: - 12 · the tune-up race on the race page

/* A tune-up on its page: a tap opens it to change. */
struct TuneUpTile: View {
    let tuneUp: TuneUp
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            RaceRow(name: tuneUp.title, value: Dates.short(tuneUp.day) + " " + year(tuneUp.day),
                    sub: [tuneUp.distanceWords, tuneUp.place, tuneUp.start.isEmpty ? "" : "start " + tuneUp.start].filter { !$0.isEmpty }.joined(separator: " \u{00B7} "),
                    chevron: true)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("tuneup-tile-" + tuneUp.day)
    }
}

/* Add or change a tune-up. Cancel and Save; a changed one can be taken out. */
struct TuneUpEdit: View {
    let tuneUp: TuneUp?
    let today: String
    @ObservedObject private var shelf = ShelfStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var date = Date()
    @State private var size = RaceSize.sprint
    @State private var km = ""
    @State private var place = ""
    @State private var start = ""
    @State private var loaded = false
    @State private var askRemove = false

    private var kmValue: Double? { Double(km.replacingOccurrences(of: ",", with: ".")) }
    private var startOK: Bool { start.trimmingCharacters(in: .whitespaces).isEmpty || ClockText.minutes(start) != nil }
    private var canSave: Bool { startOK && (size != .other || km.isEmpty || ((kmValue ?? 0) > 0 && (kmValue ?? 0) <= SafeNumbers264.mostKm)) }

    var body: some View {
        SaveFrame(title: tuneUp == nil ? "Add a tune-up race" : "Tune-up race", idPrefix: "tuneup", ground: RaceLook.ground, canSave: canSave, save: save) {
            labelled("Name") { textBox("Tune-up race", $name, id: "tuneup-name") }
            labelled("Date") {
                DatePicker("Date", selection: $date, displayedComponents: .date).labelsHidden()
                    .environment(\.timeZone, TimeZone(secondsFromGMT: 0) ?? .current)
                    .accessibilityIdentifier("tuneup-date")
            }
            labelled("Distance") {
                Picker("Distance", selection: $size) {
                    ForEach([RaceSize.sprint, .olympic, .other], id: \.self) { Text($0.word).tag($0) }
                }
                .pickerStyle(.segmented).accessibilityIdentifier("tuneup-size")
                if size == .other { textBox("Kilometres in all, e.g. 30", $km, id: "tuneup-km", keyboard: .decimalPad) }
            }
            labelled("Place") { textBox("Where it is", $place, id: "tuneup-place") }
            labelled("Start time") {
                textBox("07:30", $start, id: "tuneup-start", keyboard: .numbersAndPunctuation)
                if !startOK { Text("Type the time as 07:30.").font(.caption).foregroundStyle(Theme.secondary) }
            }
            if tuneUp != nil {
                OutlineButton(title: "Take out this tune-up", colour: Theme.danger, id: "tuneup-remove") { askRemove = true }
                    .padding(.top, 6)
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let t = tuneUp {
                name = t.name; size = t.size; km = t.km.map { $0.rounded() == $0 ? String(SafeNumbers264.whole($0)) : String($0) } ?? ""
                place = t.place; start = t.start; date = parseDayKey(t.day) ?? Date()
            } else {
                date = parseDayKey(PlanView.addDays(today, 42)) ?? Date()
            }
        }
        .confirmationDialog("Take out this tune-up?", isPresented: $askRemove, titleVisibility: .visible) {
            Button("Remove", role: .destructive) { remove() }
            Button("Keep it", role: .cancel) {}
        } message: {
            Text("Changes the plan made for it stay; take them back with Undo in Changes to the plan.")
        }
    }

    private func save() {
        var list = shelf.value([TuneUp].self, for: RaceWeekKeys.tuneups) ?? []
        let made = TuneUp(id: tuneUp?.id ?? UUID().uuidString, name: name.trimmingCharacters(in: .whitespaces),
                          day: dayKey(date) ?? today, size: size, km: size == .other ? kmValue : nil,
                          place: place.trimmingCharacters(in: .whitespaces), start: start.trimmingCharacters(in: .whitespaces))
        if let i = list.firstIndex(where: { $0.id == made.id }) { list[i] = made } else { list.append(made) }
        _ = shelf.set(list, for: RaceWeekKeys.tuneups)
        // A moved date is a new question: the card asks again.
        if let old = tuneUp, old.day != made.day { shelf.remove(for: RaceWeekKeys.room(made.id)) }
    }

    private func remove() {
        var list = shelf.value([TuneUp].self, for: RaceWeekKeys.tuneups) ?? []
        list.removeAll { $0.id == tuneUp?.id }
        _ = shelf.set(list, for: RaceWeekKeys.tuneups)
        if let id = tuneUp?.id { shelf.remove(for: RaceWeekKeys.room(id)) }
        dismiss()
    }
}

/*
 * "Make room for the tune-up": the exact changes listed, Take it · Keep my plan, one Undo.
 * A tune-up too close to the main race, or in a test week, gets one calm grey line and nothing is changed.
 */
struct TuneUpRoomCard: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared
    let tuneUp: TuneUp
    @State private var problem: String?

    var body: some View {
        let state = shelf.value(TuneUpRoomState.self, for: RaceWeekKeys.room(tuneUp.id))
        VStack(alignment: .leading, spacing: 6) {
            if let state, state.answer == .took {
                changed(state)
            } else if state == nil, store.canChangePlan {
                offer()
            }
            if let problem {
                Text(problem).font(.footnote).foregroundStyle(Theme.secondary).accessibilityIdentifier("tuneup-room-problem")
            }
        }
    }

    private func change() -> TuneUpRoom.Change {
        guard let book = store.book, let mapping = store.mapping,
              !TuneUpRoom.takenInPlan(book.changes, tuneUp: tuneUp) else { return TuneUpRoom.Change() }
        var mainDay = RaceInfo.current(store)?.day
        #if DEBUG
        // AMSWS_TUNEUP_ROOM=far: the fixture's race is days away; this shows the offer as if the main race were months off.
        if ProcessInfo.processInfo.environment["AMSWS_TUNEUP_ROOM"] == "far" { mainDay = PlanView.addDays(tuneUp.day, 70) }
        #endif
        return TuneUpRoom.plan(tuneUp, sessions: store.displayed, weeks: book.weeks, mainRaceDay: mainDay,
                               mapping: mapping, today: store.today)
    }

    @ViewBuilder private func offer() -> some View {
        let c = change()
        #if DEBUG
        // AMSWS_TUNEUP_ROOM=far: the fixture holds few sessions, so the card shows invented changes (buttons do nothing real).
        if ProcessInfo.processInfo.environment["AMSWS_TUNEUP_ROOM"] == "far" {
            card(headline: "Make room for the tune-up: Thu and Fri shorter and easy, Sat rest, Mon and Tue easy",
                 lines: ["Thu \u{00B7} Run 50 min \u{2192} 30 min, easy", "Fri \u{00B7} Bike 60 min \u{2192} 35 min, easy", "Sat \u{00B7} Swim taken out",
                         "Mon \u{00B7} Run 60 min, easy", "Tue \u{00B7} Bike 75 min \u{2192} 60 min, easy"], take: nil)
        } else { offerReal(c) }
        #else
        offerReal(c)
        #endif
    }

    @ViewBuilder private func offerReal(_ c: TuneUpRoom.Change) -> some View {
        if let grey = c.grey {
            Text(grey).font(.footnote).foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("tuneup-room-grey")
        } else if !c.isEmpty {
            card(headline: c.headline, lines: c.lines, take: c)
        }
    }

    private func card(headline: String, lines: [String], take c: TuneUpRoom.Change?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(headline).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("tuneup-room-headline")
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                    Text(line).font(.subheadline).foregroundStyle(Theme.secondary)
                        .accessibilityIdentifier("tuneup-room-line-\(i)")
                }
            }
            Text("A session you have done, a test or a race is never changed.").font(.caption).foregroundStyle(Theme.secondary)
            HStack(spacing: 8) {
                OutlineButton(title: RuleBookWords.takeIt, colour: Theme.plan, id: "tuneup-room-take") { if let c { take(c) } }
                OutlineButton(title: RuleBookWords.keepMyPlan, colour: Theme.plan, id: "tuneup-room-keep") {
                    if c != nil { _ = shelf.set(TuneUpRoomState(answer: .kept), for: RaceWeekKeys.room(tuneUp.id)) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("tuneup-room-card")
    }

    private func changed(_ s: TuneUpRoomState) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("Changed for the tune-up").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
            Button("Undo") { undo(s) }.font(.caption.weight(.semibold)).buttonStyle(.bordered).controlSize(.mini)
                .tint(Theme.danger).accessibilityIdentifier("tuneup-room-undo")
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("tuneup-room-changed")
    }

    private func take(_ c: TuneUpRoom.Change) {
        let batch = String(UUID().uuidString.prefix(8))
        let n = store.writeBatch { book in try TuneUpRoom.apply(c, to: &book, why: TuneUpRoom.why(batch: batch)).count }
        if let n, n > 0 {
            problem = nil
            _ = shelf.set(TuneUpRoomState(answer: .took, batch: batch), for: RaceWeekKeys.room(tuneUp.id))
        } else {
            problem = "Your plan could not be changed. Nothing was changed."
        }
    }

    private func undo(_ s: TuneUpRoomState) {
        let n = store.writeBatch { book in try TuneUpRoom.undo(batch: s.batch, in: &book) }
        if n == nil {
            problem = "Your plan could not be changed. Nothing was changed."
            return
        }
        problem = (n ?? 0) == 0 ? "The plan was changed again since, so nothing was taken back." : nil
        shelf.remove(for: RaceWeekKeys.room(tuneUp.id))
    }
}

/* In the week board: a small race-red line on a tune-up's day. */
struct TuneUpDayMark: View {
    @ObservedObject private var shelf = ShelfStore.shared
    let day: String
    var body: some View {
        let here = TuneUpList.on(day, in: shelf.value([TuneUp].self, for: RaceWeekKeys.tuneups) ?? [])
        ForEach(here) { t in
            Text("Tune-up race").font(.caption2.weight(.bold)).foregroundStyle(RaceLook.ink)
                .padding(.horizontal, 6).padding(.vertical, 3)
                .background(Capsule().fill(RaceLook.tile))
                .accessibilityIdentifier("tuneup-day-" + t.day)
        }
    }
}

// MARK: - 13 · race week

/* The card on Today and on the race page, from 7 days before until race day. */
struct RaceWeekCard: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared
    var target: RaceWeekTarget?
    @State private var open = false

    var body: some View {
        if let t = target ?? RaceWeekTarget.inRaceWeek(store) {
            let days = Stats.daysBetween(store.today, t.day)
            let ticks = shelf.value([String].self, for: RaceWeekKeys.ticks(t.day)) ?? []
            let total = RaceWeek.allItems(raceDay: t.day, size: t.size).count
            Button { open = true } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(RaceWeek.cardWords(days: days)).font(.headline).foregroundStyle(.white)
                    Text(t.title + " \u{00B7} " + Dates.short(t.day)).font(.subheadline).foregroundStyle(.white.opacity(0.9))
                    Text("\(RaceWeek.tickedCount(ticks, raceDay: t.day, size: t.size)) of \(total) things done \u{00B7} open the list \u{203A}")
                        .font(.caption).foregroundStyle(.white.opacity(0.9))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(RaceWeekLook.weekFill))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("raceweek-card")
            .sheet(isPresented: $open) { NavigationStack { RaceWeekPage(target: t) }.environmentObject(store) }
            #if DEBUG
            .task { if ProcessInfo.processInfo.environment["AMSWS_RACEWEEK_OPEN"] != nil { open = true } }
            #endif
        }
    }
}

struct RaceWeekPage: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared
    @Environment(\.dismiss) private var dismiss
    let target: RaceWeekTarget
    @State private var editingStart = false

    private var start: String { target.start ?? RaceWeek.defaultStart }

    var body: some View {
        let ticks = shelf.value([String].self, for: RaceWeekKeys.ticks(target.day)) ?? []
        let days = Stats.daysBetween(store.today, target.day)
        let total = RaceWeek.allItems(raceDay: target.day, size: target.size).count
        List {
            Section {
                RaceHead(icon: "calendar", colour: RaceWeekLook.weekFill, name: target.title,
                         line: Dates.short(target.day) + " " + year(target.day),
                         detail: [(target.isTuneUp ? "Tune-up race \u{00B7} " : "") + "\(RaceWeek.tickedCount(ticks, raceDay: target.day, size: target.size)) of \(total) things done"],
                         figure: RaceWeek.cardWords(days: max(0, days)).replacingOccurrences(of: "Race week \u{00B7} ", with: ""))
                    .accessibilityIdentifier("raceweek-head")
                if let race = RaceInfo.current(store) {
                    NavigationLink { RaceKitPage(race: race) } label: { RaceRow(icon: "checklist", colour: Theme.mainButton, name: "Kit", sub: target.isTuneUp ? "The list for " + race.words.name : nil) }
                        .raceRow().accessibilityIdentifier("raceweek-kit")
                }
            }
            ForEach(RaceWeek.days(raceDay: target.day, size: target.size).filter { !$0.items.isEmpty }) { daySection($0, ticks: ticks) }
            morning()
        }
        .raceList()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("raceweek-page")
        .navigationTitle("Race week")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("raceweek-done")
            }
        }
        .tint(Theme.plan)
        .sheet(isPresented: $editingStart) { StartTimeEdit(target: target) }
        #if DEBUG
        .task {
            if target.id == "invented", !shelf.has(RaceWeekKeys.ticks(target.day)) {
                _ = shelf.set(["d7-bike-check", "d7-guide", "d6-key-session"], for: RaceWeekKeys.ticks(target.day))
            }
        }
        #endif
    }

    private func daySection(_ d: RaceWeekDay, ticks: [String]) -> some View {
        Section {
            ForEach(d.items) { item in
                RaceTickRow(on: ticks.contains(item.id), name: item.text, id: "raceweek-item-" + item.id, words: ("done", "not done")) {
                    var now = ticks
                    if let i = now.firstIndex(of: item.id) { now.remove(at: i) } else { now.append(item.id) }
                    _ = shelf.set(now, for: RaceWeekKeys.ticks(target.day))
                }
            }
        } header: {
            HStack {
                Text(Dates.short(d.day))
                Spacer()
                Text(d.day == store.today ? "Today" : d.before == 1 ? "the day before" : "\(d.before) days before").fontWeight(d.day == store.today ? .semibold : .regular)
                    .foregroundStyle(d.day == store.today ? Theme.today : Color.secondary)
            }
            .textCase(nil)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("raceweek-day-\(d.before)")
        }
    }

    private func morning() -> some View {
        Section {
            ForEach(RaceWeek.morning(start: start)) { step in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(step.clock).monospacedDigit().foregroundStyle(.secondary)
                    Text(step.text)
                    Spacer(minLength: 0)
                }
                .raceRow()
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("raceweek-morning-" + step.clock)
            }
            if !target.isTuneUp {
                Button("Change the start time") { editingStart = true }.raceRow().accessibilityIdentifier("raceweek-start-edit")
            }
        } header: { Text("Race morning").textCase(nil).accessibilityIdentifier("raceweek-morning") } footer: {
            Text(target.start == nil ? "Counted back from an assumed start at \(RaceWeek.defaultStart)." : "Counted back from your start at \(start). Check in the race guide when transition opens and closes.")
                .accessibilityIdentifier("raceweek-morning-note")
        }
    }
}

/* The main race's start time: Cancel and Save. */
struct StartTimeEdit: View {
    let target: RaceWeekTarget
    @ObservedObject private var shelf = ShelfStore.shared
    @State private var text = ""
    @State private var loaded = false
    private var ok: Bool { text.trimmingCharacters(in: .whitespaces).isEmpty || ClockText.minutes(text) != nil }

    var body: some View {
        SaveFrame(title: "Start time", idPrefix: "raceweek-start", ground: RaceLook.ground, canSave: ok, save: save) {
            labelled("Start time") { textBox("07:30", $text, id: "raceweek-start-field", keyboard: .numbersAndPunctuation) }
            if !ok { Text("Type the time as 07:30.").font(.caption).foregroundStyle(Theme.secondary) }
        }
        .onAppear { if !loaded { loaded = true; text = target.start ?? "" } }
    }

    private func save() {
        let t = text.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { shelf.remove(for: RaceWeekKeys.start(target.day)) } else { _ = shelf.set(t, for: RaceWeekKeys.start(target.day)) }
    }
}

// MARK: - 15 · race report

extension GarminClient {
    /* Garmin's multisport parent of that day and its children: swim, T1, bike, T2, run. Empty when there is none. */
    func multisportLegs(day: String) async throws -> [RaceLegResult] {
        let list = try await activities(from: day, to: day)
        guard let parent = list.filter({ GarminMultisport.isMultisport(typeKey: $0.typeKey) }).max(by: { $0.seconds < $1.seconds }) else { return [] }
        let detail = try await tolerant("/activity-service/activity/\(parent.id)")
        var kids: [GarminMultisport.Child] = []
        for id in GarminMultisport.childIds(parent: detail) {
            if let c = GarminMultisport.child(detail: try await tolerant("/activity-service/activity/\(id)")) { kids.append(c) }
        }
        return GarminMultisport.legs(kids)
    }
}

@MainActor
final class RaceReportReader: ObservableObject {
    static let shared = RaceReportReader()
    @Published private(set) var reading: Set<String> = []
    @Published private(set) var empty: Set<String> = []
    private var tried: [String: Date] = [:]

    /* Reads Garmin for that race day when the shelf holds no report yet (or when asked again); at most once in 30 minutes. */
    func read(day: String, force: Bool = false) async {
        let shelf = ShelfStore.shared
        if !force, shelf.has(RaceWeekKeys.report(day)) { return }
        #if DEBUG
        if GarminKey.isFake {
            _ = shelf.set(RaceReport(day: day, legs: Self.inventedLegs), for: RaceWeekKeys.report(day))
            return
        }
        #endif
        guard GarminKey.isSaved, !reading.contains(day) else { return }
        if !force, let t = tried[day], Date().timeIntervalSince(t) < 30 * 60 { return }
        tried[day] = Date()
        reading.insert(day)
        defer { reading.remove(day) }
        do {
            let legs = try await GarminClient.shared.multisportLegs(day: day)
            if legs.isEmpty { empty.insert(day) } else {
                empty.remove(day)
                _ = shelf.set(RaceReport(day: day, legs: legs), for: RaceWeekKeys.report(day))
            }
        } catch {
            // No connection or no key: the card says nothing new. Cut off by leaving the page: the next look reads again.
            if Task.isCancelled { tried[day] = nil }
        }
    }

    static var inventedLegs: [RaceLegResult] {
        [RaceLegResult(leg: .swim, seconds: 2_455, metres: 1_900, speedMps: 0.77, avgHr: 131),
         RaceLegResult(leg: .t1, seconds: 262),
         RaceLegResult(leg: .bike, seconds: 10_960, metres: 90_000, speedMps: 8.2, avgHr: 139),
         RaceLegResult(leg: .t2, seconds: 141),
         RaceLegResult(leg: .run, seconds: 7_820, metres: 21_100, speedMps: 2.7, avgHr: 152)]
    }
}

/* The report's row on the race page; it says so when Garmin holds nothing yet. */
struct RaceReportRow: View {
    let target: RaceWeekTarget
    let named: Bool
    let open: () -> Void
    var body: some View {
        let there = Self.isThere(target)
        Button(action: open) {
            RaceRow(icon: "doc.text", colour: RaceWeekLook.reportFill, name: "Race report",
                    value: there ? Dates.short(target.day) : "Not on Garmin yet",
                    sub: named ? target.title : nil, chevron: there)
        }
        .buttonStyle(.plain).disabled(!there).raceRow()
        .accessibilityIdentifier(there ? "race-report-card" : "race-report-none")
    }

    @MainActor static func isThere(_ t: RaceWeekTarget) -> Bool {
        ShelfStore.shared.value(RaceReport.self, for: RaceWeekKeys.report(t.day)).map { !$0.legs.isEmpty } ?? false
    }
}

/* The card on Today. */
struct RaceReportCard: View {
    @ObservedObject private var shelf = ShelfStore.shared
    @ObservedObject private var reader = RaceReportReader.shared
    let target: RaceWeekTarget
    @State private var open = false

    var body: some View {
        let report = shelf.value(RaceReport.self, for: RaceWeekKeys.report(target.day))
        Group {
            if let report, !report.legs.isEmpty {
                Button { open = true } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Race report").font(.headline).foregroundStyle(.white)
                        Text(target.title + " \u{00B7} " + Dates.short(target.day)).font(.subheadline).foregroundStyle(.white.opacity(0.9))
                        Text("Each leg, the changeovers and your pacing against plan \u{203A}").font(.caption).foregroundStyle(.white.opacity(0.9))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(RaceWeekLook.reportFill))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("race-report-card")
                .sheet(isPresented: $open) { NavigationStack { RaceReportPage(target: target) } }
                #if DEBUG
                .task { if ProcessInfo.processInfo.environment["AMSWS_RACE_REPORT_OPEN"] != nil { open = true } }
                #endif
            } else if reader.empty.contains(target.day) {
                Text("Garmin holds no triathlon on \(Dates.short(target.day)) yet. The race report appears when it does.")
                    .font(.footnote).foregroundStyle(Theme.secondary)
                    .accessibilityIdentifier("race-report-none")
            } else {
                // 2.20: nothing yet, but a view all the same, or the read below never runs; no room taken (rows are 10 apart).
                Color.clear.frame(height: 0).padding(.top, -10).accessibilityHidden(true)
            }
        }
        .task { await reader.read(day: target.day) }
    }
}

struct RaceReportPage: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared
    @ObservedObject private var reader = RaceReportReader.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    let target: RaceWeekTarget
    @State private var payload: SharePayload?

    private var plan: RacePacing { shelf.value(RacePacing.self, for: RaceKeys.pacing(target.day)) ?? RacePacing() }

    var body: some View {
        let report = shelf.value(RaceReport.self, for: RaceWeekKeys.report(target.day)) ?? RaceReport(day: target.day, legs: [])
        let rows = report.rows(plan: plan)
        let total = report.legs.reduce(0) { $0 + $1.seconds }
        List {
            Section {
                RaceHead(icon: "doc.text", colour: RaceWeekLook.reportFill, name: target.title,
                         line: Dates.short(target.day) + " " + year(target.day), detail: ["All five parts, from Garmin"], figure: formatDuration(total))
                    .accessibilityIdentifier("race-report-total")
            }
            Section {
                ForEach(rows, id: \.leg) { legRow($0) }
            } header: {
                HStack(spacing: 10) {
                    Text("Times")
                    Spacer()
                    if !typeSize.isAccessibilitySize {
                        if !plan.isEmpty { Text("Planned").frame(width: 76, alignment: .trailing) }
                        Text("Raced").frame(width: 76, alignment: .trailing)
                    }
                }
                .textCase(nil)
            } footer: {
                if plan.isEmpty { Text("Type your times on the race page to see each part against your plan.") }
            }
            if !plan.isEmpty {
                Section {
                    ForEach(Array(report.keep(plan: plan).enumerated()), id: \.offset) { i, line in
                        Text(line).raceRow().accessibilityIdentifier("race-report-keep-\(i)")
                    }
                } header: { Text("What to keep").textCase(nil).accessibilityIdentifier("race-report-keep") }
            }
            Section { Button("Share as PDF") { share(report, rows) }.raceRow().accessibilityIdentifier("race-report-share") }
        }
        .raceList()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("race-report-page")
        .navigationTitle("Race report")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("race-report-done")
            }
        }
        .tint(Theme.plan)
        .sheet(item: $payload) { ActivitySheet(items: $0.items) }
        .task {
            #if DEBUG
            if target.id == "invented-report", !shelf.has(RaceKeys.pacing(target.day)) {
                _ = shelf.set(RacePacing(swim: 2_400, t1: 270, bike: 10_800, t2: 150, run: 7_500), for: RaceKeys.pacing(target.day))
            }
            if ProcessInfo.processInfo.environment["AMSWS_RACE_REPORT_PDF"] != nil { _ = makePDF(report, report.rows(plan: plan)) }
            #endif
        }
    }

    /* One part: planned and raced side by side, as Likely and Yours on the race page; how it went under the name. */
    private func legRow(_ r: RaceReport.Row) -> some View {
        let raced = RacePacing.words(Int(r.actual.rounded()), changeOver: r.leg.isChangeOver)
        let planned = r.planned.map { RacePacing.words($0, changeOver: r.leg.isChangeOver) } ?? "\u{2013}"
        let facts = [r.metres.map { $0 >= 1000 ? String(format: "%.1f km", $0 / 1000) : "\(Int($0)) m" },
                     RaceReport.speedWords(r.leg, mps: r.speedMps), r.avgHr.map { "pulse \(Int($0.rounded()))" }].compactMap { $0 }
        return HStack(spacing: 10) {
            Image(systemName: RacePage.icon(r.leg)).font(.body.weight(.semibold)).foregroundStyle(RacePage.colour(r.leg)).frame(width: 26)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(r.leg.word)
                        if typeSize.isAccessibilitySize {
                            if !plan.isEmpty { Text("Planned " + planned).font(.footnote).foregroundStyle(.secondary) }
                            Text("Raced " + raced)
                        }
                    }
                    Spacer(minLength: 0)
                    if !typeSize.isAccessibilitySize {
                        if !plan.isEmpty { Text(planned).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.6).frame(width: 76, alignment: .trailing) }
                        Text(raced).lineLimit(1).minimumScaleFactor(0.6).frame(width: 76, alignment: .trailing)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                if !facts.isEmpty { Text(facts.joined(separator: " \u{00B7} ")).font(.caption).foregroundStyle(.secondary) }
            }
        }
        .monospacedDigit()
        .raceRow(4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((["\(r.leg.word), raced \(raced)"] + (r.planned == nil ? [] : ["planned " + planned]) + facts).joined(separator: ", "))
        .accessibilityIdentifier("race-report-leg-" + r.leg.rawValue)
    }

    // MARK: PDF (A4, black on white, as the plan print is)

    private func share(_ report: RaceReport, _ rows: [RaceReport.Row]) {
        if let url = makePDF(report, rows) { payload = SharePayload(items: [url]) }
    }

    @MainActor private func makePDF(_ report: RaceReport, _ rows: [RaceReport.Row]) -> URL? {
        let page = RaceReportPrintPage(title: target.title, date: Dates.short(target.day) + " " + year(target.day), rows: rows, keep: report.keep(plan: plan),
                                       total: report.legs.reduce(0) { $0 + $1.seconds })
        let renderer = ImageRenderer(content: page)
        let name = "Race report \(target.day).pdf"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        var written = false
        renderer.render { _, draw in
            var box = CGRect(x: 0, y: 0, width: 595, height: 842)
            guard let pdf = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            pdf.beginPDFPage(nil)
            draw(pdf)
            pdf.endPDFPage()
            pdf.closePDF()
            written = true
        }
        return written ? url : nil
    }
}

private struct RaceReportPrintPage: View {
    let title: String
    let date: String
    let rows: [RaceReport.Row]
    let keep: [String]
    let total: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Race report").font(.system(size: 11, weight: .bold)).foregroundStyle(.gray)
            Text(title).font(.system(size: 22, weight: .bold))
            Text(date + " \u{00B7} all five parts " + formatDuration(total)).font(.system(size: 12))
            Rectangle().fill(.black).frame(height: 0.5)
            ForEach(rows, id: \.leg) { r in
                VStack(alignment: .leading, spacing: 3) {
                    Text(RaceReport.line(r)).font(.system(size: 13, weight: .semibold))
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.gray.opacity(0.2))
                            Capsule().fill(Color.black.opacity(0.75)).frame(width: max(5, g.size.width * r.fillFraction))
                            if let p = r.plannedFraction { Rectangle().fill(.red).frame(width: 2, height: 10).offset(x: g.size.width * p - 1) }
                        }
                    }
                    .frame(height: 7)
                    let facts = [r.metres.map { $0 >= 1000 ? String(format: "%.1f km", $0 / 1000) : "\(Int($0)) m" },
                                 RaceReport.speedWords(r.leg, mps: r.speedMps), r.avgHr.map { "pulse \(Int($0.rounded()))" }].compactMap { $0 }
                    if !facts.isEmpty { Text(facts.joined(separator: " \u{00B7} ")).font(.system(size: 10)).foregroundStyle(.gray) }
                }
            }
            Text("What to keep").font(.system(size: 13, weight: .bold)).padding(.top, 6)
            ForEach(Array(keep.enumerated()), id: \.offset) { _, line in Text(line).font(.system(size: 12)) }
            Spacer(minLength: 0)
            Text("The red mark on a bar is the planned time.").font(.system(size: 9)).foregroundStyle(.gray)
        }
        .foregroundStyle(.black)
        .padding(36)
        .frame(width: 595, height: 842, alignment: .topLeading)
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }
}

// MARK: - Today

/* One hook on Today: the tune-up question, race week, and the race report for a week after the race. */
struct RaceTodayCards: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared
    @State private var rehearsalOpen = false

    var body: some View {
        let tuneUps = TuneUpList.sorted(shelf.value([TuneUp].self, for: RaceWeekKeys.tuneups) ?? []).filter { $0.day > store.today }
        let recent = RaceWeekTarget.past(store, within: 7)
        let rehearsal = RehearsalNow.current(store).flatMap { $0.isOnToday || rehearsalOpen ? $0 : nil }   // 2.78
        if rehearsal != nil || !tuneUps.isEmpty || RaceWeekTarget.inRaceWeek(store) != nil || !recent.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(tuneUps) { t in
                    if shelf.value(TuneUpRoomState.self, for: RaceWeekKeys.room(t.id)) == nil { TuneUpRoomCard(tuneUp: t) }
                }
                if let rehearsal { RehearsalCard(now: rehearsal, open: $rehearsalOpen) }
                RaceWeekCard()
                ForEach(recent) { RaceReportCard(target: $0) }
                // 2.53 (E5): for a week after the race, the way to his result page.
                ForEach(recent) { RaceResultCard253(target: $0) }
            }
        }
    }
}

// MARK: - pictures (DEBUG only)

#if DEBUG
enum TuneUpDebug {
    /* A Sunday about three weeks ahead, in whatever plan is open. */
    static func invented(_ today: String) -> TuneUp {
        var d = PlanView.addDays(today, 21)
        while PlanView.weekStart(d) != PlanView.addDays(d, -6) { d = PlanView.addDays(d, 1) }
        return TuneUp(id: "invented", name: "Spring tune-up", day: d, size: .olympic, place: "The lake", start: "09:00")
    }
}

/*
 * Launch switches: AMSWS_TUNEUP_EDIT=1 (the Add page), AMSWS_TUNEUP_ROOM=1 (the card alone, with an invented tune-up),
 * AMSWS_RACEWEEK=1 (the page, an invented half race in 5 days; AMSWS_RACEWEEK_CARD=1 the card alone),
 * AMSWS_RACE_REPORT=1 (the page with invented Garmin legs; AMSWS_RACE_REPORT_CARD=1 the card alone; AMSWS_RACE_REPORT_PDF=1 also writes the PDF).
 * With AMSWS_RACE_PAGE=1 the race page itself shows the same cards (AMSWS_TUNEUP_ROOM / AMSWS_TUNEUP_EDIT seed and open them there).
 */
struct RaceWeekDebugScreens: View {
    @EnvironmentObject var store: Store
    private let env = ProcessInfo.processInfo.environment

    var body: some View {
        if env["AMSWS_RACE_PAGE"] == nil, env["AMSWS_TUNEUP_EDIT"] != nil {
            TuneUpEdit(tuneUp: nil, today: store.today).environmentObject(store)
        }
        if env["AMSWS_RACE_PAGE"] == nil, env["AMSWS_TUNEUP_ROOM"] != nil {
            NavigationStack { TuneUpsPage() }.environmentObject(store)
                .onAppear { _ = ShelfStore.shared.set([TuneUpDebug.invented(store.today)], for: RaceWeekKeys.tuneups) }
        }
        if env["AMSWS_RACEWEEK"] != nil {
            NavigationStack { RaceWeekPage(target: .invented(today: store.today)) }.environmentObject(store)
        }
        if env["AMSWS_RACEWEEK_CARD"] != nil {
            VStack { RaceWeekCard(target: .invented(today: store.today)).padding(12); Spacer() }
                .background(Theme.bg.ignoresSafeArea()).environmentObject(store)
        }
        if env["AMSWS_RACE_REPORT"] != nil || env["AMSWS_RACE_REPORT_CARD"] != nil {
            let t = RaceWeekTarget(id: "invented-report", day: PlanView.addDays(store.today, -1), title: RaceWords281(RaceLook.sample).name, size: .half, start: nil, isTuneUp: false)
            let _ = ShelfStore.shared.set(RaceReport(day: t.day, legs: RaceReportReader.inventedLegs), for: RaceWeekKeys.report(t.day))
            if env["AMSWS_RACE_REPORT"] != nil {
                NavigationStack { RaceReportPage(target: t) }.environmentObject(store)
            } else {
                VStack { RaceReportCard(target: t).padding(12); Spacer() }.background(Theme.bg.ignoresSafeArea()).environmentObject(store)
            }
        }
        RaceResultDebugScreens253().environmentObject(store)
        if env["AMSWS_REHEARSAL"] != nil {
            Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)
                .task(id: store.displayed.count) { if !store.displayed.isEmpty { RehearsalDebug.seed(store) } }
        }
    }
}
#endif
