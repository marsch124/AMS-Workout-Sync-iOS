import SwiftUI
import WorkoutCore

/*
 * Round 30 (race-plan lane), laid out as lists since 2.80: what the likely times are worked out from, the age group, and
 * the page Course pacing. Never "you will": the words say "likely". Nothing here reaches the plan.
 * The colour of a course section tells its kind and always stands beside its word (Flat blue, Rolling indigo, Climb
 * orange, Downhill purple, Turns amber).
 */
enum RaceplanHue {
    static func kind(_ k: CourseKind) -> BodyHue {
        switch k {
        case .flat: return BodyHue.intensity             // blue
        case .rolling: return BodyHue.sleep              // indigo
        case .climb: return BodyHue.gym                  // orange
        case .descent: return BodyHue.weight             // purple
        case .turns: return BodyHue.stress               // amber
        }
    }
}

/* What the cards and the page work from, in one place. */
@MainActor
struct RaceplanInputs {
    let course: RaceCourse
    let basis: ForecastBasis
    let ftp: Double?
    let days: Int

    init(store: Store, race: RaceInfo, reader: RaceplanReader) {
        days = Stats.daysBetween(store.today, race.day)
        if RaceplanReader.fake {
            course = RaceplanReader.inventedCourse; basis = RaceplanReader.inventedBasis(); ftp = RaceplanReader.inventedFtp
        } else {
            let now = ZoneMaths.current(store.tests)
            course = RaceCourse.forRace(title: race.title)
            basis = ForecastBasis(css: now.css, lthr: now.lthr ?? store.zones?.lthr, efforts: reader.efforts)
            ftp = now.ftp
        }
    }
}

/* The likely times and what is said about them, worked out in one place for the race page and the age-group page. */
@MainActor
struct RaceLikely {
    let inputs: RaceplanInputs
    let forecast: RaceForecast
    let bracket: (AgeBracket, typed: Bool)?
    let comparison: RaceComparison?
    private let today: String
    private let shelf: ShelfStore

    init(store: Store, race: RaceInfo, reader: RaceplanReader, shelf: ShelfStore) {
        let i = RaceplanInputs(store: store, race: race, reader: reader)
        inputs = i; today = store.today; self.shelf = shelf
        // This week's snapshot when there is one (the numbers change once a week), else worked out now.
        if !RaceplanReader.fake, let kept = shelf.value(RaceForecast.self, for: ForecastShelf.key(store.today)) { forecast = kept }
        else { forecast = RaceForecastRules.make(i.basis, course: i.course, days: i.days, today: store.today) }
        if RaceplanReader.fake { bracket = (AgeBracket(lo: 45, hi: 49), false) }
        else if let c = shelf.value(AgeGroupChoice.self, for: ForecastShelf.ageGroupKey), let b = AgeBracket.from(label: c.label) { bracket = (b, true) }
        else { bracket = reader.garminBracket.map { ($0, false) } }
        let f = forecast
        comparison = bracket.flatMap { RaceComparison.make(f, course: i.course, bracket: $0.0) }
    }

    var snapshots: [RaceForecast] {
        if RaceplanReader.fake { return Self.invented(forecast) }
        var all = shelf.keys(prefix: ForecastShelf.prefix).compactMap { shelf.value(RaceForecast.self, for: $0) }
        if !all.contains(where: { $0.workedOut == forecast.workedOut }) { all.append(forecast) }
        return all
    }

    /* Six invented weeks: the middle came down a little each week. */
    private static func invented(_ now: RaceForecast) -> [RaceForecast] {
        guard let t = now.total else { return [] }
        return (0..<6).map { n in
            var f = now
            f.workedOut = PlanView.addDays(now.workedOut, -7 * (5 - n))
            let mid = t.mid + (5 - n) * 240 - (n % 2) * 120
            f.total = LegRange(low: mid - 900, mid: mid, high: mid + 900)
            return f
        }
    }

    /* One snapshot a week on the shelf, once every part could be worked out. */
    func keep() {
        guard !RaceplanReader.fake, forecast.total != nil, !shelf.has(ForecastShelf.key(today)) else { return }
        shelf.set(forecast, for: ForecastShelf.key(today))
    }

    /* Nil when every part has a likely time. */
    var missingWords: String? {
        guard forecast.total == nil else { return nil }
        var needs: [String] = []
        if forecast.leg(.swim) == nil { needs.append("a swim test") }
        if forecast.leg(.bike) == nil { needs.append("a few steady bike sessions from Garmin") }
        if forecast.leg(.run) == nil { needs.append("a few steady runs from Garmin") }
        return needs.isEmpty ? "Likely: not enough to work it out yet." : "Likely needs " + needs.formatted(.list(type: .and).locale(Locale(identifier: "en_GB"))) + "."
    }

    /* The race page's row: the part with most to gain. */
    var ageWords: String {
        if let c = comparison {
            guard let b = c.biggest, let g = c.gaps.first(where: { $0.leg == b }) else { return "" }
            return b.word + " +" + RaceComparison.amount(g.behindMiddle)
        }
        return bracket == nil ? "Choose" : ""
    }

    var whyNoComparison: String {
        if bracket == nil { return "Choose your age group to see your likely times beside past finishers." }
        if forecast.total == nil { return "This appears once every part has a likely time." }
        return "No past results for this course and age group yet."
    }
}

/* Age group: Cancel and Save, Escape is Cancel. "From Garmin" clears his own pick. */
struct RaceAgeGroupEdit: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var shelf = ShelfStore.shared
    @State private var pick = ""

    private static let fromGarmin = "From Garmin"

    var body: some View {
        NavigationStack {
            Form {
                Picker("Age group", selection: $pick) {
                    Text(Self.fromGarmin).tag(Self.fromGarmin)
                    ForEach(AgeBracket.all, id: \.label) { Text($0.label).tag($0.label) }
                }
                .accessibilityIdentifier("race-agegroup-picker")
                Text("Past results are cut into five-year age groups. Garmin gives your age; pick one here if it does not fit.")
                    .font(.footnote).foregroundStyle(Theme.secondary)
            }
            .navigationTitle("Age group")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("race-agegroup-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if pick == Self.fromGarmin { shelf.remove(for: ForecastShelf.ageGroupKey) }
                        else { shelf.set(AgeGroupChoice(label: pick), for: ForecastShelf.ageGroupKey) }
                        dismiss()
                    }
                    .accessibilityIdentifier("race-agegroup-save")
                }
            }
        }
        .onAppear { pick = shelf.value(AgeGroupChoice.self, for: ForecastShelf.ageGroupKey)?.label ?? Self.fromGarmin }
    }
}

// MARK: - pick 11 · course pacing

struct CoursePacingPage: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject var store: Store
    @ObservedObject private var reader = RaceplanReader.shared
    let race: RaceInfo

    var body: some View {
        let i = RaceplanInputs(store: store, race: race, reader: reader)
        let lthr = i.basis.lthr
        let runPower = RaceForecastRules.steady(i.basis.efforts, family: "run", lthr: lthr ?? 0).isEmpty ? nil
            : RaceForecastRules.medianPower(RaceForecastRules.steady(i.basis.efforts, family: "run", lthr: lthr ?? 0))
        let bike = RaceSectionRules.bike(i.course, lthr: lthr, ftp: i.ftp)
        let run = RaceSectionRules.run(i.course, lthr: lthr, runPowerW: runPower)
        return List {
            Section { } footer: {
                Text(lthr == nil ? "Your pulse targets appear once a test gives your threshold pulse." : i.course.name)
                    .font(.subheadline)
                    .accessibilityIdentifier(lthr == nil ? "race-pacing-needs-test" : "race-pacing-course")
            }
            part("Bike", total: i.course.bikeKm, targets: bike, id: "bike", note: "")
            part("Run", total: i.course.runKm, targets: run, id: "run",
                 note: ([runPower == nil ? "Run power appears once your steady runs carry foot-pod power." : nil,
                         i.course.sectionsApproximate ? "Sections are approximate." : nil,
                         "Targets come from your latest test and your steady sessions, and move with them."] as [String?]).compactMap { $0 }.joined(separator: " "))
        }
        .raceList()
        .navigationTitle("Course pacing")
        .accessibilityIdentifier("race-pacing-page")
    }

    private func part(_ name: String, total: Double, targets: [PacingTarget], id: String, note: String) -> some View {
        Section {
            // The whole course in one bar: each section as long as its km, in the colour of its dot below.
            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(targets) { t in
                        RoundedRectangle(cornerRadius: 2).fill(RaceplanHue.kind(t.section.kind).accent)
                            .frame(width: max(3, (geo.size.width - 2 * CGFloat(targets.count - 1)) * t.section.lengthKm / max(1, total)))
                    }
                }
            }
            .frame(height: 8).raceRow(4).accessibilityHidden(true)
            ForEach(Array(targets.enumerated()), id: \.element.id) { n, t in row(t, id: "\(id)-\(n)") }
        } header: {
            HStack { Text(name); Spacer(); Text(formatKm(total) + " km") }.textCase(nil)
        } footer: { if !note.isEmpty { Text(note) } }
    }

    private func row(_ t: PacingTarget, id: String) -> some View {
        let s = t.section
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            Circle().fill(RaceplanHue.kind(s.kind).accent).frame(width: 9, height: 9)
            VStack(alignment: .leading, spacing: 1) {
                Text("\(formatKm(s.fromKm))\u{2013}\(formatKm(s.toKm)) km \u{00B7} \(s.kind.word)")
                if !s.note.isEmpty { Text(s.note).font(.footnote).foregroundStyle(.secondary) }
                Text(t.effort).font(.footnote).foregroundStyle(.secondary)
                if typeSize.isAccessibilitySize { targets(t, .leading) }
            }
            if !typeSize.isAccessibilitySize {
                Spacer(minLength: 4)
                targets(t, .trailing).fixedSize()
            }
        }
        .raceRow()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("race-pacing-" + id)
    }

    private func targets(_ t: PacingTarget, _ side: HorizontalAlignment) -> some View {
        VStack(alignment: side, spacing: 1) {
            if let lo = t.pulseLow, let hi = t.pulseHigh { Text("\(lo)\u{2013}\(hi) bpm") }
            if let lo = t.powerLow, let hi = t.powerHigh {
                Text((hi <= lo || lo == 0 ? "up to \(hi)" : "\(lo)\u{2013}\(hi)") + " W").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .monospacedDigit()
    }

    private func formatKm(_ km: Double) -> String { km == km.rounded() ? String(Int(km)) : String(format: "%.1f", km) }
}
