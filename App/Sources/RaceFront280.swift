import SwiftUI
import WorkoutCore

/* The race page as Apple would lay it out: one short list; every part has its own page behind its row. */
struct RaceFront280: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared
    @ObservedObject private var reader = RaceplanReader.shared
    @State private var editingTimes = false
    let race: RaceInfo

    private var pacing: RacePacing { shelf.value(RacePacing.self, for: RaceKeys.pacing(race.day)) ?? RacePacing() }
    private var fuel: RaceFuel { shelf.value(RaceFuel.self, for: RaceKeys.fuel(race.day)) ?? RaceFuel() }
    private var kit: RaceChecklist { shelf.value(RaceChecklist.self, for: RaceKeys.checklist(race.day)) ?? .starting }

    var body: some View {
        let i = RaceplanInputs(store: store, race: race, reader: reader)
        let f = RaceForecastRules.make(i.basis, course: i.course, days: i.days, today: store.today)
        let p = pacing
        List {
            Section { head }
            Section {
                ForEach(RaceLeg.allCases, id: \.self) { leg in
                    line(icon: Self.icon(leg), colour: Self.colour(leg), name: leg.word,
                         sub: RaceKind.distances(fromTitle: race.title)?[leg],
                         likely: f.leg(leg).map { RaceForecastRules.words($0, changeOver: leg.isChangeOver) },
                         plan: p.seconds(leg).map { RacePacing.words($0, changeOver: leg.isChangeOver) })
                }
                line(icon: "flag.checkered", colour: RaceLook.fill, name: "Finish", sub: nil,
                     likely: f.total.map { RaceForecastRules.words($0) },
                     plan: p.finish.map { formatDuration(Double($0.seconds)) }, bold: true)
                Button("Change your times") { editingTimes = true }
                NavigationLink("Course pacing") { CoursePacingPage(race: race) }
                if let c = RaceComparison.make(f, course: i.course, bracket: AgeBracket(lo: 45, hi: 49)), let b = c.biggest, let g = c.gaps.first(where: { $0.leg == b }) {
                    NavigationLink { Text("") } label: {
                        LabeledContent("Against your age group", value: "\(b.word) +\(Int((Double(g.behindMiddle) / 60).rounded())) min").monospacedDigit()
                    }
                }
            } header: {
                HStack {
                    Text("Times")
                    Spacer()
                    Text("Likely").frame(width: 124, alignment: .trailing)
                    Text("Yours").frame(width: 62, alignment: .trailing)
                }
            } footer: {
                Text("Likely: worked out \(Dates.short(f.workedOut)), narrows as the race gets closer.")
            }
            Section("Get ready") {
                NavigationLink { Text("") } label: { row("calendar", Color(hex: 0xA21CAF), "Dress rehearsal", RehearsalNow.current(store).map { Dates.short($0.day) } ?? "Choose") }
                NavigationLink { RaceFood280(race: race) } label: { row("fork.knife", .orange, "Food and drink", "\(RaceFuelLeg.allCases.reduce(0) { $0 + fuel.grams($1) }) g") }
                NavigationLink { RaceKit280(race: race) } label: { row("checklist", Theme.mainButton, "Kit", "\(kit.packedCount) of \(kit.items.count)") }
                NavigationLink { Text("") } label: { row("figure.run", Theme.plan, "Tune-up races", "None") }
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(6)
        .contentMargins(.top, 4, for: .scrollContent)
        .environment(\.defaultMinListRowHeight, 34)
        .navigationTitle("Race").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $editingTimes) { RacePacingEdit(race: race) }
    }

    private var head: some View {
        let clock = RaceCountdown.make(days: Stats.daysBetween(store.today, race.day), doneDate: Dates.short(race.day))
        return HStack(spacing: 12) {
            Tile280(icon: "flag.checkered", colour: RaceLook.fill, side: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(race.title).font(.headline)
                Text(Dates.short(race.day) + " " + year(race.day)).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            Text(clock.figure).font(.title2.weight(.semibold)).monospacedDigit()
        }
    }

    private func line(icon: String, colour: Color, name: String, sub: String?, likely: String?, plan: String?, bold: Bool = false) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.body.weight(.semibold)).foregroundStyle(colour).frame(width: 26)
            VStack(alignment: .leading, spacing: 0) {
                Text(name).fontWeight(bold ? .semibold : .regular)
                if let sub { Text(sub).font(.caption).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 0)
            Text(likely ?? "\u{2013}").font(.footnote).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8).frame(width: 124, alignment: .trailing)
            Text(plan ?? "\u{2013}").fontWeight(bold ? .semibold : .regular).lineLimit(1).minimumScaleFactor(0.8).frame(width: 62, alignment: .trailing)
        }
        .monospacedDigit()
        .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
    }

    private func row(_ icon: String, _ colour: Color, _ name: String, _ value: String) -> some View {
        HStack(spacing: 12) {
            Tile280(icon: icon, colour: colour, side: 27)
            Text(name)
            Spacer(minLength: 4)
            Text(value).foregroundStyle(.secondary).monospacedDigit()
        }
        .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
    }

    static func icon(_ l: RaceLeg) -> String {
        switch l { case .swim: return "figure.pool.swim"; case .bike: return "bicycle"; case .run: return "figure.run"; default: return "arrow.left.arrow.right" }
    }
    static func colour(_ l: RaceLeg) -> Color {
        switch l { case .swim: return Theme.sportInk("swim"); case .bike: return Theme.sportInk("bike"); case .run: return Theme.sportInk("run"); default: return .secondary }
    }
}

/* The small coloured square of Apple's own Settings. */
struct Tile280: View {
    let icon: String, colour: Color, side: CGFloat
    var body: some View {
        RoundedRectangle(cornerRadius: side * 0.23, style: .continuous).fill(colour)
            .frame(width: side, height: side)
            .overlay { Image(systemName: icon).font(.system(size: side * 0.55, weight: .medium)).foregroundStyle(.white) }
    }
}

struct RaceKit280: View {
    @ObservedObject private var shelf = ShelfStore.shared
    let race: RaceInfo
    @State private var editing = false
    var body: some View {
        let list = shelf.value(RaceChecklist.self, for: RaceKeys.checklist(race.day)) ?? .starting
        List {
            ForEach(RaceKitGroup.allCases, id: \.self) { g in
                Section(g.word) {
                    ForEach(list.ordered.filter { $0.group == g }) { item in
                        Button { shelf.set(list.toggled(item.id), for: RaceKeys.checklist(race.day)) } label: {
                            HStack(spacing: 12) {
                                Image(systemName: item.packed ? "checkmark.circle.fill" : "circle").font(.title3)
                                    .foregroundStyle(item.packed ? Theme.mainButton : Color.secondary)
                                Text(item.name).foregroundStyle(Color.primary)
                            }
                        }
                        .listRowInsets(EdgeInsets(top: 3, leading: 16, bottom: 3, trailing: 16))
                    }
                }
            }
        }
        .listSectionSpacing(6)
        .contentMargins(.top, 4, for: .scrollContent)
        .environment(\.defaultMinListRowHeight, 34)
        .navigationTitle("Kit, \(list.packedCount) of \(list.items.count) packed").navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Edit") { editing = true } }
        .sheet(isPresented: $editing) { RaceChecklistEdit(race: race) }
    }
}

struct RaceFood280: View {
    @ObservedObject private var shelf = ShelfStore.shared
    let race: RaceInfo
    @State private var editing = false
    var body: some View {
        let f = shelf.value(RaceFuel.self, for: RaceKeys.fuel(race.day)) ?? RaceFuel()
        let p = shelf.value(RacePacing.self, for: RaceKeys.pacing(race.day)) ?? RacePacing()
        List {
            ForEach(RaceFuelLeg.allCases, id: \.self) { leg in
                Section {
                    ForEach(f.rows.filter { $0.leg == leg }) { r in
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(r.what)
                                if !r.when.isEmpty { Text(r.when).font(.footnote).foregroundStyle(.secondary) }
                            }
                            Spacer()
                            Text("\(r.carbs) g").foregroundStyle(.secondary).monospacedDigit()
                        }
                    }
                } header: {
                    HStack {
                        Text(leg.word); Spacer()
                        Text("\(f.grams(leg)) g" + (leg == .before ? "" : f.gramsPerHour(leg, pacing: p).map { " \u{00B7} \($0) g an hour" } ?? ""))
                    }
                }
            }
        }
        .listSectionSpacing(6)
        .contentMargins(.top, 4, for: .scrollContent)
        .environment(\.defaultMinListRowHeight, 34)
        .navigationTitle("Food and drink").navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Edit") { editing = true } }
        .sheet(isPresented: $editing) { RaceFuelEdit(race: race) }
    }
}
