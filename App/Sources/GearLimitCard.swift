import SwiftUI
import WorkoutCore

/*
 * Today: shoes or a bike in use past the limit he set (2.30, his pick of idea 1).
 * Gentle: the Shoes and bikes slate, no red; Open goes to its own page, and
 * "Remind me at … km" puts it away until the next hundred.
 */
struct GearLimitCard: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared

    var body: some View {
        #if DEBUG
        let _ = seedForPicture()
        #endif
        let items = shelf.keys(prefix: "gear/").compactMap { shelf.value(GearItem.self, for: $0) }
            .sorted { $0.name.lowercased() < $1.name.lowercased() }
        let due = GearLimitNote.due(items, store.gearCounted, remindAt: { shelf.value(Double.self, for: GearLimitNote.key($0)) })
        ForEach(Array(due.enumerated()), id: \.element.0.id) { n, pair in
            card(pair.0, km: pair.1, n)
        }
    }

    private func card(_ item: GearItem, km: Double, _ n: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                GearPhotoView(item: item, round: true, height: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(item.name) passed \(PlanNumbers.figure(item.limitKm ?? 0)) km")
                        .font(.headline).foregroundStyle(Theme.text)
                    Text(GearLimitNote.line(item, km: km)).font(.subheadline).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: 10) {
                NavigationLink { GearDetailPage(id: item.id) } label: {
                    Text("Open").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 16).frame(minHeight: 34)
                        .background(Capsule().fill(GearLook.fill))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("gear-limit-open-\(n)")
                Button("Remind me at \(PlanNumbers.figure(GearLimitNote.remindAt(km))) km") {
                    _ = shelf.set(GearLimitNote.remindAt(km), for: GearLimitNote.key(item.id))
                }
                .font(.subheadline.weight(.semibold)).buttonStyle(.plain).foregroundStyle(GearLook.ink)
                .frame(minHeight: 34)
                .accessibilityIdentifier("gear-limit-later-\(n)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(GearLook.tile))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gear-limit-card-\(n)")
    }

    #if DEBUG
    /* AMSWS_GEAR_LIMIT=1: one invented pair past its limit, for a picture or a screen test. */
    private func seedForPicture() {
        guard ProcessInfo.processInfo.environment["AMSWS_GEAR_LIMIT"] != nil, shelf.keys(prefix: "gear/").isEmpty else { return }
        let item = GearItem(id: "g-limit", name: "Blue runners", kind: .shoes, since: PlanView.addDays(store.today, -200), startKm: 712, limitKm: 700)
        DispatchQueue.main.async { _ = shelf.set(item, for: "gear/" + item.id) }
    }
    #endif
}
