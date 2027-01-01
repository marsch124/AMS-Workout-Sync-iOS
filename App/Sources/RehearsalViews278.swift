import SwiftUI
import WorkoutCore

/*
 * 2.78: the dress rehearsal (his pick, 29 December 2026). On the race page he chooses a day already in his plan;
 * the page shows the morning and each part of the race in his own words from the race page. From the day itself on
 * every part asks Works, Change or Not tried; what to change stands on the race page until he ticks it.
 * Nothing here changes the plan. Rules: Core's Rehearsal278.
 */
enum RehearsalLook {
    /* Its own colour: fuchsia. It only tells the card apart from race week (indigo) and the report (purple). */
    static let fill = Color(hex: 0xA21CAF)
}

/* Everything about his rehearsal just now, read in one place. */
@MainActor
struct RehearsalNow {
    let race: RaceInfo
    let pick: Rehearsal
    let session: Workout?
    let day: String
    let phase: RehearsalRules.Phase
    let answers: [RehearsalPart: RehearsalAnswer]

    var answered: Int { RehearsalRules.answered(answers, of: pick) }
    var missed: Bool { session?.missed ?? false }
    var title: String { ShortName273.short((session?.title ?? pick.title).bikeWords) }
    /* The race page's row: its day, or how far his answers are once the day has come. */
    var rowWords: String {
        if missed { return "Missed" }
        if case .ahead = phase { return Dates.short(day) }
        return "\(answered) of \(RehearsalPart.allCases.count) answered"
    }
    var isOnToday: Bool { RehearsalRules.isOnToday(phase, answered: answered, missed: missed) }

    static func answers(_ raceDay: String) -> [RehearsalPart: RehearsalAnswer] {
        var out: [RehearsalPart: RehearsalAnswer] = [:]
        for p in RehearsalPart.allCases { out[p] = ShelfStore.shared.value(RehearsalAnswer.self, for: RehearsalKeys.answer(raceDay, p)) }
        return out
    }

    static func current(_ store: Store) -> RehearsalNow? {
        guard let race = RaceInfo.current(store),
              let pick = ShelfStore.shared.value(Rehearsal.self, for: RehearsalKeys.pick(race.day)), parseDayKey(pick.day) != nil else { return nil }
        let sessions = store.displayed
        let day = RehearsalRules.day(pick, sessions: sessions)
        return RehearsalNow(race: race, pick: pick, session: RehearsalRules.session(pick, in: sessions), day: day,
                            phase: RehearsalRules.phase(day: day, today: store.today), answers: answers(race.day))
    }
}

/* The filled card: on the session's page, and on Today the day before, the day itself and after. */
struct RehearsalCard: View {
    @EnvironmentObject var store: Store
    let now: RehearsalNow
    /* Held by who shows the card, so the page stays open when the last answer takes the card away. */
    @Binding var open: Bool

    private var line: String {
        if now.missed { return "Marked missed. Tap to choose another day \u{203A}" }
        let all = RehearsalPart.allCases.count
        switch now.phase {
        case .ahead: return "The morning, your kit, food and pace \u{203A}"
        case .today where now.answered == 0: return "The morning, your kit, food and pace; afterwards, how it went \u{203A}"
        default: return now.answered == all ? "All \(all) parts answered \u{203A}" : "How did it go? \(now.answered) of \(all) parts answered \u{203A}"
        }
    }

    var body: some View {
        Button { open = true } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text("Dress rehearsal \u{00B7} " + RehearsalRules.phaseWords(now.phase).lowercasedFirst).font(.headline).foregroundStyle(.white)
                Text(now.title + " \u{00B7} " + Dates.short(now.day)).font(.subheadline).foregroundStyle(.white.opacity(0.9))
                    .multilineTextAlignment(.leading)
                Text(line).font(.caption).foregroundStyle(.white.opacity(0.9))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(RehearsalLook.fill))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("rehearsal-card")
        .sheet(isPresented: $open) { NavigationStack { RehearsalPage() }.environmentObject(store)
            // Removed while the page was open: the next rehearsal chosen must not open by itself.
            .onDisappear { if RehearsalNow.current(store) == nil { open = false } }
        }
        #if DEBUG
        .task { if ProcessInfo.processInfo.environment["AMSWS_REHEARSAL_OPEN"] != nil { open = true } }
        #endif
    }
}

private extension String {
    var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
}

/* On the session's own page, while it is the rehearsal. */
struct RehearsalOnSession: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared
    let key: String
    @State private var open = false
    var body: some View {
        if let now = RehearsalNow.current(store), now.session?.key == key || open { RehearsalCard(now: now, open: $open) }
    }
}

/* Choosing the day: the days that suit, the start time, Cancel and Save. */
struct RehearsalPick: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared
    @Environment(\.dismiss) private var dismiss
    let race: RaceInfo
    @State private var chosen: String?
    @State private var start = ""
    @State private var loaded = false
    @State private var askRemove = false

    static func candidates(_ store: Store, race: RaceInfo) -> [RehearsalRules.Candidate] {
        guard let mapping = store.mapping else { return [] }
        let list = RehearsalRules.candidates(store.displayed, weeks: store.book?.weeks ?? [], raceDay: race.day, today: store.today, mapping: mapping)
        #if DEBUG
        if list.isEmpty, ProcessInfo.processInfo.environment["AMSWS_REHEARSAL"] != nil { return RehearsalDebug.days(race) }
        #endif
        return list
    }

    /* The day chosen before is always there, also when it would not be offered any more; not when it was missed. */
    private static func with(_ now: RehearsalNow?, _ offered: [RehearsalRules.Candidate], race: RaceInfo, sessions: [Workout]) -> [RehearsalRules.Candidate] {
        guard let now, !now.missed, !offered.contains(where: { $0.day == now.day }) else { return offered }
        // A session renamed since is taken by its new name, so the rehearsal hangs on it again.
        let title = sessions.first { $0.key == now.pick.key && $0.dayKey == now.day }?.title ?? now.pick.title
        let own = RehearsalRules.Candidate(day: now.day, key: now.pick.key, title: title, words: ShortName273.short(title), isSimulation: false,
                                           daysToRace: Stats.daysBetween(now.day, race.day))
        return (offered + [own]).sorted { $0.day < $1.day }
    }

    private var startOK: Bool { start.trimmingCharacters(in: .whitespaces).isEmpty || ClockText.minutes(start) != nil }

    var body: some View {
        let offered = Self.candidates(store, race: race)
        let now = RehearsalNow.current(store)
        let list = Self.with(now, offered, race: race, sessions: store.displayed)
        let best = RehearsalRules.suggested(offered)
        SaveFrame(title: "Dress rehearsal", idPrefix: "rehearsal-pick", ground: RaceLook.ground,
                  canSave: startOK && list.contains { $0.day == chosen }, save: { save(list, now) }) {
            Text("One day of your plan, done like race day: same start, breakfast, kit, food and pace. Your plan is not changed.")
                .font(.footnote).foregroundStyle(.secondary)
            labelled("Which day") {
                if list.isEmpty {
                    Text("Your plan has no long day left at least two weeks before your race.").font(.subheadline).foregroundStyle(Theme.secondary)
                }
                VStack(spacing: 0) {
                    ForEach(list) { c in
                        if c.day != list.first?.day { Divider().padding(.leading, 12) }
                        row(c, best: c.day == best?.day)
                    }
                }
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(RaceLook.box))
            }
            labelled("Start time") {
                textBox(raceStart ?? RaceWeek.defaultStart, $start, id: "rehearsal-start", keyboard: .numbersAndPunctuation)
                if !startOK { Text("Type the time as 07:30.").font(.caption).foregroundStyle(Theme.secondary) }
                else if let raceStart { Text("Empty means as your race, \(raceStart).").font(.caption).foregroundStyle(Theme.secondary) }
            }
            if now != nil {
                OutlineButton(title: "Remove the rehearsal", colour: Theme.danger, id: "rehearsal-remove") { askRemove = true }.padding(.top, 6)
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            start = now?.pick.start ?? ""
            chosen = now == nil || now?.missed == true ? best?.day : now?.day
        }
        .confirmationDialog("Remove the rehearsal?", isPresented: $askRemove, titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                shelf.remove(for: RehearsalKeys.pick(race.day))
                for p in RehearsalPart.allCases { shelf.remove(for: RehearsalKeys.answer(race.day, p)) }
                dismiss()
            }
            Button("Keep it", role: .cancel) {}
        } message: { Text("What you said about each part goes too. Your plan is not changed.") }
    }

    private var raceStart: String? { shelf.value(String.self, for: RaceWeekKeys.start(race.day)) }

    private func row(_ c: RehearsalRules.Candidate, best: Bool) -> some View {
        let on = c.day == chosen
        return Button { chosen = c.day } label: {
            HStack(spacing: 8) { VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline) {
                    Text(Dates.short(c.day) + " " + year(c.day)).font(.body.weight(.semibold))
                    Spacer(minLength: 8)
                    if best { Text("Suits best").font(.footnote).foregroundStyle(.secondary) }
                }
                Text(c.words.bikeWords).font(.subheadline).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Text((c.isSimulation && !c.words.lowercased().contains("sim") ? "Race simulation \u{00B7} " : "") + RehearsalRules.distanceWords(c.daysToRace)).font(.footnote).foregroundStyle(.secondary)
            }
                Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(Theme.plan).opacity(on ? 1 : 0).accessibilityHidden(true)
            }
            .foregroundStyle(Color.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("rehearsal-day-" + c.day)
    }

    private func save(_ list: [RehearsalRules.Candidate], _ now: RehearsalNow?) {
        guard let c = list.first(where: { $0.day == chosen }) else { return }
        let time = start.trimmingCharacters(in: .whitespaces)
        // The same day keeps its answers; another day is a new rehearsal, and what he said before shows there as "Last time".
        var pick = Rehearsal(day: c.day, key: c.key, title: c.title, start: time)
        if let now, now.day == c.day { pick.id = now.pick.id }
        shelf.set(pick, for: RehearsalKeys.pick(race.day))
    }
}

struct RehearsalPage: View {
    @EnvironmentObject var store: Store
    var onRacePage = false
    @ObservedObject private var shelf = ShelfStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var choosing = false
    @State private var racePage = false

    var body: some View {
        Group {
            if let now = RehearsalNow.current(store) { content(now) } else { Color.clear.onAppear { dismiss() } }
        }
        .navigationTitle("Dress rehearsal")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // From the race page it is a page further in: Back is there already.
            if !onRacePage {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("rehearsal-done")
                }
            }
        }
        .tint(Theme.plan)
    }

    private func content(_ now: RehearsalNow) -> some View {
        let pacing = shelf.value(RacePacing.self, for: RaceKeys.pacing(now.race.day)) ?? RacePacing()
        let fuel = shelf.value(RaceFuel.self, for: RaceKeys.fuel(now.race.day)) ?? RaceFuel()
        let kit = shelf.value(RaceChecklist.self, for: RaceKeys.checklist(now.race.day)) ?? .starting
        var asks = false
        if case .ahead = now.phase {} else { asks = !now.missed }
        return List {
            Section {
                HStack(spacing: 12) {
                    RaceTile(icon: "calendar.badge.checkmark", colour: RehearsalLook.fill, side: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(now.title).font(.headline)
                        Text(Dates.short(now.day) + " " + year(now.day)).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    Text(now.missed ? "Missed" : RehearsalRules.phaseWords(now.phase)).font(.headline).multilineTextAlignment(.trailing)
                }
                .raceRow(8)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("rehearsal-head")
            }
            if !now.missed {
                if !asks || now.phase == .today { morning(now) }
                if asks {
                    Section { } header: { Text("How did each part go?").textCase(nil).font(.headline).foregroundStyle(Color.primary) }
                }
                ForEach(RehearsalPart.allCases) { p in
                    part(p, now, lines: RehearsalRules.plan(p, pacing: pacing, fuel: fuel, kit: kit), asks: asks)
                }
            }
            Section {
                if !now.missed, !onRacePage {
                    Button("Open your race page") { racePage = true }.raceRow().accessibilityIdentifier("rehearsal-race-page")
                }
                Button(now.missed ? "Choose another day" : "Change the day") { choosing = true }.raceRow().accessibilityIdentifier("rehearsal-change-day")
            }
        }
        .raceList()
        .scrollDismissesKeyboard(.interactively)
        .accessibilityIdentifier("rehearsal-page")
        .sheet(isPresented: $choosing) { RehearsalPick(race: now.race).environmentObject(store) }
        .sheet(isPresented: $racePage) { NavigationStack { RacePage(inSheet: true) }.environmentObject(store) }
    }

    private func morning(_ now: RehearsalNow) -> some View {
        let raceStart = shelf.value(String.self, for: RaceWeekKeys.start(now.race.day)) ?? ""
        let start = now.pick.start.isEmpty ? raceStart : now.pick.start
        return Section {
            ForEach(RehearsalRules.morning(start: start)) { step in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(step.clock).foregroundStyle(.secondary).monospacedDigit()
                    Text(step.text)
                }
                .raceRow(4)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("rehearsal-morning-" + step.clock)
            }
        } header: { Text("The morning").textCase(nil) }
    }

    @ViewBuilder private func part(_ p: RehearsalPart, _ now: RehearsalNow, lines: [String], asks: Bool) -> some View {
        let saved = now.answers[p]
        let mine = saved?.rehearsal == now.pick.id ? saved : nil
        Section {
            VStack(alignment: .leading, spacing: 3) {
                if lines.isEmpty { Text("Not on your race page yet").foregroundStyle(.secondary) }
                ForEach(Array(lines.enumerated()), id: \.offset) { _, l in Text(l).fixedSize(horizontal: false, vertical: true) }
                if let saved, mine == nil, saved.verdict == .works || saved.change != nil {
                    let words = saved.change ?? ""
                    Text("Last time: " + (saved.verdict == .works ? RehearsalAnswer.Verdict.works : .change).word + (words.isEmpty ? "" : " \u{00B7} " + words))
                        .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("rehearsal-last-" + p.rawValue)
                }
            }
            .raceRow()
            if asks {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        ForEach(RehearsalAnswer.Verdict.allCases, id: \.self) { v in
                            ChoiceWord(word: v.word, chosen: mine?.verdict == v, id: "rehearsal-\(p.rawValue)-\(v.rawValue)") {
                                guard mine?.verdict != v else { return }
                                let key = RehearsalKeys.answer(now.race.day, p)
                                shelf.set(RehearsalRules.answer(v, in: now.pick.id, over: shelf.value(RehearsalAnswer.self, for: key)), for: key)
                            }
                            .accessibilityLabel(p.word + ": " + v.word)
                        }
                    }
                    if mine?.verdict == .change {
                        RehearsalNote(key: RehearsalKeys.answer(now.race.day, p), rehearsal: now.pick.id, saved: mine?.note ?? "", id: "rehearsal-note-" + p.rawValue)
                            .id(now.pick.id + p.rawValue)
                    }
                }
                .raceRow()
            }
        } header: { Text(p.word).textCase(nil).accessibilityIdentifier("rehearsal-part-" + p.rawValue) }
    }
}

/* What to change, in his words. Kept a moment after the last letter, and at once when the box or the app goes away. */
private struct RehearsalNote: View {
    @Environment(\.scenePhase) private var scene
    let key: String
    let rehearsal: String
    let saved: String
    let id: String
    @State private var text: String
    @FocusState private var typing: Bool

    init(key: String, rehearsal: String, saved: String, id: String) {
        self.key = key; self.rehearsal = rehearsal; self.saved = saved; self.id = id
        _text = State(initialValue: saved)
    }

    var body: some View {
        TextField("What will you change?", text: $text, axis: .vertical)
            .textFieldStyle(.plain).lineLimit(1...6).focused($typing)
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color(uiColor: .tertiarySystemFill))).overlay(FieldEdge(radius: 8))
            .accessibilityIdentifier(id)
            .task(id: text) {
                try? await Task.sleep(nanoseconds: 800_000_000)
                if !Task.isCancelled { keep() }
            }
            .onChange(of: typing) { _, on in if !on { keep() } }
            .onChange(of: scene) { _, s in if s != .active { keep() } }
            .onChange(of: saved) { old, new in if text == old { text = new } }   // written on another device
            .onDisappear { keep() }
    }

    private func keep() {
        let shelf = ShelfStore.shared
        // Only into this rehearsal's own answer: a removed one is never brought back, another day's never written over.
        // Kept too when he tapped another answer right after typing: the words are there if he goes back to Change.
        guard text != saved, var a = shelf.value(RehearsalAnswer.self, for: key), a.rehearsal == rehearsal, a.note != text else { return }
        a.note = text
        shelf.set(a, for: key)
    }
}

#if DEBUG
/*
 * Pictures and screen tests, with AMSWS_RACE_PAGE=1 (the race page) or without: AMSWS_REHEARSAL=pick (nothing chosen,
 * two invented days), ahead (chosen, in May), today (today's own session is the rehearsal), after (yesterday, part
 * answered). AMSWS_REHEARSAL_OPEN=1 opens the page from the card.
 */
@MainActor enum RehearsalDebug {
    private static var done = false

    static func days(_ race: RaceInfo) -> [RehearsalRules.Candidate] {
        [126, 63].map { n in
            RehearsalRules.Candidate(day: PlanView.addDays(race.day, -n), key: "invented-\(n)", title: "Race simulation", words: "Race simulation: 60 km bike \u{00B7} 10 km run",
                                     isSimulation: true, daysToRace: n)
        }
    }

    static func seed(_ store: Store) {
        guard !done, let how = ProcessInfo.processInfo.environment["AMSWS_REHEARSAL"], how != "pick", let race = RaceInfo.current(store) else { return }
        done = true
        let shelf = ShelfStore.shared
        let own = store.displayed.first { $0.dayKey == store.today && $0.discipline.id != "rest" }
        let day = how == "ahead" ? PlanView.addDays(race.day, -63) : how == "after" ? PlanView.addDays(store.today, -1) : store.today
        shelf.set(Rehearsal(id: "invented", day: day, key: how == "today" ? own?.key ?? "" : "", title: how == "today" ? own?.title ?? "" : "Race simulation"),
                  for: RehearsalKeys.pick(race.day))
        guard how == "after" else { return }
        shelf.set(RehearsalAnswer(rehearsal: "invented", verdict: .works), for: RehearsalKeys.answer(race.day, .breakfast))
        shelf.set(RehearsalAnswer(rehearsal: "invented", verdict: .change, note: "Goggles leaked. Take the other pair."), for: RehearsalKeys.answer(race.day, .kit))
        shelf.set(RehearsalAnswer(rehearsal: "invented", verdict: .change, note: "One gel every 25 min, not 20", done: true), for: RehearsalKeys.answer(race.day, .fuel))
    }
}
#endif
