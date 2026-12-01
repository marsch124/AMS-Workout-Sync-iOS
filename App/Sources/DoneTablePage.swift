import SwiftUI
import WorkoutCore

/*
 * 2.33 (his ask, 1 Dec 2026): every done session and extra as one table, like a
 * spreadsheet — times, effort, pulse, where it came from, the whole comment and
 * its pictures. Newest first. The header row stays put while the rows move; on a
 * narrow screen the table scrolls sideways too. A tap on a row opens it.
 */
struct DoneTablePage: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var path: [String] = []
    @State private var openExtra: ExtraSummary?

    private struct Column { let title: String; let width: CGFloat }
    private let columns: [Column] = [
        .init(title: "Date", width: 112), .init(title: "Sport", width: 130), .init(title: "Session", width: 250),
        .init(title: "Planned", width: 74), .init(title: "Time", width: 74), .init(title: "Distance", width: 82),
        .init(title: "Pulse", width: 60), .init(title: "Effort", width: 60), .init(title: "From", width: 150),
        .init(title: "Notes", width: 300), .init(title: "Photos", width: 116),
    ]

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if let view = store.view {
                    let rows = DoneTable.rows(view)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(summary(rows)).font(.footnote).foregroundStyle(Theme.secondary)
                            .padding(.horizontal, 16)
                        if rows.isEmpty {
                            Text("Nothing recorded yet.").font(.callout).foregroundStyle(Theme.secondary)
                                .padding(16)
                            Spacer()
                        } else {
                            table(rows)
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
        }
        .accessibilityIdentifier("done-table")
    }

    private func summary(_ rows: [DoneTable.Row]) -> String {
        let extras = rows.filter { $0.extraId != nil }.count
        let sessions = rows.count - extras
        return "\(sessions) done session\(sessions == 1 ? "" : "s")" + (extras > 0 ? " · \(extras) extra\(extras == 1 ? "" : "s")" : "")
            + " · newest first · tap a row to open it"
    }

    private func table(_ rows: [DoneTable.Row]) -> some View {
        ScrollView([.horizontal, .vertical]) {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                Section {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { n, row in
                        Button { open(row) } label: { line(row, n) }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("done-table-row-\(n)")
                    }
                } header: {
                    header
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 32)
        }
    }

    private var header: some View {
        HStack(spacing: 0) {
            ForEach(columns, id: \.title) { c in
                Text(c.title.uppercased())
                    .font(.caption.weight(.bold)).tracking(0.6)
                    .foregroundStyle(Theme.plan)
                    .frame(width: c.width, alignment: .leading)
                    .padding(.horizontal, 6)
            }
        }
        .padding(.vertical, 8)
        .background(Theme.surface2)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.border).frame(height: 0.5) }
    }

    private func line(_ r: DoneTable.Row, _ n: Int) -> some View {
        let shots = PhotoStore.shared.photos(for: owner(r))
        return HStack(alignment: .top, spacing: 0) {
            cell(Dates.short(r.dayKey), 0)
            cell(r.sport, 1, colour: Theme.sportInk(r.sportId), bold: true)
            cell(r.title, 2)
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
            .frame(width: columns[10].width, alignment: .leading)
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
            .frame(width: columns[i].width, alignment: .leading)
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
