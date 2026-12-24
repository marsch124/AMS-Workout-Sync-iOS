import SwiftUI
import WorkoutCore

/*
 * 2.53, on Today, right under "what he did today":
 *
 *   1. "Marked from Garmin: Thu run, 44m. · Undo" — one line for each session the watch marked today
 *      (three or more: one line "Marked from Garmin: 9 sessions." with "Look at them", which lists
 *      each one with its own Undo). The lines are read from the plan itself (the log's source
 *      "garmin:<id>" and the log's mark), so every device shows the same and nothing is kept twice.
 *      Undo is "Not done after all": the session is open again and Garmin never marks it a second time.
 *   2. "How hard was it?" — asked once for a session done today or yesterday that has no effort yet,
 *      five steps from Easy to All out, or Skip. One tap; kept as the plan's own effort figure.
 *
 * One hook in TodayView. Nothing to show: no view at all.
 */
struct Record253TodayArea: View {
    @EnvironmentObject var store: Store
    @AppStorage("effortAsk.skipped") private var skippedRaw = ""
    @State private var listing = false

    /* One session the watch marked today. */
    struct Marked: Identifiable {
        let id: String
        let workout: Workout?
        let name: String
        let detail: String
        let at: Date
    }

    private var sample: String? {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_GARMIN_MARKS"]
        #else
        return nil
        #endif
    }
    private var sampleAsk: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_EFFORT_ASK"] != nil
        #else
        return false
        #endif
    }

    /* Read from the plan: marked from Garmin, and that mark made today (by this device's clock) — not what he added to it later. */
    private var marked: [Marked] {
        #if DEBUG
        if let sample {
            // Invented, for pictures: AMSWS_GARMIN_MARKS=1 one line, =2 two lines, =9 (or "list") the summary line.
            let rows = [("Thu run", "44m \u{00B7} 8.1 km \u{00B7} pulse 141"), ("Thu swim", "31m \u{00B7} 1500 m \u{00B7} pulse 119"),
                        ("Wed bike", "1h 02m \u{00B7} 27.4 km \u{00B7} pulse 128"), ("Tue run", "38m \u{00B7} 6.9 km \u{00B7} pulse 139"),
                        ("Mon strength", "40m"), ("Sun bike", "2h 05m \u{00B7} 55 km \u{00B7} pulse 126"),
                        ("Sat run", "1h 12m \u{00B7} 12.6 km \u{00B7} pulse 144"), ("Fri swim", "42m \u{00B7} 2000 m"), ("Thu run", "35m \u{00B7} 6.2 km")]
            let n = sample == "list" ? rows.count : max(1, min(rows.count, Int(sample) ?? 1))
            return rows.prefix(n).enumerated().map { Marked(id: "sample-\($0.offset)", workout: nil, name: $0.element.0, detail: $0.element.1, at: Date()) }
        }
        #endif
        guard let book = store.book, let mapping = store.mapping else { return [] }
        let now = GarminMorning.dayKey(Date())
        return store.displayed.compactMap { w -> Marked? in
            guard w.logged, !w.missed, !GarminMark.ids(inSource: NeighbourRules.tickedFrom(w)).isEmpty,
                  let at = book.tickedAt(w.key), GarminMorning.dayKey(at) == now else { return nil }
            let a = Stats.actualsOf(w, mapping)
            var parts: [String] = []
            if let s = Stats.actualSeconds(w, mapping), s > 0 { parts.append(WeekPace.duration(s)) }
            if a.km > 0 {
                parts.append(w.discipline.id == "swim" ? "\(Int((a.km * 1000).rounded())) m" : jsNumberString((a.km * 10).rounded() / 10) + " km")
            }
            if a.hr > 0 { parts.append("pulse \(Int(a.hr.rounded()))") }
            return Marked(id: w.key, workout: w, name: TodayActions.name(day: w.dayKey, sport: w.discipline.label),
                          detail: parts.joined(separator: " \u{00B7} "), at: at)
        }.sorted { ($0.workout?.dayKey ?? "", $0.at) > ($1.workout?.dayKey ?? "", $1.at) }
    }

    private var skipped: Set<String> { Set(skippedRaw.split(separator: "\n").map(String.init)) }

    /* The session "How hard was it?" is asked about, by Core's rule. */
    private var asked: Workout? {
        guard store.canLog, let book = store.book, let mapping = store.mapping, mapping.columns["rpe"] != nil else { return nil }
        let today = store.today, yesterday = PlanView.addDays(today, -1)
        let done = store.displayed.filter { $0.logged && !$0.missed && $0.dayKey >= yesterday && $0.dayKey <= today }
        let list = done.map { w in
            LogPick.Asked(key: w.key, day: w.dayKey, sport: w.discipline.id, at: book.stamps["log:" + w.key],
                          hasEffort: Stats.actualsOf(w, mapping).rpe > 0)
        }
        guard let key = LogPick.effortAsk(list, skipped: skipped, today: today) else { return nil }
        return done.first { $0.key == key }
    }

    var body: some View {
        let marks = marked
        let ask = asked
        if !marks.isEmpty || ask != nil || sampleAsk {
            VStack(alignment: .leading, spacing: 6) {
                if marks.count >= 3 {
                    GarminMarkedLine(text: GarminMark.words(names: marks.map(\.name)), id: "garmin-marked-all") {
                        Button("Look at them") { listing = true }
                            .settingsButton(tint: Theme.plan)
                            .accessibilityIdentifier("garmin-marked-look")
                    }
                } else {
                    ForEach(Array(marks.enumerated()), id: \.element.id) { i, m in
                        GarminMarkedLine(text: GarminMark.words(names: [m.detail.isEmpty ? m.name : "\(m.name), \(m.detail)"]),
                                         id: "garmin-marked-\(i)") {
                            if m.workout != nil, store.canLog {
                                Button("Undo") { undo(m) }
                                    .settingsButton(tint: Theme.plan)
                                    .accessibilityIdentifier("garmin-marked-undo-\(i)")
                            }
                        }
                    }
                }
                if let ask, let mapping = store.mapping {
                    EffortAskCard(name: TodayActions.name(day: ask.dayKey, sport: ask.discipline.label),
                                  length: Stats.actualSeconds(ask, mapping).map { WeekPace.duration($0) },
                                  pick: { store.setEffort(ask, $0) },
                                  skip: { skip(ask.key) })
                } else if sampleAsk {
                    EffortAskCard(name: "Thu run", length: "44m", pick: { _ in }, skip: {})
                }
            }
            .sheet(isPresented: $listing) {
                GarminMarkedList(marks: marks, canUndo: store.canLog, undo: undo)
            }
            #if DEBUG
            .onAppear { if sample == "list" { listing = true } }
            #endif
        }
    }

    private func undo(_ m: Marked) {
        guard let w = m.workout.flatMap({ store.workout($0.key) }) else { return }
        store.notDone(w)
        // 2.53 review (10b): a session the lighter days had turned into rest, brought back because the
        // watch recorded it, goes back to rest when he says it was not done after all.
        let back = GarminMark.backID(w.key)
        if store.canUndo(back) { store.undoChange(back) }
    }

    private func skip(_ key: String) {
        // The newest 60 are enough: only today's and yesterday's sessions are ever asked about.
        var keys = skippedRaw.split(separator: "\n").map(String.init).filter { $0 != key }
        keys.append(key)
        skippedRaw = keys.suffix(60).joined(separator: "\n")
    }
}

/* One line in the look of "what he did today": the words, then its small button. */
private struct GarminMarkedLine<Trailing: View>: View {
    let text: String
    let id: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(text)
                .font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(id)
            trailing()
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
    }
}

/* "Look at them": every session the watch marked today, each with its own Undo. */
private struct GarminMarkedList: View {
    @Environment(\.dismiss) private var dismiss
    let marks: [Record253TodayArea.Marked]
    let canUndo: Bool
    let undo: (Record253TodayArea.Marked) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Your watch recorded these, so they are marked done. Undo puts one back to not done.")
                        .font(.footnote).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("garmin-marked-list-says")
                    if marks.isEmpty {
                        Text("Nothing is marked from Garmin today any more.")
                            .font(.subheadline).foregroundStyle(Theme.text)
                            .accessibilityIdentifier("garmin-marked-list-empty")
                    }
                    ForEach(Array(marks.enumerated()), id: \.element.id) { i, m in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(m.name).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                                if !m.detail.isEmpty { Text(m.detail).font(.footnote).foregroundStyle(Theme.secondary) }
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("garmin-marked-row-\(i)")
                            Spacer(minLength: 0)
                            if m.workout != nil, canUndo {
                                Button("Undo") { undo(m) }
                                    .settingsButton(tint: Theme.plan)
                                    .accessibilityIdentifier("garmin-marked-row-undo-\(i)")
                            }
                        }
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
                    }
                }
                .padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Marked from Garmin")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("garmin-marked-list-done")
                }
            }
        }
        .accessibilityIdentifier("garmin-marked-list")
    }
}

/* The five steps, used on Today's question and on the log form: the word and, beside it, the figure it is kept as. */
struct EffortSteps: View {
    /* The step that is lit, by its figure (2, 4, 6, 8, 10); nil when none. */
    var selected: Int?
    var idPrefix = "effort-step"
    let pick: (Int) -> Void

    var body: some View {
        HStack(spacing: 4) {
            ForEach(LogPick.effortSteps) { step in
                let on = selected == step.figure
                Button { pick(step.figure) } label: {
                    VStack(spacing: 0) {
                        Text(step.word).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                        Text("\(step.figure)").font(.footnote.monospacedDigit())
                    }
                    .foregroundStyle(on ? Color.white : Theme.today)
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(on ? Theme.mainButton : Color.clear))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Theme.today, lineWidth: 1.5))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("\(idPrefix)-\(step.figure)")
                .accessibilityLabel("\(step.word), \(step.figure) out of 10")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

/* "How hard was it?" on Today: one tap, or Skip. */
private struct EffortAskCard: View {
    let name: String
    let length: String?
    let pick: (Int) -> Void
    let skip: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("How hard was it?")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                    .accessibilityIdentifier("effort-ask-question")
                Text(length.map { "\(name) \u{00B7} \($0)" } ?? name)
                    .font(.subheadline).foregroundStyle(Theme.secondary)
                    .accessibilityIdentifier("effort-ask-session")
                Spacer(minLength: 0)
                Button("Skip", action: skip)
                    .settingsButton(tint: Theme.plan)
                    .accessibilityIdentifier("effort-ask-skip")
            }
            EffortSteps(selected: nil, idPrefix: "effort-ask-step", pick: pick)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("effort-ask")
    }
}
