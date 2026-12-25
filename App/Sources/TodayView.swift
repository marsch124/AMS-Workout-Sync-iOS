import SwiftUI
import WorkoutCore

/* A day to add an extra for, so .sheet(item:) builds the form from it. */
struct ExtraDay: Identifiable, Equatable {
    let key: String
    var id: String { key }
}

struct TodayView: View {
    @Binding var path: NavigationPath
    /* Where the Dropbox button goes: the Settings tab. */
    var goToSettings: () -> Void = {}
    @EnvironmentObject var store: Store
    /* The extra form and the day it is for, in one piece of state: two would
       let the sheet be built with today's day and yesterday's flag. */
    @State private var addingExtra: ExtraDay?
    @State private var openExtra: ExtraSummary?
    /* How he felt each morning, kept on the phone. */
    @ObservedObject private var diary = Diary.shared
    @ObservedObject private var neighbours = Neighbours.shared
    /* A face was just tapped, or the saved words: the card is whole, with "Anything to add?". */
    @State private var changingFeel = TodayView.feelNoteSwitch
    /* 2.50.1: at the largest text sizes Done keeps its own row under the card (reviewer). */
    @Environment(\.dynamicTypeSize) private var typeSize
    /* The "Not well?" plate and its pages, opened by the Unwell face (2.35). */
    @State private var notWell: NotWellPill.Page?
    /* 2.44: the illness status at the top; The way back opens under it. */
    @ObservedObject private var keeper = SuggestionKeeper.shared
    #if DEBUG
    @State private var wayBackOpen = ProcessInfo.processInfo.environment["AMSWS_LADDER_OPEN"] != nil
    #else
    @State private var wayBackOpen = false
    #endif
    @State private var heldOpen = false

    /* DEBUG only: AMSWS_FEEL_NOTE=1 opens the card in its comment step (see Diary). */
    private static var feelNoteSwitch: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_FEEL_NOTE"] != nil
        #else
        return false
        #endif
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                if let view = store.view, !store.cloud.showingArrival {
                    content(view)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 32)
                } else if !Device.isPhone || store.cloud.showingArrival {
                    // The iPad and the Mac take the plan from iCloud: no Excel, no Dropbox, nothing to choose.
                    WaitingForPlanView()
                } else {
                    EmptyWorkbook()
                }
            }
            .background(Theme.bg.ignoresSafeArea())
            .refreshable { store.refresh() }
            .task { neighbours.cameToFront(today: store.today); neighbours.tickFromNeighbours(store: store); await GarminStrengthTick.run(store: store) }
            .navigationDestination(for: String.self) { key in SessionView(key: key) }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $addingExtra) { day in ExtraFormView(day: day.key).environmentObject(store) }
            .sheet(item: $openExtra) { x in ExtraDetailView(extra: x).environmentObject(store) }
            #if DEBUG
            .onAppear {
                DebugScrollOffset.applyFromEnvironment()
                // AMSWS_EXTRAFORM=1 opens the form on today; a day key opens it on that day.
                if let flag = ProcessInfo.processInfo.environment["AMSWS_EXTRAFORM"] {
                    addingExtra = ExtraDay(key: parseDayKey(flag) != nil ? flag : store.today)
                }
            }
            #endif
        }
    }

    @ViewBuilder
    private func content(_ view: PlanView) -> some View {
        let today = store.today
        let sessions = view.forDay(today)
        // 2.48: sessions on the rest days of an illness are skipped, never "behind".
        let restDays = IllnessNow.restDays(keeper)
        let late = view.outstanding(before: today).filter { $0.dayKey >= PlanView.addDays(today, -7) }
        let behind = late.filter { !restDays.contains($0.dayKey) }
        let rested = late.count - behind.count
        let tomorrow = view.forDay(PlanView.addDays(today, 1))

        let ill = IllnessNow.status(keeper)?.0
        let resting = ill?.resting == true

        VStack(alignment: .leading, spacing: 14) {
            // Health first, by its own rules (2.44): the illness card or the way-back band, never folded.
            // 2.50.1: the area draws the title row too, so "Not well after all" sits beside the title, not on a row of its own.
            IllnessStatusArea(open: $wayBackOpen) { header(view, today) }
            PhaseLine253()   // 2.53 (E1, lane season): the phase and the kind of week; a tap opens Phases
            // 2.53 (his pick "A Welcome back card"): after four days or more with nothing recorded; also the tests offered again.
            if keeper.back.returned != nil || keeper.back.tests != nil || keeper.breakEndedNote != nil { WelcomeBackCard253() }
            AwayTodayLine()
            if !store.planLivesHere, let waited = store.waitedTooLong { WaitingWarning(text: waited) }

            // 2.50 (T1): today's session comes first, right under the title, each with its own Done.
            // 2.44: while resting, today's sessions wait folded ("on hold"), with the week and tomorrow hidden.
            if resting, !view.plan.isEmpty, sessions.contains(where: { $0.discipline.id != "rest" }) {
                let n = sessions.filter { $0.discipline.id != "rest" }.count
                Button { withAnimation(.easeInOut(duration: 0.15)) { heldOpen.toggle() } } label: {
                    HStack {
                        Text("Planned today, skipped while you rest \u{00B7} \(n) \(n == 1 ? "session" : "sessions")")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.secondary)
                        Spacer()
                        Text(heldOpen ? "Hide" : "Show").font(.footnote.weight(.semibold)).foregroundStyle(Theme.today)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Theme.secondary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("ill-on-hold")
            }

            TodayWhenLine253(sessions: sessions, mapping: view.mapping)   // 2.53 (E4, lane season): "This morning: run 48 min"
            if view.plan.isEmpty {
                // First run, no plan yet: no empty week drawing, one plain line saying where it comes from.
                Text("No plan yet — Settings › Your plan brings it in.")
                    .font(.subheadline).foregroundStyle(Theme.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 2)
                    .accessibilityIdentifier("today-no-plan")
            } else if resting && !heldOpen {
            } else if sessions.isEmpty {
                RestCard(text: "Nothing planned today")
            } else if sessions.allSatisfy({ $0.discipline.id == "rest" }) {
                RestCard(text: sessions[0].title)
            } else {
                ForEach(sessions) { w in
                    // The pictures themselves in the corner, as in the Sessions
                    // list — a camera and a number said nothing about the day
                    // ("just the symbol of a camera. Not cool", 2026-09-30).
                    let shots = Array(PhotoStore.shared.photos(for: PhotoOwner(w)).prefix(3))
                    // 2.50.1: Done sits in the card's own corner, beside the pills — no row of its own.
                    let doneInCard = shots.isEmpty && !resting && !typeSize.isAccessibilitySize && TodayDoneButton250.shows(store, w, view.mapping)
                    ZStack(alignment: .bottomTrailing) {
                        NavigationLink(value: w.key) {
                            SessionCard(workout: w, mapping: view.mapping, showsWhy: true,
                                        cornerRoom: doneInCard ? 150 : shots.isEmpty ? 0 : CGFloat(shots.count) * 36 + 4,
                                        cornerHeight: doneInCard ? 34 : 0)
                                .overlay(alignment: .topTrailing) {
                                    if ill?.easyOnly == true { EasyOnlyTag().padding(10) }
                                }
                        }
                        .accessibilityIdentifier("today-session-\(w.dayKey)-\(w.discipline.id)")
                        .buttonStyle(.plain)
                        if !shots.isEmpty {
                            HStack(spacing: 6) { ForEach(shots) { MicroThumb(id: $0.id) } }
                                .padding(14)
                                .allowsHitTesting(false)
                        }
                        if doneInCard { TodayDoneButton250(workout: w, mapping: view.mapping, inCard: true).padding(12) }
                    }
                    // 2.50 (T1): its own Done, the same one tap as on the session's page (under the card only when photos fill its corner).
                    if !resting && !doneInCard { TodayDoneButton250(workout: w, mapping: view.mapping) }
                    if let s = neighbours.strength(for: w, among: sessions) { NeighbourDoneLine(workout: w, state: s).padding(.top, -6) }
                }
            }

            let todaysExtras = view.extras(on: today)
            if !todaysExtras.isEmpty {
                SectionHeading(text: "Extra, outside the plan")
                ForEach(todaysExtras) { x in
                    let shots = Array(PhotoStore.shared.photos(for: PhotoOwner(extra: x)).prefix(3))
                    ZStack(alignment: .bottomTrailing) {
                        Button { openExtra = x } label: {
                            ExtraCard(extra: x, cornerRoom: shots.isEmpty ? 0 : CGFloat(shots.count) * 36 + 4)
                        }
                        .buttonStyle(.plain)
                        if !shots.isEmpty {
                            HStack(spacing: 6) { ForEach(shots) { MicroThumb(id: $0.id) } }
                                .padding(14)
                                .allowsHitTesting(false)
                        }
                    }
                }
            }
            // 2.49: what he did today, one line each, with Undo where one exists ("Marked done … · Undo").
            TodayActionsArea()
            Record253TodayArea()   // 2.53: "Marked from Garmin · Undo", then "How hard was it?" once
            WatchExtra254TodayArea()   // 2.54: a watch workout that is not in the plan, offered as an extra workout
            WeekRecapCard253()   // 2.53 (E3, lane season): "Your week", Sunday 17:00 to Monday night

            // 2.50 (T1): then the night's figures, the morning question, and the week.
            // The night's numbers on one line. His own answer is not said there any more (2.36):
            // the framed face in the card below says it. Another app's answer keeps its own line.
            let answer = diary.feel.answer(on: today)
            let feelFrom = neighbours.feelSource(today: today, answer: answer)
            // 2.51: one morning strip — the weather of today's first outdoor session, then the night's figures.
            MorningLine(today: today, feel: changingFeel || feelFrom == nil ? nil : answer,
                        feelFrom: changingFeel ? nil : feelFrom,
                        weather: resting ? nil : sessions.first(where: { OutdoorSession.isOutdoor(disciplineId: $0.discipline.id, text: $0.title + " " + $0.planned.description) }),
                        mapping: view.mapping,
                        unwell: store.planLivesHere ? { diary.setFeel(.unwell, on: today) } : nil)
            // The morning question stays all day (2.36): whole until it is answered and while a few
            // words are added, then one slim row of small faces. Nothing else on this screen reacts
            // to the answer. A face saves at once; the card then stays whole for "Anything to add?".
            let question = MorningQuestion.look(answered: answer != nil, answerFromNeighbour: feelFrom != nil,
                                                neighbourWaiting: neighbours.hasFeel(today: today),
                                                noting: changingFeel)
            if question != .hidden {
                FeelCard(current: answer, note: diary.feelNote(on: today) ?? "",
                         showsUnwell: store.planLivesHere,
                         slim: question == .slim,
                         pick: { f in
                             diary.setFeel(f, on: today)
                             withAnimation(.easeInOut(duration: 0.15)) { changingFeel = true }
                             // 2.53 (his pick "One button, one sheet"): the red face only records how he feels.
                             // Rest, illness and the doctor list are behind the ONE Not well button beside the title.
                         },
                         saveNote: { text in
                             diary.setFeelNote(text, on: today)
                             withAnimation(.easeInOut(duration: 0.15)) { changingFeel = false }
                         },
                         skip: { withAnimation(.easeInOut(duration: 0.15)) { changingFeel = false } },
                         editNote: { withAnimation(.easeInOut(duration: 0.15)) { changingFeel = true } })
            }

            if answer == .unwell, store.planLivesHere, ill == nil {
                Text(NotWellWords.faceOnlyRecords)
                    .font(.footnote).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 2).padding(.top, -6)
                    .accessibilityIdentifier("feel-unwell-line")
            }

            // 2.19, his ask: the Extra workout pill on its own line, right above the week
            // (2.50: the week so far is inside the one week card).
            // 2.50.1: the Extra workout pill sits in the week card's title row (still right at the week, his 2.19 place);
            // on its own line only when there is no week card.
            let weekShown = !view.plan.isEmpty && !resting
            if store.canLog && !weekShown {
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    extraButton
                }
                .padding(.bottom, -6)
            }
            // 2.50 (T4, T5): ONE week card; the sports of "Week so far" unfold inside it.
            if weekShown {
                if let s = ill, s.lighter, let words = IllnessNow.cardWords(keeper, step: s.step) {
                    /* 2.48: says whether the plan WAS made lighter — "lighter" is never claimed of an unchanged plan. */
                    Text(words)
                        .fixedSize(horizontal: false, vertical: true)
                        .font(.footnote.weight(.semibold)).foregroundStyle(Theme.today)
                        .padding(.horizontal, 2).padding(.bottom, -8)
                        .accessibilityIdentifier("ill-lighter-line")
                }
                WeekCard(view: view, today: today, extraButton: store.canLog ? AnyView(extraButton) : nil)
            }
            // 2.50 (T6): one note at a time. The most important one is open, the others wait behind "3 more notes".
            // 2.53 (his pick "One line with a button"): past sessions without a mark are no longer cards here.
            // They show under Sessions › Missed by themselves; Today says so in one quiet line.
            TodayNotes250 { }
            if !resting { PassedLine253(unmarked: behind.count) }
            // Takes no room; starts the Garmin read for the zones card (was inside TuningTodayCards).
            TuningReader(spacing: 14)
            if rested > 0, !resting {
                Text("\(rested) \(rested == 1 ? "session" : "sessions") fell in your rest days. \(rested == 1 ? "It is" : "They are") skipped, and gone for good.")
                    .font(.footnote).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 2)
                    .accessibilityIdentifier("ill-rested-line")
            }
            // Only tomorrow, as he asked: what to think about tonight, not the
            // week — and on its own pale blue ground, so the eye knows at once
            // that everything below the line is no longer today.
            if resting {
                Text("The week and tomorrow are hidden while you rest.")
                    .font(.footnote).foregroundStyle(Theme.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
            } else if !tomorrow.isEmpty {
                // 2.51: Tomorrow is one line on its pale blue ground; a tap unfolds the cards in place.
                TomorrowLine251(tomorrow: tomorrow, mapping: view.mapping)
            }
            // 2.35, his ask: no second question at the foot. "Not well?" is the Unwell face of the
            // morning question at the top (before, a small grey pill here, the last thing on the page).
        }
        .notWellSheet($notWell)
    }

    /*
     * What the night left behind, before the day's training rather than after
     * it: last night's sleep, this morning's resting heart rate and HRV, each
     * beside his own fortnight's normal.
     *
     * Three plain numbers and no invented score. A resting heart rate means
     * nothing against anybody else's, and a single morning means little
     * against a single other morning — the fortnight is what gives them
     * something to be measured against.
     */
    private struct MorningLine: View {
        @ObservedObject private var health = HealthImport.shared
        @ObservedObject private var garmin = GarminReader.shared
        /* 2.51: whether the strip's weather rows have words yet (reviewer: no gap while they load or are off). */
        @ObservedObject private var weatherModel = TodayWeatherModel.shared
        @AppStorage(WeatherSwitch.key) private var weatherOn = true
        let today: String
        /* This morning's answer, only when another app gave it (his own stands framed in the card). */
        var feel: Feel? = nil
        /* "Magic Morning" when that app gave the answer: then it has a line of its own. */
        var feelFrom: String? = nil
        /* 2.51: today's first outdoor session: its weather is the strip's first line. */
        var weather: Workout? = nil
        var mapping: Mapping? = nil
        /* Another app gave today's answer, so the faces are not shown: Unwell stays one tap away, here. */
        var unwell: (() -> Void)? = nil
        var body: some View {
            // On the iPad and the Mac the numbers may be the iPhone's: then they say so, and when.
            let shown = health.shownMorning(today: today)
            // Garmin's numbers take the place of Health's for the same thing: never two numbers side by side.
            let m = garmin.withoutDuplicates(of: shown.morning)
            let healthLine = !m.isEmpty
            let wantsWeather = weather != nil && weatherOn
            let weatherReady = wantsWeather && weatherModel.snapshot?.day == today
            if healthLine || garmin.shown != nil || feelFrom != nil || weatherReady {
                VStack(alignment: .leading, spacing: 2) {
                if weatherReady, let weather, let mapping { TodayWeatherLine(workout: weather, mapping: mapping, inStrip: true) }
                if healthLine {
                // One row, not three stacked readings: the figure, and beside it
                // in brackets how far it sits from his own fortnight — always,
                // so a missing trend never looks like a fault (his ask, 28
                // October 2026). Green the good way, red the other, grey as usual.
                line(m)
                    .font(.footnote)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 2)
                    .accessibilityElement(children: .ignore)
                    .accessibilityIdentifier("morning-line")
                    .accessibilityLabel(spoken(m))
                    .opacity(shown.stale ? 0.6 : 1)
                    if let from = shown.from, !m.isEmpty {
                        Text(from).font(.caption2).foregroundStyle(Theme.secondary)
                            .padding(.horizontal, 2)
                            .accessibilityIdentifier("morning-from-iphone")
                    }
                }
                // An answer given in another app: "Feeling good — from Magic Morning", a line of its own.
                if let feel, let source = feelFrom {
                    (name("Feeling ") + value(feel == .ok ? "OK" : feel.word.lowercased()) + name(" — from " + source))
                        .font(.footnote)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 2)
                                                .accessibilityElement(children: .ignore)
                        .accessibilityIdentifier("feel-from-neighbour")
                        .accessibilityLabel(feel.spoken + " — from " + source)
                    // Not his answer to change here: the app that wrote it is the one to change it.
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("Answered in " + source + " — change it there.")
                            .font(.caption).foregroundStyle(Theme.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("feel-from-neighbour-note")
                        if let unwell {
                            Button(NotWellWords.door) { unwell() }
                                .font(.caption)
                                .buttonStyle(.bordered).controlSize(.mini).tint(Theme.secondary)
                                .accessibilityIdentifier("feel-unwell-here")
                        }
                    }
                    .padding(.horizontal, 2)
                }
                GarminMorningRow(today: today, alone: !weatherReady && !healthLine && (feel == nil || feelFrom == nil))
                // 2.50: "Garmin not read since …" is one of Today's notes now (TodayNotes250).
                }
                .task { await health.readMorning() }
                .task { await garmin.readIfDue(today: today) }
                .task(id: wantsWeather) { if wantsWeather { await weatherModel.refresh(day: today) } }
            } else {
                // Nothing to show: no room taken either (the page spaces its rows 14 apart).
                Color.clear.frame(height: 0).padding(.top, -14).task { await health.readMorning() }
                    .task { await garmin.readIfDue(today: today) }
                    .task(id: wantsWeather) { if wantsWeather { await weatherModel.refresh(day: today) } }
            }
        }

        private func line(_ m: HealthImport.Morning) -> Text {
            var parts: [Text] = []
            if let s = m.sleepHours { parts.append(name("Slept ") + value(hours(s))) }
            if let r = m.restingHR {
                parts.append(name("Resting pulse ") + value("\(Int(r.rounded()))")
                             + delta(r, m.restingHRNormal, days: m.restingDays, lowerIsBetter: true))
            }
            if let v = m.hrv {
                parts.append(name("HRV ") + value("\(Int(v.rounded()))")
                             + delta(v, m.hrvNormal, days: m.hrvDays, lowerIsBetter: false))
            }
            guard var out = parts.first else { return Text("") }
            for part in parts.dropFirst() { out = out + Text("   ").foregroundStyle(Theme.secondary) + part }
            return out
        }

        private func name(_ s: String) -> Text { Text(s).foregroundStyle(Theme.secondary) }
        private func value(_ s: String) -> Text { Text(s).fontWeight(.bold).foregroundStyle(Theme.text) }

        private func hours(_ h: Double) -> String {
            // As every other length of time: "7h 24m", "45m" (a plain space: the row is one line).
            let total = Int((h * 60).rounded()), whole = total / 60, minutes = total % 60
            return whole == 0 ? "\(minutes)m" : "\(whole)h " + String(format: "%02dm", minutes)
        }

        /* How far from his own fortnight, in brackets — or how soon there will be one. */
        private func delta(_ value: Double, _ normal: Double?, days: Int, lowerIsBetter: Bool) -> Text {
            guard let normal, normal > 0 else { return Text(" (" + untilNormal(days) + ")").foregroundStyle(Theme.secondary) }
            let d = value - normal
            let whole = Int(abs(d).rounded())
            let figure = whole == 0 ? "±0" : (d > 0 ? "+" : "−") + "\(whole)"
            guard abs(d) >= max(1, normal * 0.04) else { return Text(" (\(figure))").foregroundStyle(Theme.secondary) }
            let good = lowerIsBetter ? d < 0 : d > 0
            return Text(" (\(figure))").foregroundStyle(good ? Theme.today : Theme.danger)
        }

        /* No normal yet: say when there will be one rather than leave a gap. */
        private func untilNormal(_ days: Int) -> String {
            let left = max(1, Fortnight.daysNeeded - days)
            return left == 1 ? "normal tomorrow" : "normal in \(left) days"
        }

        /* What VoiceOver says, and what a test can read: the words, in full. */
        private func spoken(_ m: HealthImport.Morning) -> String {
            var out: [String] = []
            if let s = m.sleepHours { out.append("Slept " + hours(s)) }
            if let r = m.restingHR {
                out.append("Resting pulse \(Int(r.rounded()))" + spokenDelta(r, m.restingHRNormal, days: m.restingDays))
            }
            if let v = m.hrv { out.append("HRV \(Int(v.rounded()))" + spokenDelta(v, m.hrvNormal, days: m.hrvDays)) }
            return out.joined(separator: ". ")
        }

        private func spokenDelta(_ value: Double, _ normal: Double?, days: Int) -> String {
            guard let normal, normal > 0 else { return ", " + untilNormal(days) }
            let d = value - normal
            guard abs(d) >= max(1, normal * 0.04) else { return ", as usual" }
            return ", \(Int(abs(d).rounded())) \(d > 0 ? "above" : "below") your normal"
        }
    }

    /* A small pill, the size of the week card's Key button: an extra is today's, not a plan. */
    private var extraButton: some View {
        Button { addingExtra = ExtraDay(key: store.today) } label: {
            HStack(spacing: 4) {
                Glyph(name: "icon-plus", size: 11)
                Text("Extra workout")
            }
        }
        .font(.caption.weight(.semibold))
        .buttonStyle(.bordered).controlSize(.small).tint(Theme.today)
        .accessibilityIdentifier("today-add-extra")
    }

    /* No date here: it is always today, and he would rather have the room (v1.0 (18)). */
    private func header(_ view: PlanView, _ today: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Today").font(.title3.weight(.bold)).foregroundStyle(Theme.today)   // 2.53 (E1, lane season): always "Today"; the phase is the line under it
            Spacer()
            if store.canLog && !store.planLivesHere { PlanChip(name: store.fileName, syncing: store.syncing, waiting: store.queue.count) }
            else if !store.planLivesHere && !Device.isPhone {
                // An iPad or Mac does not log into the workbook; it takes the plan from iCloud by itself.
                Text("The plan is on its way from iCloud").font(.caption).foregroundStyle(Theme.secondary)
                    .accessibilityIdentifier("today-plan-on-its-way")
            }
            else if !store.planLivesHere && !store.canLog { DropboxChip(action: goToSettings) }
            TodayTools253()   // 2.53 lane find: "Key" and, on the iPhone, the Settings gear (Find253Settings.swift)
        }
        .padding(.top, 12)
    }
}

/*
 * Logging that has waited a full day to reach Dropbox. Silent below that —
 * an ordinary send takes seconds, and a warning that appears on an ordinary
 * day is one you learn to ignore (web app v1.55.0).
 */
struct WaitingWarning: View {
    @EnvironmentObject var store: Store
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Logging has not reached Dropbox").font(.headline).foregroundStyle(Theme.text)
            Text(text).font(.subheadline).foregroundStyle(Theme.secondary)
            Button(store.syncing ? "Sending…" : "Send it now") { store.syncNow() }
                .font(.subheadline.weight(.semibold)).buttonStyle(.borderedProminent).controlSize(.small).tint(Theme.mainButton)
                .disabled(store.syncing)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.danger, lineWidth: 2))
    }
}

/*
 * Without Dropbox the app can look but not write, so Move, Missed and logging
 * are hidden. It used to say "Read only" in a pill — which looked like a
 * button and gave him nothing to press. It is a button now, and says what to
 * do: it takes him to Settings, where Dropbox is connected (his ask, 27
 * October 2026).
 */
struct DropboxChip: View {
    @EnvironmentObject var store: Store
    let action: () -> Void

    /* Connected but no plan chosen is a different errand from not connected. */
    private var words: String {
        Dropbox.shared.isConnected && store.dropboxPath == nil ? "Choose your plan" : "Connect Dropbox"
    }

    var body: some View {
        Button(action: action) {
            Text(words)
        }
        .font(.caption.weight(.semibold))
        .buttonStyle(.bordered).controlSize(.small).tint(Theme.today)
        .accessibilityIdentifier("today-connect-dropbox")
    }
}

/*
 * Says something only when there is something to say: that logging is on its
 * way, or that the app is pointed at a test copy rather than the plan. On the
 * real plan it shows nothing — "Writes to plan" sat there permanently and
 * read as a stuck message.
 */
struct PlanChip: View {
    let name: String
    let syncing: Bool
    let waiting: Int
    var body: some View {
        let isTest = name.lowercased().contains("test")
        if syncing || waiting > 0 || isTest {
            Text(syncing ? "Sending…" : (waiting > 0 ? "\(waiting) waiting" : "TEST COPY"))
                .font(.caption.weight(.bold))
                .foregroundStyle(isTest && !syncing && waiting == 0 ? Color.white : Theme.secondary)
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Capsule().fill(isTest && !syncing && waiting == 0 ? Color.orange : Color.clear))
                .overlay(Capsule().strokeBorder(isTest && !syncing && waiting == 0 ? Color.clear : Theme.border))
        }
    }
}

struct RestCard: View {
    let text: String
    var body: some View {
        HStack(spacing: 14) {
            SportBadge(discipline: Disciplines.rest)
            Text(text).font(.headline).foregroundStyle(Theme.secondary).lineLimit(2)
            Spacer()
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
    }
}

/*
 * The week drawn rather than described: a column a day, a bar a session.
 *
 * 2.50 (T4, T5): ONE week card with ONE figure. Under the name stands one line,
 * "1h 15m of 3h 40m · 5m less than planned" (WeekLine250, on WeekPace's rule);
 * the per cent and the small notch bar are gone. The sports of the old "Week
 * so far" card unfold inside this one behind "Show sports", together with the
 * two small lines that do not fit the one line ("1h planned today", "+1h extra").
 */
struct WeekCard: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var keeper = SuggestionKeeper.shared
    let view: PlanView
    let today: String
    /* 2.50.1: "+ Extra workout" at the right of the title row. */
    var extraButton: AnyView? = nil
    /* The Key button: the week explains its own drawing — a shape carries no label. */
    @State private var keyOpen = false
    /* Folded or not, kept on this device. */
    @AppStorage("today250.sportsOpen") private var sportsOpen = false

    /* DEBUG only: AMSWS_WEEK_SPORTS=1 shows the card unfolded, for a picture. */
    private var forcedOpen: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_WEEK_SPORTS"] != nil
        #else
        return false
        #endif
    }

    var body: some View {
        let days = view.week(of: today, today: today)
        // Extras count towards the day total, or a two-hour hike would draw
        // a bar taller than the column it sits in.
        let tallest = max(days.map { $0.plannedSeconds + $0.extraSeconds }.max() ?? 0, 1)
        let rested = IllnessNow.restDays(SuggestionKeeper.shared)
        let planned = days.reduce(0) { $0 + $1.plannedSeconds }
        // The time actually recorded, as Progress counts it — the planned length
        // only where a session was marked done without a time. It used to add up
        // the planned lengths, so a 47-minute swim counted as its planned 45 and a
        // fully done week read "6h 32m of 6h 32m" whatever the watch said.
        let done = days.flatMap(\.training).filter { $0.state == .done }
            .reduce(0.0) { $0 + (Stats.actualSeconds($1, view.mapping) ?? Plan.plannedSeconds($1, view.mapping) ?? 0) }
        // 2.49: a session planned for today is owed only once it is recorded (or from tomorrow); 2.48: rest days of an illness never.
        let pace = WeekPace.due(days.flatMap { d in
            d.training.map { WeekPace.Session(day: d.dayKey, seconds: Plan.plannedSeconds($0, view.mapping) ?? 0, settled: $0.state != .todo) }
        }, today: today, restDays: rested)
        // Extras that count as training: their own time, beside the plan's and never inside it (his ask, 2026-09-27).
        let extra = days.flatMap(\.extras).filter(\.isTraining).reduce(0.0) { $0 + $1.seconds }
        let sums = WeekSoFar.sums(plan: view.plan, extras: view.extras, mapping: view.mapping, today: today)
        let openToday = planned > 0 ? WeekPace.todayWords(openToday: pace.openToday) : nil
        let hasMore = !sums.isEmpty || openToday != nil || extra > 0
        let unfolded = hasMore && (sportsOpen || forcedOpen)

        VStack(alignment: .leading, spacing: 12) {
            // The figure stands right under its name.
            VStack(alignment: .leading, spacing: 1) {
                HStack {
                    Text("This week").font(.headline).foregroundStyle(Theme.text)
                    Button(keyOpen ? "Hide bar key" : "Bar key") { withAnimation(.easeInOut(duration: 0.15)) { keyOpen.toggle() } }
                        .font(.caption.weight(.semibold)).buttonStyle(.bordered).controlSize(.mini).tint(Theme.today)
                        .accessibilityIdentifier("week-key")
                    Spacer(minLength: 0)
                    if let extraButton { extraButton }
                }
                // 2.53: after a break and on a way back the week counts forward from today — never what was not done.
                Text(keeper.back.weekSessions.map { BackPlan253.weekLine(sessions: $0, seconds: keeper.back.weekSeconds) }
                     ?? WeekLine250.words(done: done, planned: planned, paceDelta: done - pace.due))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("week-line")
            }
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(days) { day in
                    VStack(spacing: 6) {
                        GeometryReader { geo in
                            VStack(spacing: 3) {
                                Spacer(minLength: 0)
                                if day.isRest && day.extras.isEmpty {
                                    RoundedRectangle(cornerRadius: 2).fill(Theme.sport("rest"))
                                        .frame(width: geo.size.width * 0.6, height: 3)
                                } else {
                                    ForEach(day.training) { w in
                                        let seconds = Plan.plannedSeconds(w, view.mapping) ?? 0
                                        let barHeight = max(9, geo.size.height * seconds / tallest - 3)
                                        LookFill(workout: w, store: store)   // 2.53 lane find: a past day without a mark is drawn Missed (Look253.swift)
                                            .frame(height: barHeight)
                                            .overlay(alignment: .topTrailing) {
                                                if w.state == .done { DoneMarkView(small: barHeight < 16).padding(2.5) }
                                            }
                                    }
                                    ForEach(day.extras) { x in
                                        let barHeight = max(9, geo.size.height * x.seconds / tallest - 3)
                                        DottedFill(colorId: Extras.activity(x.activity).colorId)
                                            .frame(height: barHeight)
                                            .overlay(alignment: .topTrailing) {
                                                DoneMarkView(small: barHeight < 16, washed: true).padding(2.5)
                                            }
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .frame(height: 96)
                        Text(String(Dates.weekday.string(from: day.date).prefix(1)))
                            .font(.caption.weight(day.isToday ? .heavy : .semibold))
                            .foregroundStyle(day.isToday ? Theme.today : Theme.secondary)
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(day.isToday ? Theme.today.opacity(0.18) : .clear))
                    }
                }
            }
            // 2.49: "behind" ends with what happens next.
            // 2.51: only from 30 minutes behind (before: from 5 minutes).
            if planned > 0, keeper.back.weekSessions == nil, WeekPace.showsNextLine(done: done, dueByToday: pace.due) {
                NextLine(text: TodayNext.weekBehind(today: today), id: "week-next")
            }
            if unfolded {
                VStack(alignment: .leading, spacing: 8) {
                    Divider()
                    if let openToday {
                        Text(openToday)
                            .font(.footnote.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Theme.secondary)
                            .accessibilityIdentifier("week-today-words")
                    }
                    if extra > 0 {
                        Text("+" + WeekPace.duration(extra) + " in extra workouts, outside the plan")
                            .font(.footnote.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Theme.extraHour)
                            .accessibilityIdentifier("week-extra-words")
                    }
                    if !sums.isEmpty { WeekSoFarStrip(sums: sums) }
                }
            }
            if hasMore {
                // A tap unfolds the sports, and the card says so: a chevron and a word.
                Button { withAnimation(.easeInOut(duration: 0.15)) { sportsOpen.toggle() } } label: {
                    HStack(spacing: 5) {
                        Image(systemName: unfolded ? "chevron.up" : "chevron.down").font(.footnote.weight(.semibold))
                        Text(WeekLine250.foldWord(open: unfolded)).font(.footnote.weight(.semibold))
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(Theme.today)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("week-sports-toggle")
            }
            if keyOpen { WeekKey(days: days) }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .contentShape(Rectangle())
        .onTapGesture { if hasMore { withAnimation(.easeInOut(duration: 0.15)) { sportsOpen.toggle() } } }
    }
}

/*
 * The key: what the shapes mean, then the colours. The five sports are always
 * listed, in training order, so the key is a key rather than a description of
 * this particular week; anything else the week holds is added after.
 */
struct WeekKey: View {
    let days: [PlanDay]

    var body: some View {
        let sports = Disciplines.five.map { ($0.id, $0.label) } + others
        VStack(alignment: .leading, spacing: 10) {
            if !days.isEmpty { Divider() }
            HStack(spacing: 14) {
                keyItem(StateFill(sport: "run", state: .done), "Done")
                keyItem(StateFill(sport: "run", state: .todo), "To do")
                keyItem(StateFill(sport: "run", state: .missed), "Missed")
            }
            HStack(spacing: 14) {
                keyItem(DottedFill(colorId: "walk"), "Extra, outside the plan")
                keyItem(RoundedRectangle(cornerRadius: 2).fill(Theme.sport("rest")).frame(height: 3).frame(maxHeight: .infinity), "Rest day")
            }
            // The one line under the name, which the card's shapes cannot say for themselves.
            Text("Under \u{201C}This week\u{201D}: the time done of the time planned, and whether that is less than planned so far, as planned, or more. A session planned for today counts only once you have marked it done, or from tomorrow.")
                .font(.caption).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
            // 2.51.1: the key says what the card really shows (before: "+1h extra (amber)").
            Text("Show sports unfolds the card; an amber line like \u{201C}+31m in extra workouts, outside the plan\u{201D} is the time of the extra workouts you added this week that count as training.")
                .font(.caption).foregroundStyle(Theme.extraHour).fixedSize(horizontal: false, vertical: true)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 6) {
                ForEach(sports, id: \.0) { id, label in
                    HStack(spacing: 6) {
                        Circle().fill(Theme.sport(id)).frame(width: 10, height: 10)
                        Text(label).font(.caption).foregroundStyle(Theme.secondary)
                    }
                }
            }
            // A row of its own: in a third of the width it folded into three short lines.
            HStack(spacing: 6) {
                Circle().fill(Theme.sport("rest")).frame(width: 10, height: 10)
                Text("Rest / not a plan sport").font(.caption).foregroundStyle(Theme.secondary)
            }
        }
    }

    private var others: [(String, String)] {
        var seen: [(String, String)] = []
        for w in days.flatMap(\.training) where Disciplines.order(w.discipline.id) == Disciplines.five.count {
            if !seen.contains(where: { $0.0 == w.discipline.id }) { seen.append((w.discipline.id, w.discipline.label)) }
        }
        return seen
    }

    private func keyItem<Shape: View>(_ shape: Shape, _ label: String) -> some View {
        HStack(spacing: 6) {
            shape.frame(width: 14, height: 18)
            Text(label).font(.caption).foregroundStyle(Theme.secondary)
        }
    }
}

struct EmptyWorkbook: View {
    @EnvironmentObject var store: Store
    @State private var picking = false

    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 80)
            Glyph(name: "icon-plan", size: 64).foregroundStyle(Theme.today)
            Text("Your training plan").font(.title2.weight(.bold)).foregroundStyle(Theme.text)
            if case .failed(let message) = store.phase {
                Text(message).font(.callout).foregroundStyle(Theme.danger).multilineTextAlignment(.center)
            } else if store.phase == .loading {
                ProgressView()
            }
            Button {
                picking = true
            } label: {
                Text("Choose the workbook")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.mainButton)
            Text("In Files, open Dropbox and pick your plan. This app only reads it.")
                .font(.footnote).foregroundStyle(Theme.secondary).multilineTextAlignment(.center)
        }
        .padding(24)
        .workbookPicker(isPresented: $picking)
    }
}


/*
 * The tick on a done bar in the week strip: the same green circle and white
 * tick as a done session card, in miniature (his pick, B, "a bit smaller").
 * A thin ring of the card's own colour keeps it apart from a green run bar.
 */
struct DoneMarkView: View {
    var small = false
    /*
     * An extra carries the same mark, quieter. Every extra is something you
     * did, so it belongs on one; but a bar outside the plan saying it as
     * loudly as the plan's own sessions would make the week read as though
     * the walk were part of it. His words: the same icon, "washed out a bit
     * colour-wise".
     */
    var washed = false

    var body: some View {
        let size: CGFloat = small ? 7 : 10
        ZStack {
            Circle().fill(washed ? Theme.today.opacity(0.6) : Theme.today)
            Glyph(name: "icon-check", size: size * 0.62).foregroundStyle(Color.white)
        }
        .frame(width: size, height: size)
        .padding(1.2)
        .background(Circle().fill(Theme.surface))
        .accessibilityHidden(true)
    }
}

/*
 * 2.51: Tomorrow in one line — "Tomorrow  Strength 30m · Run 45m" (or the rest day's name),
 * folded by default and remembered on this device; a tap shows the cards as before.
 */
struct TomorrowLine251: View {
    let tomorrow: [Workout]
    let mapping: Mapping
    @AppStorage("today251.tomorrowOpen") private var open = false

    private var forcedOpen: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_TOMORROW_OPEN"] != nil
        #else
        return false
        #endif
    }

    var body: some View {
        let shown = open || forcedOpen
        let training = tomorrow.filter { $0.discipline.id != "rest" }
        VStack(alignment: .leading, spacing: 12) {
            Button { withAnimation(.easeInOut(duration: 0.15)) { open.toggle() } } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("Tomorrow").font(.subheadline.weight(.bold)).foregroundStyle(Theme.text)
                    Text(TomorrowWords251.summary(training.map { (sport: $0.discipline.label, seconds: Plan.plannedSeconds($0, mapping)) },
                                                  restTitle: tomorrow.first?.title ?? ""))
                        .font(.subheadline).foregroundStyle(Theme.secondary)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    Image(systemName: shown ? "chevron.up" : "chevron.down")
                        .font(.footnote.weight(.semibold)).foregroundStyle(Theme.today)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("tomorrow-line")
            .accessibilityHint(shown ? "Hides tomorrow's sessions" : "Shows tomorrow's sessions")
            TomorrowWhenRow253(tomorrow: tomorrow, mapping: mapping)   // 2.53 (E4, lane season): "When? Morning · Midday · Evening"
            if shown {
                if training.isEmpty {
                    RestCard(text: tomorrow[0].title)
                } else {
                    ForEach(training) { w in
                        let shots = Array(PhotoStore.shared.photos(for: PhotoOwner(w)).prefix(3))
                        ZStack(alignment: .bottomTrailing) {
                            NavigationLink(value: w.key) {
                                SessionCard(workout: w, mapping: mapping,
                                            cornerRoom: shots.isEmpty ? 0 : CGFloat(shots.count) * 36 + 4)
                            }
                            .accessibilityIdentifier("today-session-\(w.dayKey)-\(w.discipline.id)")
                            .buttonStyle(.plain)
                            if !shots.isEmpty {
                                HStack(spacing: 6) { ForEach(shots) { MicroThumb(id: $0.id) } }
                                    .padding(14)
                                    .allowsHitTesting(false)
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.tomorrow))
    }
}
