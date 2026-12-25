import SwiftUI
import WorkoutCore

/*
 * 2.56 (his pick "Morning numbers", 25 Dec 2026: "much too important to hide it here"): HRV, Sleep,
 * Pulse and Battery stand at the very top of Today, right under the title, as a card of their own:
 * side by side in equal columns, the figure big, its name under it, and beside the figure in brackets
 * how far it sits from his own normal (green the good way, red the other, grey as usual).
 *
 * The same numbers and the same rules as the line they replace (it stood under the session card):
 * Garmin's numbers first, Apple Health's only for what Garmin does not give (never two numbers for
 * one thing); nothing at all when there are no numbers; a tap opens the morning numbers page when
 * they are Garmin's. The reading itself is still started by Today's morning strip (MorningLine).
 */
struct MorningCard256: View {
    @ObservedObject private var health = HealthImport.shared
    @ObservedObject private var garmin = GarminReader.shared
    let today: String
    @State private var plate = false

    private struct Column: Identifiable {
        let id: String
        let name: String
        let figure: String
        var bracket: String? = nil
        var colour: Color = Theme.secondary
        let spoken: String
    }

    var body: some View {
        let shown = health.shownMorning(today: today)
        let m = garmin.withoutDuplicates(of: shown.morning)
        let g = garmin.shown
        let columns = self.columns(g, m)
        if !columns.isEmpty {
            let fresh = g.map { GarminMorning.isFromThisMorning($0, today: today) } ?? true
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top, spacing: 4) {
                    ForEach(columns) { c in
                        VStack(spacing: 1) {
                            (Text(c.figure).font(.title3.weight(.bold)).foregroundStyle(Theme.text)
                             + Text(c.bracket.map { "\u{00A0}(\($0))" } ?? "").font(.subheadline.weight(.semibold)).foregroundStyle(c.colour))
                                .lineLimit(1).minimumScaleFactor(0.7)
                            Text(c.name).font(.subheadline).foregroundStyle(Theme.secondary)
                                .lineLimit(1).minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                if let wait = waitWords(g, m) {
                    Text(wait).font(.subheadline).foregroundStyle(Theme.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                // This morning's numbers are the normal case and need no line; older ones say so.
                if let g, !fresh {
                    HStack(spacing: 5) {
                        GarminDot(fresh: fresh)
                        Text(GarminWords.caption(g, fresh: fresh)).font(.subheadline).foregroundStyle(Theme.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("morning-dot")
                }
                if g == nil, let from = shown.from {
                    Text(from).font(.subheadline).foregroundStyle(Theme.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .accessibilityIdentifier("morning-from-iphone")
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
            .opacity(g == nil && shown.stale ? 0.6 : 1)
            .contentShape(Rectangle())
            .onTapGesture { if g != nil { plate = true } }
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier(g != nil ? "morning-garmin" : "morning-line")
            .accessibilityLabel(columns.map(\.spoken).joined(separator: ". ")
                                + (g.map { ". " + GarminWords.caption($0, fresh: fresh) } ?? ""))
            .accessibilityAddTraits(g != nil ? .isButton : [])
            .sheet(isPresented: $plate) {
                if let g {
                    MorningNumbersView(numbers: g, today: today)
                        .presentationDetents([.medium, .large])
                }
            }
        }
    }

    /* HRV, Sleep, Pulse, Battery — in that order, each once: Garmin's, else Apple Health's. */
    private func columns(_ g: MorningNumbers?, _ m: HealthImport.Morning) -> [Column] {
        var out: [Column] = []
        func add(_ id: String, _ name: String, _ figure: String, _ value: Double, _ normal: Double?, lowerIsBetter: Bool?, spokenName: String) {
            // Said with plain spaces ("7h 24m"), whatever space the figure is drawn with.
            let said = figure.replacingOccurrences(of: "\u{00A0}", with: " ").replacingOccurrences(of: "\u{202F}", with: " ")
            var c = Column(id: id, name: name, figure: figure, spoken: "\(spokenName) \(said)")
            if let lowerIsBetter, let d = GarminWords.delta(value, normal, lowerIsBetter: lowerIsBetter) {
                c = Column(id: id, name: name, figure: figure, bracket: d.figure, colour: d.colour, spoken: "\(spokenName) \(said), \(d.spoken)")
            }
            out.append(c)
        }
        if let f = g?.hrv { add("hrv", "HRV", GarminWords.whole(f.value), f.value, f.normal, lowerIsBetter: false, spokenName: "HRV") }
        else if let v = m.hrv { add("hrv", "HRV", GarminWords.whole(v), v, m.hrvNormal, lowerIsBetter: false, spokenName: "HRV") }
        if let f = g?.sleepHours { add("sleep", "Sleep", GarminWords.sleep(f.value), f.value, nil, lowerIsBetter: nil, spokenName: "Sleep") }
        else if let s = m.sleepHours { add("sleep", "Sleep", GarminWords.sleep(s), s, nil, lowerIsBetter: nil, spokenName: "Sleep") }
        if let f = g?.resting { add("pulse", "Pulse", GarminWords.whole(f.value), f.value, f.normal, lowerIsBetter: true, spokenName: "Resting pulse") }
        else if let r = m.restingHR { add("pulse", "Pulse", GarminWords.whole(r), r, m.restingHRNormal, lowerIsBetter: true, spokenName: "Resting pulse") }
        if let f = g?.bodyBattery { add("battery", "Battery", GarminWords.whole(f.value), f.value, nil, lowerIsBetter: nil, spokenName: "Body Battery") }
        return out
    }

    /* No normal yet for HRV or pulse: one line says when there will be one, rather than a gap in the brackets. */
    private func waitWords(_ g: MorningNumbers?, _ m: HealthImport.Morning) -> String? {
        var days: [Int] = []
        if let f = g?.hrv { if (f.normal ?? 0) <= 0 { days.append(f.days) } } else if m.hrv != nil, (m.hrvNormal ?? 0) <= 0 { days.append(m.hrvDays) }
        if let f = g?.resting { if (f.normal ?? 0) <= 0 { days.append(f.days) } } else if m.restingHR != nil, (m.restingHRNormal ?? 0) <= 0 { days.append(m.restingDays) }
        guard let least = days.min() else { return nil }
        let left = max(1, Fortnight.daysNeeded - least)
        return left == 1 ? "Your normal: from tomorrow" : "Your normal: in \(left) days"
    }
}
