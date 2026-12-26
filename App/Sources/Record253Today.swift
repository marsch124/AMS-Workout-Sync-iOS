import SwiftUI
import WorkoutCore

/*
 * 2.53, on Today: "How hard was it?" — asked once for a session done today or yesterday that has no
 * effort yet, five steps from Easy to All out, or Skip. One tap; kept as the plan's own effort figure.
 *
 * 2.62: "Marked from Garmin · Undo" left Today for the workout's own page (GarminMarkLine262, below).
 *
 * One hook in TodayView. Nothing to show: no view at all.
 */
struct Record253TodayArea: View {
    @EnvironmentObject var store: Store
    @AppStorage("effortAsk.skipped") private var skippedRaw = ""

    private var sampleAsk: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_EFFORT_ASK"] != nil
        #else
        return false
        #endif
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
        let ask = asked
        if ask != nil || sampleAsk {
            Group {
                if let ask, let mapping = store.mapping {
                    EffortAskCard(name: TodayActions.name(day: ask.dayKey, sport: ask.discipline.label),
                                  length: Stats.actualSeconds(ask, mapping).map { WeekPace.duration($0) },
                                  pick: { store.setEffort(ask, $0) },
                                  skip: { skip(ask.key) })
                } else if sampleAsk {
                    EffortAskCard(name: "Thu run", length: "44m", pick: { _ in }, skip: {})
                }
            }
        }
    }

    private func skip(_ key: String) {
        // The newest 60 are enough: only today's and yesterday's sessions are ever asked about.
        var keys = skippedRaw.split(separator: "\n").map(String.init).filter { $0 != key }
        keys.append(key)
        skippedRaw = keys.suffix(60).joined(separator: "\n")
    }
}

/*
 * 2.62 (his ask, 26 Dec 2026): "Marked from Garmin · Undo" on the workout's own page, for the day the mark was made
 * (by this device's clock); later More › Not done after all does the same. It was a line on Today, which only
 * repeated the card. Undo is Store.notDone: the session is open again and Garmin never marks it a second time.
 */
struct GarminMarkLine262: View {
    @EnvironmentObject var store: Store
    let workout: Workout

    static func shows(_ w: Workout, store: Store) -> Bool {
        guard w.logged, !w.missed, !GarminMark.ids(inSource: NeighbourRules.tickedFrom(w)).isEmpty,
              let at = store.book?.tickedAt(w.key) else { return false }
        return GarminMorning.dayKey(at) == GarminMorning.dayKey(Date())
    }

    var body: some View {
        if Self.shows(workout, store: store) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(GarminMark.line)
                    .font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("session-garmin-marked")
                if store.canLog {
                    Button("Undo") { if let w = store.workout(workout.key) { store.notDone(w) } }
                        .settingsButton(tint: Theme.plan)
                        .accessibilityIdentifier("session-garmin-undo")
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
        }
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
