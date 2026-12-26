import SwiftUI
import WorkoutCore

/* Today's way to a whole day (a session's page goes by its key alone, a String). */
struct DayRoute263: Hashable { let day: String }

/*
 * 2.63 (his ask, 26 Dec 2026: "I thought pressing a day would open the day and show all workouts for that day"):
 * a tap on a day in This week opens this page — every workout of that day, planned and extra, as cards;
 * a tap on a card opens it. A day with nothing says so.
 */
struct DayPage263: View {
    let day: String
    @EnvironmentObject var store: Store
    @ObservedObject private var photos = PhotoStore.shared
    @State private var openExtra: ExtraSummary?

    var body: some View {
        ScrollView {
            if let view = store.view {
                let all = view.forDay(day)
                let training = all.filter { $0.discipline.id != "rest" }
                let extras = view.extras(on: day)
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(training) { w in
                        let shots = Array(photos.photos(for: PhotoOwner(w)).prefix(3))
                        ZStack(alignment: .bottomTrailing) {
                            NavigationLink(value: w.key) {
                                SessionCard(workout: w, mapping: view.mapping, cornerRoom: room(shots.count),
                                            cornerHeight: shots.isEmpty ? 0 : MicroThumb.side, isToday: day == store.today, factsOnTop: true)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("day-session-\(w.dayKey)-\(w.discipline.id)")
                            corner(shots.map(\.id))
                        }
                        .takesPhotos(for: w)
                    }
                    if !extras.isEmpty {
                        if !training.isEmpty { SectionHeading(text: "Extra, outside the plan") }
                        ForEach(extras) { x in
                            let shots = Array(photos.photos(for: PhotoOwner(extra: x)).prefix(3))
                            ZStack(alignment: .bottomTrailing) {
                                Button { openExtra = x } label: {
                                    ExtraCard(extra: x, cornerRoom: room(shots.count), cornerHeight: shots.isEmpty ? 0 : MicroThumb.side)
                                }
                                .buttonStyle(.plain)
                                corner(shots.map(\.id))
                            }
                            .takesPhotos(for: x)
                        }
                    }
                    if training.isEmpty, extras.isEmpty {
                        RestCard(text: all.first.map(\.title) ?? "Nothing planned")
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("day-rest")
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 8)
            } else {
                Text("No plan is open.").foregroundStyle(Theme.secondary).padding(32)
            }
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle(Dates.long(day))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $openExtra) { x in ExtraDetailView(extra: x).environmentObject(store) }
        .accessibilityIdentifier("day-page")
    }

    private func room(_ n: Int) -> CGFloat { n == 0 ? 0 : CGFloat(n) * 36 + 4 }

    @ViewBuilder private func corner(_ ids: [String]) -> some View {
        if !ids.isEmpty {
            HStack(spacing: 6) { ForEach(ids, id: \.self) { MicroThumb(id: $0) } }
                .padding(14)
                .allowsHitTesting(false)
        }
    }
}
