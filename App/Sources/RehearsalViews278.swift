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
    static let hue = BodyHue.resting
    static let fill = Color(hex: 0xA21CAF)
    static let ground = Color.dynamic(light: 0xFDF4FE, dark: 0x240E29)

    static func hue(_ p: RehearsalPart) -> BodyHue {
        switch p {
        case .breakfast: return .stress
        case .kit: return .sleep
        case .swim: return BodyHue(accent: Theme.sportInk("swim"), tile: Theme.sport("swim").opacity(0.13))
        case .changeovers: return .load
        case .bike: return BodyHue(accent: Theme.sportInk("bike"), tile: Theme.sport("bike").opacity(0.13))
        case .fuel: return .workouts
        case .run: return BodyHue(accent: Theme.sportInk("run"), tile: Theme.sport("run").opacity(0.13))
        }
    }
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

/* The filled card: on the race page, on the session's page, and on Today the day before, the day itself and after. */
struct RehearsalCard: View {
    @EnvironmentObject var store: Store
    let now: RehearsalNow
    /* On the race page itself the page offers no way to the race page again. */
    var onRacePage = false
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
        .sheet(isPresented: $open) { NavigationStack { RehearsalPage(onRacePage: onRacePage) }.environmentObject(store)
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

/* On the race page: choose the day, the card, and what to change before the race. */
struct RehearsalSection: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared
    @State private var choosing = false
    @State private var open = false

    var body: some View {
        if let race = RaceInfo.current(store) {
            let now = RehearsalNow.current(store)
            let changes = RehearsalRules.changes(RehearsalNow.answers(race.day))
            if now != nil || !changes.isEmpty || race.day > store.today {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Dress rehearsal").font(.headline).foregroundStyle(RaceLook.ink).padding(.top, 6)
                        .accessibilityAddTraits(.isHeader)
                    if let now {
                        RehearsalCard(now: now, onRacePage: true, open: $open)
                    } else if race.day > store.today {
                        if RehearsalPick.candidates(store, race: race).isEmpty {
                            Text("Your plan has no long day left at least two weeks before your race.")
                                .font(.subheadline).foregroundStyle(Theme.secondary).accessibilityIdentifier("rehearsal-none")
                        } else {
                            Text("One day of your plan, done like race day: same start, breakfast, kit, food and pace.")
                                .font(.subheadline).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
                            FullButton(title: "Choose the day", colour: Theme.plan, id: "rehearsal-choose") { choosing = true }
                        }
                    }
                    if !changes.isEmpty { changeList(changes, race: race) }
                }
                .sheet(isPresented: $choosing) { RehearsalPick(race: race).environmentObject(store) }
                #if DEBUG
                .task { if ProcessInfo.processInfo.environment["AMSWS_REHEARSAL_PICK"] != nil { choosing = true } }
                #endif
            }
        }
    }

    private func changeList(_ list: [(part: RehearsalPart, answer: RehearsalAnswer)], race: RaceInfo) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("CHANGE BEFORE THE RACE").font(.caption.weight(.bold)).tracking(0.6).foregroundStyle(RehearsalLook.hue.accent)
            ForEach(list, id: \.part) { p, a in
                Button {
                    var b = a; b.done.toggle()
                    shelf.set(b, for: RehearsalKeys.answer(race.day, p))
                } label: {
                    HStack(alignment: .top, spacing: 10) {
                        ZStack {
                            Circle().stroke(Theme.secondary.opacity(0.7), lineWidth: 1.5).opacity(a.done ? 0 : 1)
                            Circle().fill(Theme.mainButton).opacity(a.done ? 1 : 0)
                            if a.done { Glyph(name: "icon-check", size: 13).foregroundStyle(.white) }
                        }
                        .frame(width: 22, height: 22)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(p.word).font(.body.weight(.semibold)).foregroundStyle(Theme.text)
                            if let words = a.change, !words.isEmpty { Text(words).font(.subheadline).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true) }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityValue(a.done ? "done" : "not done")
                .accessibilityIdentifier("rehearsal-change-" + p.rawValue)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(RehearsalLook.hue.tile))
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
        SaveFrame(title: "Dress rehearsal", idPrefix: "rehearsal-pick", ground: RehearsalLook.ground,
                  canSave: startOK && list.contains { $0.day == chosen }, save: { save(list, now) }) {
            labelled("Which day", ink: RehearsalLook.hue.accent) {
                if list.isEmpty {
                    Text("Your plan has no long day left at least two weeks before your race.").font(.subheadline).foregroundStyle(Theme.secondary)
                }
                ForEach(list) { c in row(c, best: c.day == best?.day) }
            }
            labelled("Start time", ink: RehearsalLook.hue.accent) {
                textBox(raceStart ?? RaceWeek.defaultStart, $start, id: "rehearsal-start", keyboard: .numbersAndPunctuation)
                if !startOK { Text("Type the time as 07:30.").font(.caption).foregroundStyle(Theme.secondary) }
                else if let raceStart { Text("Empty means as your race, \(raceStart).").font(.caption).foregroundStyle(Theme.secondary) }
            }
            Text("Your plan is not changed.").font(.caption).foregroundStyle(Theme.secondary)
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
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(Dates.short(c.day) + " " + year(c.day)).font(.headline)
                    Spacer(minLength: 8)
                    if best { Text("Suits best").font(.caption.weight(.bold)) }
                }
                Text(c.words.bikeWords).font(.subheadline).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Text((c.isSimulation && !c.words.lowercased().contains("sim") ? "Race simulation \u{00B7} " : "") + RehearsalRules.distanceWords(c.daysToRace)).font(.caption)
            }
            .foregroundStyle(on ? .white : Theme.text)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? RehearsalLook.fill : RehearsalLook.hue.tile))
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
        .background(RehearsalLook.ground.ignoresSafeArea())
        .navigationTitle("Dress rehearsal")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("rehearsal-done")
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
        return ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                HeadCard(label: "Dress rehearsal", title: now.missed ? "Marked missed" : RehearsalRules.phaseWords(now.phase),
                         line: now.title + " \u{00B7} " + Dates.short(now.day) + " " + year(now.day), colour: RehearsalLook.fill)
                    .accessibilityIdentifier("rehearsal-head")
                if !now.missed {
                    if !asks || now.phase == .today { morning(now) }
                    if asks {
                        Text("How did each part go?").font(.headline).foregroundStyle(RehearsalLook.hue.accent).accessibilityAddTraits(.isHeader)
                    }
                    ForEach(RehearsalPart.allCases) { p in
                        part(p, now, lines: RehearsalRules.plan(p, pacing: pacing, fuel: fuel, kit: kit), asks: asks)
                    }
                }
                HStack(spacing: 8) {
                    if now.missed {
                        FullButton(title: "Choose another day", colour: Theme.plan, id: "rehearsal-change-day") { choosing = true }
                    } else if !onRacePage {
                        FullButton(title: "Open your race page", colour: Theme.plan, id: "rehearsal-race-page") { racePage = true }
                    }
                    if !now.missed { OutlineButton(title: "Change the day", colour: Theme.plan, id: "rehearsal-change-day") { choosing = true } }
                }
                .padding(.top, 2)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .frame(maxWidth: 720).frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("rehearsal-page")
        .sheet(isPresented: $choosing) { RehearsalPick(race: now.race).environmentObject(store) }
        .sheet(isPresented: $racePage) { NavigationStack { RacePage(inSheet: true) }.environmentObject(store) }
    }

    private func morning(_ now: RehearsalNow) -> some View {
        let raceStart = shelf.value(String.self, for: RaceWeekKeys.start(now.race.day)) ?? ""
        let start = now.pick.start.isEmpty ? raceStart : now.pick.start
        let hue = BodyHue.gym
        return VStack(alignment: .leading, spacing: 4) {
            Text("THE MORNING").font(.caption.weight(.bold)).tracking(0.6).foregroundStyle(hue.accent)
            ForEach(RehearsalRules.morning(start: start)) { step in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(step.clock).font(.body.weight(.bold)).foregroundStyle(Theme.text).frame(minWidth: 52, alignment: .leading)
                    Text(step.text).font(.body).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("rehearsal-morning-" + step.clock)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(hue.tile))
    }

    @ViewBuilder private func part(_ p: RehearsalPart, _ now: RehearsalNow, lines: [String], asks: Bool) -> some View {
        let hue = RehearsalLook.hue(p)
        let saved = now.answers[p]
        let mine = saved?.rehearsal == now.pick.id ? saved : nil
        VStack(alignment: .leading, spacing: 4) {
            Text(p.word.uppercased()).font(.caption.weight(.bold)).tracking(0.6).foregroundStyle(hue.accent)
            if lines.isEmpty {
                Text("Not on your race page yet").font(.subheadline).foregroundStyle(Theme.secondary)
            }
            ForEach(Array(lines.enumerated()), id: \.offset) { _, l in
                Text(l).font(.body).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
            }
            if let saved, mine == nil, saved.verdict == .works || saved.change != nil {
                let words = saved.change ?? ""
                Text("Last time: " + (saved.verdict == .works ? RehearsalAnswer.Verdict.works : .change).word + (words.isEmpty ? "" : " \u{00B7} " + words))
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("rehearsal-last-" + p.rawValue)
            }
            if asks {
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
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(hue.tile))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("rehearsal-part-" + p.rawValue)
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
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.neutralSurface))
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
