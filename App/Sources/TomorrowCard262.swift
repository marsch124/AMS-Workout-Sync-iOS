import SwiftUI
import WorkoutCore

/*
 * 2.62 (his ask, 26 Dec 2026: "I need the tomorrow panels to be a bit different … give it a shot"): Tomorrow
 * as a card like This week, on its own pale blue ground — the heading with the day beside it, then one row per
 * session on the page's card colour: the sport's mark, its name, the title, and at the right how long and how hard.
 * A tap on a row opens the session. Nothing to unfold any more: before (2.51) it was one line,
 * "Tomorrow  Run 45m", that opened into full cards. Beside the heading: when he will train (TomorrowWhenRow253).
 * 2.72 (his ask, 27 Dec 2026: "Tomorrow has the same style as today"; his pick of three looks): a blue calendar
 * leaf with the day and date at the left, and one short row per session. No cards inside, no sport's name in words.
 */
struct TomorrowCard262: View {
    let tomorrow: [Workout]
    let mapping: Mapping
    @ObservedObject private var photos = PhotoStore.shared   // 2.58: a photo dropped here shows at once
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @ObservedObject private var shelf = ShelfStore.shared
    @Environment(\.dynamicTypeSize) private var typeSize

    /* From xxxLarge on the text needs the whole width: no leaf there, the date stands in the heading instead. */
    private var leaf: Bool { typeSize < .xxxLarge }

    var body: some View {
        let training = tomorrow.filter { $0.discipline.id != "rest" }
        let day = tomorrow.first?.dayKey ?? ""
        let sick = keeper.sickDaysAhead.contains(day)
        let asked = !sick && !training.isEmpty && !SickNow.resting(keeper)
        let part = asked ? TomorrowWhenRow253.debugPart ?? TomorrowWhenStore253.plan(shelf).part(on: day) : nil
        HStack(alignment: .top, spacing: 8) {
        if leaf, parseDayKey(day) != nil { DayLeaf272(day: day) }
        VStack(alignment: .leading, spacing: 2) {
            ViewThatFits(in: .horizontal) {
                if !leaf { HStack(spacing: 8) { heading(day, part: part, dated: true); Spacer(minLength: 4); when(sick) } }
                if leaf { HStack(spacing: 6) { heading(day, part: part, dated: false); Spacer(minLength: 0); when(sick) } }
                VStack(alignment: .leading, spacing: 4) { heading(day, part: part, dated: !leaf, lines: 2); when(sick) }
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
                HStack(spacing: 8) {
                    Glyph(name: Theme.icon(Disciplines.rest), size: 22).foregroundStyle(Theme.sportInk("rest"))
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
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.tomorrow))
    }

    /* "Tomorrow", or once he chose "Tomorrow morning"; the date goes first where there is no room. */
    private func heading(_ day: String, part: DayPart253?, dated: Bool, lines: Int = 1) -> some View {
        ZStack(alignment: .leading) {
            // Room for the longest heading from the start, so a tap never sends the icons to another row.
            if lines == 1 { Text("Tomorrow morning").font(.headline).hidden() }
            // Beside each other in one line; in the tall version the date has its own line, so no word is cut.
            let row = lines == 1 ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            row {
                Text(part.map { "Tomorrow " + $0.word.lowercased() } ?? "Tomorrow").font(.headline).foregroundStyle(Theme.text)
                if dated { Text(Dates.short(day)).font(.subheadline).foregroundStyle(Theme.secondary) }
            }
        }
        .lineLimit(lines)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((part.map { "Tomorrow " + $0.word.lowercased() } ?? "Tomorrow") + ", " + Dates.short(day))
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("tomorrow-line")
    }

    @ViewBuilder private func when(_ sick: Bool) -> some View {
        if !sick { TomorrowWhenRow253(tomorrow: tomorrow) }   // 2.53 (E4), icons since 2.63
    }
}

/* 2.72: a leaf from a calendar: the weekday over the date. The heading says the same to VoiceOver. */
private struct DayLeaf272: View {
    let day: String

    var body: some View {
        VStack(spacing: 0) {
            Text(Dates.short(day).prefix(3).uppercased()).font(.caption.weight(.bold))
            Text(Int(day.suffix(2)).map(String.init) ?? "").font(.title.weight(.bold)).monospacedDigit()
        }
        .lineLimit(1).minimumScaleFactor(0.7)
        .foregroundStyle(.white)
        .padding(.vertical, 6)
        .frame(width: 50)
        .frame(maxHeight: 76)   // several sessions: it stays a leaf, never a tall bar
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.tomorrowLeaf))
        .accessibilityHidden(true)
    }
}

/* 2.72: a flat row with a thin line above it. Before: a card like today's own, so the two days looked alike. */
private struct TomorrowTile262: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 4).padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) { Rectangle().fill(Theme.secondary.opacity(0.3)).frame(height: 1) }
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
        // Long words (what he did, an effort in words) and the largest text go under the title, so it is never squeezed.
        let title = CardWords256.title(workout.title.bikeWords, sport: workout.discipline.label), length = facts?.count ?? 0
        let under = look == .done || typeSize >= .xxxLarge || length > 14 || title.count + length > 40
        HStack(spacing: 8) {
            Glyph(name: Theme.icon(workout.discipline), size: 22)
                .foregroundStyle(Theme.sportInk(workout.discipline.id)).opacity(look == .onBreak ? 0.5 : 1)
                .accessibilityElement().accessibilityLabel(workout.discipline.label)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(title)
                        .font(.subheadline.weight(.semibold)).foregroundStyle(look == .onBreak ? Theme.secondary : Theme.text)
                        .multilineTextAlignment(.leading).lineLimit(2)
                    Spacer(minLength: 0)
                    if !under, let facts { factsText(facts, lines: 1).layoutPriority(1) }
                }
                if under, let facts { factsText(facts, lines: 2) }
                if look == .onBreak { Pill(text: BreakDays253.word(), tint: Theme.missed) }
                if look == .missed { Pill(text: "Missed", tint: Theme.missed) }
                if let label = workout.waitingLabel { Pill(text: label, tint: Theme.secondary) }
                AwayChip(workout: workout)
                SourcePill(workout: workout)
                if !shots.isEmpty { HStack(spacing: 4) { ForEach(shots, id: \.self) { MicroThumb(id: $0) } } }
            }
            if look == .done { DoneTick() }
            else { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.plan).accessibilityHidden(true) }
        }
        .modifier(TomorrowTile262())
    }

    private func factsText(_ words: String, lines: Int) -> some View {
        Text(words).font(.subheadline).foregroundStyle(Theme.secondary)
            .lineLimit(lines).minimumScaleFactor(0.8)
    }
}
