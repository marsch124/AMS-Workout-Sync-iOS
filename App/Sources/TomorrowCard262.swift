import SwiftUI
import WorkoutCore

/*
 * 2.62 (his ask, 26 Dec 2026: "I need the tomorrow panels to be a bit different … give it a shot"): Tomorrow
 * as a card like This week, on its own pale blue ground — the heading with the day beside it, then one row per
 * session on the page's card colour: the sport's mark, its name, the title, and at the right how long and how hard.
 * A tap on a row opens the session. Nothing to unfold any more: before (2.51) it was one line,
 * "Tomorrow  Run 45m", that opened into full cards. Beside the heading: when he will train (TomorrowWhenRow253).
 */
struct TomorrowCard262: View {
    let tomorrow: [Workout]
    let mapping: Mapping
    @ObservedObject private var photos = PhotoStore.shared   // 2.58: a photo dropped here shows at once
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @ObservedObject private var shelf = ShelfStore.shared

    var body: some View {
        let training = tomorrow.filter { $0.discipline.id != "rest" }
        let day = tomorrow.first?.dayKey ?? ""
        let sick = keeper.sickDaysAhead.contains(day)
        let asked = !sick && !training.isEmpty && !SickNow.resting(keeper)
        let part = asked ? TomorrowWhenRow253.debugPart ?? TomorrowWhenStore253.plan(shelf).part(on: day) : nil
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { heading(day, part: part, dated: true); Spacer(minLength: 4); when(sick) }
                HStack(spacing: 8) { heading(day, part: part, dated: false); Spacer(minLength: 4); when(sick) }
                VStack(alignment: .leading, spacing: 4) { heading(day, part: part, dated: false, lines: 2); when(sick) }
            }
            if asked, TomorrowWhenStore253.locked(shelf) {
                Text("A newer version of the app keeps when you train. Update the app on this \(Device.word) to change it here.")
                    .font(.footnote).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("tomorrow-when-newer")
            }
            // 2.56: a sick day he has set is said in words; its sessions stay below, grey, as on any break.
            if sick {
                Text(Sick256.tomorrowWords).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("tomorrow-sick")
            }
            if training.isEmpty {
                HStack(spacing: 10) {
                    SportBadge(discipline: Disciplines.rest, size: 34)
                    Text(TomorrowWords251.summary([], restTitle: (tomorrow.first?.title ?? "").bikeWords))
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .modifier(TomorrowTile262())
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("tomorrow-rest")
            } else {
                ForEach(training) { w in
                    NavigationLink(value: w.key) {
                        TomorrowRow262(workout: w, mapping: mapping, shots: photos.photos(for: PhotoOwner(w)).prefix(2).map(\.id))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("today-session-\(w.dayKey)-\(w.discipline.id)")
                    .takesPhotos(for: w, corner: 10)   // 2.58
                }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.tomorrow))
    }

    /* "Tomorrow", or once he chose "Tomorrow morning"; the date goes first where there is no room. */
    private func heading(_ day: String, part: DayPart253?, dated: Bool, lines: Int = 1) -> some View {
        ZStack(alignment: .leading) {
            // Room for the longest heading from the start, so a tap never sends the icons to another row.
            if lines == 1 { Text("Tomorrow morning").font(.headline).hidden() }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(part.map { "Tomorrow " + $0.word.lowercased() } ?? "Tomorrow").font(.headline).foregroundStyle(Theme.text)
                if dated { Text(Dates.short(day)).font(.subheadline).foregroundStyle(Theme.secondary) }
            }
        }
        .lineLimit(lines)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, 4)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("tomorrow-line")
    }

    @ViewBuilder private func when(_ sick: Bool) -> some View {
        if !sick { TomorrowWhenRow253(tomorrow: tomorrow) }   // 2.53 (E4), icons since 2.63
    }
}

private struct TomorrowTile262: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 8).padding(.vertical, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.surface))
            .contentShape(Rectangle())
    }
}

private struct TomorrowRow262: View {
    @EnvironmentObject var store: Store
    @Environment(\.dynamicTypeSize) private var typeSize
    let workout: Workout
    let mapping: Mapping
    let shots: [String]

    var body: some View {
        let look = workout.look(store)
        // Done already (the day before): what he did, as on Today's own card.
        let facts = look == .done
            ? CardWords256.done(seconds: Stats.actualSeconds(workout, mapping),
                                distance: workout.results["actualDistance"].map { $0.text + " " + mapping.units.distance },
                                pulse: Stats.actualsOf(workout, mapping).hr)
            : CardWords256.facts(day: nil, seconds: Plan.plannedSeconds(workout, mapping), intensity: workout.planned.intensity)
        HStack(spacing: 10) {
            SportBadge(discipline: workout.discipline, size: 34).opacity(look == .onBreak ? 0.5 : 1)
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(workout.discipline.label.uppercased())
                        .font(.caption.weight(.bold)).tracking(0.6).foregroundStyle(Theme.sportInk(workout.discipline.id))
                        .lineLimit(1).fixedSize()
                    Spacer(minLength: 0)
                    if !under, let facts { factsText(facts) }
                }
                Text(CardWords256.title(workout.title.bikeWords, sport: workout.discipline.label))
                    .font(.subheadline.weight(.semibold)).foregroundStyle(look == .onBreak ? Theme.secondary : Theme.text)
                    .multilineTextAlignment(.leading).lineLimit(2)
                if under, let facts { factsText(facts) }
                if look == .onBreak { Pill(text: BreakDays253.word(), tint: Theme.missed) }
                if look == .missed { Pill(text: "Missed", tint: Theme.missed) }
                if let label = workout.waitingLabel { Pill(text: label, tint: Theme.secondary) }
                AwayChip(workout: workout)
                SourcePill(workout: workout)
            }
            if !shots.isEmpty { HStack(spacing: 4) { ForEach(shots, id: \.self) { MicroThumb(id: $0) } } }
            if look == .done { DoneTick() }
            else { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.plan).accessibilityHidden(true) }
        }
        .modifier(TomorrowTile262())
    }

    private func factsText(_ words: String) -> some View {
        Text(words).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
            .lineLimit(under ? 2 : 1).minimumScaleFactor(0.8)
    }
    /* The largest text: the facts go under the title, so neither is squeezed. */
    private var under: Bool { typeSize.isAccessibilitySize }
}
