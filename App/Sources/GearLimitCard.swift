import SwiftUI
import UIKit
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
                if item.kind != .other {
                    Button("Add to PARAGON") { _ = GearParagon.open(item, km: km) }
                        .font(.subheadline.weight(.semibold)).buttonStyle(.plain).foregroundStyle(GearLook.ink)
                        .padding(.horizontal, 12).frame(minHeight: 34)
                        .overlay(Capsule().stroke(GearLook.ink.opacity(0.6), lineWidth: 1.2))
                        .accessibilityIdentifier("gear-limit-paragon-\(n)")
                }
            }
            HStack {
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


/*
 * Today's run card: "New shoes · 2 of 3" while the pair the run goes to is new
 * (2.32, his pick 3 of the picture: the quietest, words behind a tap).
 */
struct BreakInPill: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared
    let workout: Workout
    @State private var open = false

    var body: some View {
        if workout.discipline.id == "run", !workout.logged, workout.dayKey == store.today,
           let (item, n) = due {
            Text("New shoes \u{00B7} \(n) of \(GearBreakIn.runs)")
                .font(.subheadline.weight(.semibold)).foregroundStyle(GearLook.ink)
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(Capsule().fill(GearLook.tile))
                .contentShape(Capsule())
                .highPriorityGesture(TapGesture().onEnded { open = true })
                .popover(isPresented: $open) {
                    Text("\(item.name) are new. " + GearBreakIn.line(n))
                        .font(.subheadline).foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 300).padding(14)
                        .presentationCompactAdaptation(.popover)
                        .accessibilityIdentifier("breakin-words")
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("breakin-pill")
        }
    }

    private var due: (GearItem, Int)? {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_BREAKIN"] != nil, shelf.keys(prefix: "gear/").isEmpty {
            var red = GearItem(id: "g-red", name: "Red racers", kind: .shoes, since: PlanView.addDays(store.today, -6))
            red.role = .any
            DispatchQueue.main.async { _ = shelf.set(red, for: "gear/" + red.id) }
        }
        #endif
        let items = shelf.keys(prefix: "gear/").compactMap { shelf.value(GearItem.self, for: $0) }
        let id = shelf.value(String.self, for: LogExtrasKeys.key(workout.key, "gear"))
            ?? GearAssign.pick(day: workout.dayKey, sport: "run", hard: GearSession.isHard(workout.planned.intensity), items: items)
        guard let id, let item = items.first(where: { $0.id == id }),
              let n = GearBreakIn.nextRun(item, store.gearCounted) else { return nil }
        return (item, n)
    }
}


/*
 * Worn-out shoes into PARAGON (2.32, his yes to idea 25; never Shopping
 * Companion). PARAGON's own capture link puts one task in its Inbox.
 */
enum GearParagon {
    static func task(_ item: GearItem, km: Double) -> String {
        GearLimitNote.paragonTask(item, limit: PlanNumbers.figure(item.limitKm ?? km))
    }

    static func url(_ item: GearItem, km: Double) -> URL? {
        var c = URLComponents()
        c.scheme = "amspara"; c.host = "capture"
        c.queryItems = [URLQueryItem(name: "text", value: task(item, km: km)), URLQueryItem(name: "target", value: "inbox")]
        return c.url
    }

    @MainActor static func open(_ item: GearItem, km: Double) -> Bool {
        guard let u = url(item, km: km) else { return false }
        UIApplication.shared.open(u)
        return true
    }
}
