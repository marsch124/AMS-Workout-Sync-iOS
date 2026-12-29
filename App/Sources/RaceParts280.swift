import SwiftUI
import WorkoutCore

/*
 * 2.80 (his ask, 29 December 2026: "make it more like Apple design rules"): the race page is a short grouped list, and
 * every part has its own page behind its row. Here: the list's measures, the small tile, and the pages Food and drink,
 * Kit, Against your age group and Tune-up races.
 */

/* The measures of every list on the race pages: rows as tall as their words, and no wider than 720 on an iPad or the Mac. */
private struct RaceListLook: ViewModifier {
    func body(content: Content) -> some View {
        GeometryReader { g in
            content
                .listStyle(.insetGrouped)
                .listSectionSpacing(6)
                .contentMargins(.top, 4, for: .scrollContent)
                .contentMargins(.horizontal, g.size.width > 760 ? (g.size.width - 720) / 2 : nil, for: .scrollContent)
                .environment(\.defaultMinListRowHeight, 34)
                .scrollContentBackground(.hidden)
                .tint(Theme.plan)
        }
        // The app's own ground: Apple's grey stood as a band down the middle of a wide window (2.81).
        .background(RaceLook.ground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension View {
    func raceList() -> some View { modifier(RaceListLook()) }
    func raceRow(_ v: CGFloat = 5) -> some View { listRowInsets(EdgeInsets(top: v, leading: 16, bottom: v, trailing: 16)).listRowBackground(RaceLook.box) }
}

/* The small coloured square of Apple's own Settings. Only tells the rows apart. */
struct RaceTile: View {
    let icon: String, colour: Color
    @ScaledMetric private var scaled: CGFloat
    private let base: CGFloat
    /* Grows with the text, but leaves the words their room. */
    private var side: CGFloat { min(scaled, base * 1.4) }
    init(icon: String, colour: Color, side: CGFloat = 27) {
        self.icon = icon; self.colour = colour
        base = side
        _scaled = ScaledMetric(wrappedValue: side)
    }
    var body: some View {
        RoundedRectangle(cornerRadius: side * 0.23, style: .continuous).fill(colour)
            .frame(width: side, height: side)
            .overlay { Image(systemName: icon).font(.system(size: side * 0.55, weight: .medium)).foregroundStyle(.white) }
            .accessibilityHidden(true)
    }
}

/*
 * The top of every race page: a short heading, one line under it, then small grey words over the whole width.
 * `name` is always a short name (RaceWords281), never what the plan wrote; two lines at most, whatever comes.
 */
struct RaceHead: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let icon: String, colour: Color
    let name: String, line: String
    var detail: [String] = []
    var figure: String?
    var body: some View {
        let big = typeSize.isAccessibilitySize
        let mark = figure.map { Text($0).font(.title3.weight(.semibold)).monospacedDigit().foregroundStyle(Color.primary) }
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                RaceTile(icon: icon, colour: colour, side: 40)
                // The name has the whole width to itself; the figure stands beside the line under it.
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).font(.headline).foregroundStyle(Color.primary).lineLimit(big ? nil : 2)
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(line).font(.subheadline).foregroundStyle(Color.primary)
                        Spacer(minLength: 0)
                        if !big { mark.fixedSize() }
                    }
                    if big { mark }
                }
            }
            if !detail.isEmpty {
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(Array(detail.enumerated()), id: \.offset) { Text($1).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                }
            }
        }
        .raceRow(8)
        .accessibilityElement(children: .combine)
    }
}

/* Tile, name, value: a row that opens something. `chevron` only where the list does not draw one itself. */
struct RaceRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    var icon: String?
    var colour: Color = .clear
    let name: String
    var value: String = ""
    var sub: String?
    var chevron = false
    var body: some View {
        HStack(spacing: 12) {
            if let icon { RaceTile(icon: icon, colour: colour) }
            VStack(alignment: .leading, spacing: 1) {
                Text(name).foregroundStyle(Color.primary)
                if let sub, !sub.isEmpty { Text(sub).font(.footnote).foregroundStyle(.secondary) }
                if typeSize.isAccessibilitySize, !value.isEmpty { Text(value).foregroundStyle(.secondary).monospacedDigit() }
            }
            Spacer(minLength: 4)
            if !typeSize.isAccessibilitySize { Text(value).foregroundStyle(.secondary).monospacedDigit().multilineTextAlignment(.trailing) }
            if chevron { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).accessibilityHidden(true) }
        }
        .contentShape(Rectangle())
    }
}

/* A round tick and words: kit, and what to change before the race. Green is done, as every tick in the app. */
struct RaceTickRow: View {
    let on: Bool
    let name: String
    var sub: String?
    let id: String
    let words: (on: String, off: String)
    let toggle: () -> Void
    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 12) {
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title3)
                    .foregroundStyle(on ? Theme.mainButton : Color.secondary)
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).foregroundStyle(Color.primary)
                    if let sub, !sub.isEmpty { Text(sub).font(.footnote).foregroundStyle(.secondary) }
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .raceRow(3)
        .accessibilityElement(children: .combine)
        .accessibilityValue(on ? words.on : words.off)
        .accessibilityIdentifier(id)
    }
}

// MARK: - food and drink

struct RaceFoodPage: View {
    @ObservedObject private var shelf = ShelfStore.shared
    let race: RaceInfo
    @State private var editing = false
    @State private var adding = false

    private var fuel: RaceFuel { shelf.value(RaceFuel.self, for: RaceKeys.fuel(race.day)) ?? RaceFuel() }

    var body: some View {
        let f = fuel
        let p = shelf.value(RacePacing.self, for: RaceKeys.pacing(race.day)) ?? RacePacing()
        List {
            ForEach(RaceFuelLeg.allCases, id: \.self) { leg in
                let rows = f.rows.enumerated().filter { $0.element.leg == leg }
                if !rows.isEmpty {
                    Section {
                        ForEach(rows, id: \.element.id) { n, r in
                            RaceRow(name: r.what.isEmpty ? "\u{2014}" : r.what, value: "\(r.carbs) g", sub: r.when)
                                .raceRow()
                                .accessibilityElement(children: .combine)
                                .accessibilityIdentifier("race-fuel-row-\(n)")
                        }
                    } header: {
                        HStack {
                            Text(leg.word)
                            Spacer()
                            Text(sum(leg, f, p)).monospacedDigit()
                        }
                        .textCase(nil)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("race-fuel-sum-" + leg.rawValue)
                    } footer: {
                        if leg != .before, f.grams(leg) > 0, f.gramsPerHour(leg, pacing: p) == nil {
                            Text("Type your \(leg == .bike ? "bike" : "run") time to see the grams an hour.")
                        }
                    }
                }
            }
            Section {
                Button("Add food or drink") { adding = true }.raceRow().accessibilityIdentifier("race-fuel-add")
            } footer: {
                if f.rows.isEmpty { Text("What you will eat and drink, and when. The grams are added up for each part.") }
            }
        }
        .raceList()
        .navigationTitle("Food and drink")
        .toolbar {
            if !f.rows.isEmpty { Button("Edit") { editing = true }.accessibilityIdentifier("race-fuel-edit") }
        }
        .sheet(isPresented: $editing) { RaceFuelEdit(race: race) }
        .sheet(isPresented: $adding) {
            RaceFuelRowEditor(row: RaceFuelRow(), isNew: true) { row in
                var now = fuel; now.rows.append(row)
                return shelf.set(now, for: RaceKeys.fuel(race.day))
            }
        }
        #if DEBUG
        .task {
            switch ProcessInfo.processInfo.environment["AMSWS_RACE_OPEN"] {
            case "fuel": editing = true
            case "fuelrow": adding = true
            default: break
            }
        }
        #endif
        .accessibilityIdentifier("race-food-page")
    }

    private func sum(_ leg: RaceFuelLeg, _ f: RaceFuel, _ p: RacePacing) -> String {
        "\(f.grams(leg)) g" + (leg == .before ? "" : f.gramsPerHour(leg, pacing: p).map { " \u{00B7} \($0) g an hour" } ?? "")
    }
}

// MARK: - kit

struct RaceKitPage: View {
    @ObservedObject private var shelf = ShelfStore.shared
    let race: RaceInfo
    @State private var editing = false
    @State private var askUntick = false

    private var list: RaceChecklist { shelf.value(RaceChecklist.self, for: RaceKeys.checklist(race.day)) ?? .starting }

    var body: some View {
        let now = list, ordered = now.ordered
        List {
            ForEach(RaceKitGroup.allCases, id: \.self) { g in
                let items = ordered.enumerated().filter { $0.element.group == g }
                if !items.isEmpty {
                    Section {
                        ForEach(items, id: \.element.id) { n, item in
                            RaceTickRow(on: item.packed, name: item.name, id: "race-check-\(n)", words: ("packed", "not packed")) {
                                shelf.set(list.toggled(item.id), for: RaceKeys.checklist(race.day))
                            }
                        }
                    } header: { Text(g.word).textCase(nil) }
                }
            }
            if now.packedCount > 0 {
                Section {
                    Button("Untick all") { askUntick = true }.foregroundStyle(Theme.danger).raceRow()
                        .accessibilityIdentifier("race-untick-all")
                        .confirmationDialog("Untick all \(now.packedCount) packed items?", isPresented: $askUntick, titleVisibility: .visible) {
                            Button("Untick all", role: .destructive) { shelf.set(list.unticked(), for: RaceKeys.checklist(race.day)) }
                            Button("Keep them", role: .cancel) {}
                        }
                }
            }
        }
        .raceList()
        .navigationTitle("Kit, \(now.packedCount) of \(ordered.count) packed")
        .toolbar { Button("Edit") { editing = true }.accessibilityIdentifier("race-check-edit") }
        .sheet(isPresented: $editing) { RaceChecklistEdit(race: race) }
        #if DEBUG
        .task { if ProcessInfo.processInfo.environment["AMSWS_RACE_OPEN"] == "list" { editing = true } }
        #endif
        .accessibilityIdentifier("race-kit-page")
    }
}

// MARK: - against your age group

struct RaceAgePage: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared
    @ObservedObject private var reader = RaceplanReader.shared
    let race: RaceInfo
    @State private var picking = false

    var body: some View {
        let l = RaceLikely(store: store, race: race, reader: reader, shelf: shelf)
        List {
            Section {
                if let c = l.comparison {
                    ForEach(c.gaps, id: \.leg) { g in
                        RaceRow(name: g.leg == .t1 ? "Changeovers" : g.leg.word, value: Self.against(g.behindMiddle),
                                sub: c.topLine(g) + (c.biggest == g.leg ? " \u{00B7} most to gain" : ""))
                            .raceRow()
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("race-gap-" + g.leg.rawValue)
                    }
                } else {
                    Text(l.whyNoComparison).foregroundStyle(.secondary).raceRow()
                        .accessibilityIdentifier("race-gap-none")
                }
                Button { picking = true } label: {
                    RaceRow(name: "Age group", value: l.bracket?.0.label ?? "Choose",
                            sub: l.bracket.map { $0.typed ? "Chosen by you" : "From Garmin" }, chevron: true)
                }
                .buttonStyle(.plain).raceRow()
                .accessibilityIdentifier("race-agegroup-change")
            } header: {
                if l.comparison != nil { HStack { Text("Likely time"); Spacer(); Text("Against the middle") }.textCase(nil) }
            } footer: {
                if l.comparison != nil { Text("Compared with past finishers of this course in your age group.") }
            }
            let weeks = ForecastTrend.rows(l.snapshots)
            if weeks.count > 1 {
                Section {
                    ForEach(weeks.reversed(), id: \.workedOut) { w in
                        LabeledContent(Dates.short(w.workedOut), value: formatDuration(Double(w.mid))).monospacedDigit().raceRow()
                    }
                } header: { Text("Likely finish, week by week").textCase(nil).accessibilityIdentifier("race-forecast-trend") }
                footer: { Text("The middle of each week\u{2019}s likely range.") }
            }
        }
        .raceList()
        .navigationTitle("Against your age group")
        .sheet(isPresented: $picking) { RaceAgeGroupEdit() }
        #if DEBUG
        .task { if ProcessInfo.processInfo.environment["AMSWS_RACEPLAN_OPEN"] == "agegroup" { picking = true } }
        #endif
        .accessibilityIdentifier("race-gap")
    }

    /* "28 min behind", "6 min ahead", "Level". */
    static func against(_ d: Int) -> String {
        abs(d) < 60 ? "Level" : RaceComparison.amount(d) + (d > 0 ? " behind" : " ahead")
    }
}

// MARK: - tune-up races

struct TuneUpsPage: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared
    @State private var editing: TuneUp?
    @State private var adding = false

    var body: some View {
        let list = TuneUpList.sorted(shelf.value([TuneUp].self, for: RaceWeekKeys.tuneups) ?? [])
        List {
            ForEach(list) { t in
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        TuneUpTile(tuneUp: t) { editing = t }
                        TuneUpRoomCard(tuneUp: t)
                    }
                    .raceRow()
                }
            }
            Section {
                Button("Add a tune-up race") { adding = true }.raceRow().accessibilityIdentifier("tuneup-add")
            } footer: {
                if list.isEmpty { Text("A short race in May or June. The plan can make room around it.") }
            }
        }
        .raceList()
        .navigationTitle("Tune-up races")
        .sheet(isPresented: $adding) { TuneUpEdit(tuneUp: nil, today: store.today) }
        .sheet(item: $editing) { TuneUpEdit(tuneUp: $0, today: store.today) }
        #if DEBUG
        .task { if ProcessInfo.processInfo.environment["AMSWS_TUNEUP_EDIT"] != nil { adding = true } }
        #endif
        .accessibilityIdentifier("tuneup-page")
    }
}
