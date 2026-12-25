import SwiftUI
import WorkoutCore

/*
 * 2.33 (his ask, 1 Dec 2026): every done session and extra as one table, like a
 * spreadsheet — times, effort, pulse, where it came from, the whole comment and
 * its pictures. The header row stays put while the rows move; on a narrow screen
 * the table scrolls sideways too. A tap on a row opens it.
 * 2.34 (his ask, "add the normal Excel functionality"): tap a heading to sort (again
 * to reverse), search, a sport filter, a totals row pinned at the foot, and an Excel
 * button that hands a real .xlsx of exactly what is shown to the share sheet.
 */
struct DoneTablePage: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var path: [String] = []
    @State private var openExtra: ExtraSummary?
    @State private var search = ""
    @State private var sport: DoneTable.Sport = .all
    @State private var sortBy: DoneTable.Column = .date
    @State private var ascending = false
    @State private var excelFile: URL?
    @FocusState private var searching: Bool

    private struct Col { let title: String; let width: CGFloat; let column: DoneTable.Column? }
    private let cols: [Col] = [
        .init(title: "Date", width: 112, column: .date), .init(title: "Sport", width: 130, column: .sport),
        .init(title: "Session", width: 250, column: .session), .init(title: "Planned", width: 84, column: .planned),
        .init(title: "Time", width: 84, column: .time), .init(title: "Distance", width: 92, column: .distance),
        .init(title: "Pulse", width: 70, column: .pulse), .init(title: "Effort", width: 74, column: .effort),
        .init(title: "From", width: 160, column: .from), .init(title: "Notes", width: 300, column: .notes),
        .init(title: "Photos", width: 116, column: nil),
    ]

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if let view = store.view {
                    let all = DoneTable.rows(view)
                    let shown = DoneTable.sort(DoneTable.filter(all, search: search, sport: sport), by: sortBy, ascending: ascending)
                    VStack(alignment: .leading, spacing: 8) {
                        tools(shown)
                            .padding(.horizontal, 16)
                        Text(summary(shown.count, of: all.count)).font(.footnote).foregroundStyle(Theme.secondary)
                            .padding(.horizontal, 16)
                            .accessibilityIdentifier("done-table-summary")
                        if all.isEmpty {
                            Text("Nothing done yet.").font(.callout).foregroundStyle(Theme.secondary).padding(16)
                            Spacer()
                        } else {
                            table(shown)
                        }
                    }
                } else {
                    EmptyWorkbook()
                }
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Done sessions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("done-table-close")
                }
            }
            .navigationDestination(for: String.self) { key in SessionView(key: key) }
            .sheet(item: $openExtra) { x in ExtraDetailView(extra: x).environmentObject(store) }
            .sheet(item: $excelFile) { url in ShareSheet(items: [url]) }
        }
        .accessibilityIdentifier("done-table")
    }

    // MARK: Search, sport filter, Excel

    private func tools(_ shown: [DoneTable.Row]) -> some View {
        let field = HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Theme.secondary)
            TextField("Search the table", text: $search)
                .textFieldStyle(.plain)
                .focused($searching)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .accessibilityIdentifier("done-table-search")
            if !search.isEmpty {
                Button("Clear") { search = "" }.settingsButton(tint: Theme.plan)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(Theme.plan.opacity(searching ? 0.9 : 0.35), lineWidth: searching ? 2 : 1))
        let buttons = HStack(spacing: 8) {
            Menu {
                Picker("Sport", selection: $sport) {
                    ForEach(DoneTable.Sport.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
            } label: {
                Label(sport.rawValue, systemImage: "line.3.horizontal.decrease.circle")
            }
            .settingsButton(tint: Theme.plan, filled: sport != .all)
            .accessibilityIdentifier("done-table-sport")
            Button { excelFile = writeExcel(shown) } label: {
                Label("Excel", systemImage: "square.and.arrow.up")
            }
            .settingsButton(tint: Theme.today, filled: true)
            .disabled(shown.isEmpty)
            .accessibilityIdentifier("done-table-excel")
        }
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { field.frame(maxWidth: 420); buttons; Spacer(minLength: 0) }
            VStack(alignment: .leading, spacing: 8) { field; buttons }
        }
    }

    private func summary(_ shown: Int, of all: Int) -> String {
        let count = shown == all ? "\(all) row\(all == 1 ? "" : "s")" : "\(shown) of \(all) rows"
        return count + " · sorted by \(sortBy.rawValue), \(DoneTable.sortWords(sortBy, ascending: ascending))"
            + HereWords253.here(" · tap a heading to sort, a row to open it")
    }

    private func writeExcel(_ rows: [DoneTable.Row]) -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Done sessions \(store.today).xlsx")
        do { try DoneTable.xlsx(rows).write(to: url, options: .atomic); return url } catch { return nil }
    }

    // MARK: The table

    private func table(_ rows: [DoneTable.Row]) -> some View {
        ScrollView([.horizontal, .vertical]) {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders, .sectionFooters]) {
                Section {
                    if rows.isEmpty {
                        Text("No row matches.").font(.callout).foregroundStyle(Theme.secondary).padding(12)
                    }
                    ForEach(Array(rows.enumerated()), id: \.element.id) { n, row in
                        Button { open(row) } label: { line(row, n) }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("done-table-row-\(n)")
                    }
                } header: {
                    header
                } footer: {
                    totals(DoneTable.totals(rows))
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 24)
        }
    }

    private var header: some View {
        HStack(spacing: 0) {
            ForEach(cols, id: \.title) { c in
                if let column = c.column {
                    Button { tapHeading(column) } label: {
                        HStack(spacing: 4) {
                            Text(c.title.uppercased()).font(.caption.weight(.bold)).tracking(0.6)
                            if sortBy == column {
                                Image(systemName: ascending ? "chevron.up" : "chevron.down")
                                    .font(.caption2.weight(.bold))
                            }
                        }
                        .foregroundStyle(Theme.plan)
                        .frame(width: c.width, alignment: .leading)
                        .padding(.horizontal, 6).padding(.vertical, 8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("done-table-head-\(c.title.lowercased())")
                } else {
                    Text(c.title.uppercased()).font(.caption.weight(.bold)).tracking(0.6)
                        .foregroundStyle(Theme.secondary)
                        .frame(width: c.width, alignment: .leading)
                        .padding(.horizontal, 6).padding(.vertical, 8)
                }
            }
        }
        .background(Theme.surface2)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.border).frame(height: 0.5) }
    }

    /* Tap a heading: sort by it (dates and numbers start highest/newest, words A to Z); tap again: reverse. */
    private func tapHeading(_ c: DoneTable.Column) {
        if sortBy == c { ascending.toggle() } else { sortBy = c; ascending = !(c == .date || c.isNumber) }
    }

    private func totals(_ t: DoneTable.Totals) -> some View {
        func minutes(_ m: Double) -> String { m > 0 ? formatDuration(m * 60) : "" }
        let values: [String] = [
            "Total", "\(t.rows) row\(t.rows == 1 ? "" : "s")", "",
            minutes(t.plannedMin), minutes(t.minutes), t.km > 0 ? String(format: "%.1f km", t.km) : "",
            t.pulse.map { "avg " + String(format: "%.0f", $0) } ?? "", t.effort.map { "avg " + String(format: "%.1f", $0) } ?? "",
            "", "", "",
        ]
        return HStack(spacing: 0) {
            ForEach(Array(cols.enumerated()), id: \.offset) { i, c in
                Text(values[i])
                    .font(.callout.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(Theme.plan)
                    .lineLimit(1)
                    .frame(width: c.width, alignment: .leading)
                    .padding(.horizontal, 6)
            }
        }
        .padding(.vertical, 8)
        .background(Theme.plan.opacity(0.12).background(Theme.bg))
        .overlay(alignment: .top) { Rectangle().fill(Theme.plan.opacity(0.5)).frame(height: 1) }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("done-table-totals")
    }

    private func line(_ r: DoneTable.Row, _ n: Int) -> some View {
        let shots = PhotoStore.shared.photos(for: owner(r))
        return HStack(alignment: .top, spacing: 0) {
            cell(Dates.short(r.dayKey), 0)
            cell(r.sport, 1, colour: Theme.sportInk(r.sportId), bold: true)
            cell(r.title.bikeWords, 2)
            cell(r.planned, 3, colour: Theme.secondary)
            cell(r.time, 4)
            cell(r.distance, 5)
            cell(r.pulse, 6)
            cell(r.effort, 7)
            cell(r.from, 8, colour: Theme.today)
            cell(r.notes, 9, colour: Theme.secondary)
            HStack(spacing: 4) {
                ForEach(shots.prefix(3)) { MicroThumb(id: $0.id) }
                if shots.count > 3 { Text("+\(shots.count - 3)").font(.caption).foregroundStyle(Theme.secondary) }
                if shots.isEmpty { Text("–").font(.callout).foregroundStyle(Theme.secondary) }
            }
            .frame(width: cols[10].width, alignment: .leading)
            .padding(.horizontal, 6)
        }
        .padding(.vertical, 7)
        .background(n % 2 == 1 ? Theme.surface : Color.clear)
        .contentShape(Rectangle())
    }

    private func cell(_ text: String, _ i: Int, colour: Color = Theme.text, bold: Bool = false) -> some View {
        Text(text.isEmpty ? "–" : text)
            .font(.callout.weight(bold ? .semibold : .regular))
            .foregroundStyle(text.isEmpty ? Theme.secondary : colour)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: cols[i].width, alignment: .leading)
            .padding(.horizontal, 6)
    }

    private func owner(_ r: DoneTable.Row) -> PhotoOwner {
        if let key = r.sessionKey, let w = store.workout(key) { return PhotoOwner(w) }
        if let id = r.extraId, let x = store.view?.extras.first(where: { $0.id == id }) { return PhotoOwner(extra: x) }
        return PhotoOwner(extra: ExtraSummary(id: r.id, dayKey: r.dayKey, activity: "", label: "", what: "", minutes: nil,
                                              isTraining: false, pending: false))
    }

    private func open(_ r: DoneTable.Row) {
        if let key = r.sessionKey { path.append(key) }
        else if let id = r.extraId { openExtra = store.view?.extras.first { $0.id == id } }
    }
}
