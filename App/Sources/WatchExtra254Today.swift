import SwiftUI
import WorkoutCore

/*
 * 2.54 "Offer it on Today" (his pick, 25 Dec 2026), right under "Marked from Garmin":
 *
 *   "Your watch recorded a ride, 45m. It is not in your plan."   [Count it as an extra]  [Not this one]
 *
 * for a watch workout of today or yesterday that matches no session of the plan and no extra — exactly
 * the ones Body shows on its plate "Not in your plan and not among your extras for this day." (the
 * matching is BodyTap's; the rule is Core's WatchExtra).
 *
 *   Count it as an extra   an extra workout of that day with the watch's own numbers. Then the line says
 *                          "Counted as an extra workout: Fri bike, 45m · 18.2 km · pulse 124." with Undo.
 *   Not this one           puts the offer away for that workout for good, on every device.
 *   Undo                   takes the extra out again; the offer does not come back.
 *
 * Two or more at once are ONE line with "Show them" and the list behind it, as "Marked from Garmin" does.
 *
 * Never twice: the extra is named after the watch workout's own id, so the iPhone and the iPad pressing
 * Count it at the same moment end with one extra. Both answers live in the plan itself (the extra, and
 * the plan's "taken out" mark), so every device shows the same and an older app carries them untouched.
 *
 * No Garmin key, no internet, Garmin slow or silent: no line, no error, nothing waits — the read runs
 * beside the screen. While he rests or is ill the line is the same and says nothing about it.
 *
 * One hook in TodayView. Nothing to show: no view at all (an empty row would cost Today a gap).
 */

/* Today's and yesterday's watch workouts, kept in memory only (numbers, never the key). */
@MainActor
final class WatchExtraReader: ObservableObject {
    static let shared = WatchExtraReader()

    @Published private(set) var activities: [GarminActivitySummary] = []

    static let readEvery: TimeInterval = 10 * 60
    private var readFor: String?
    private var lastTried: Date?
    private var failed = false
    private var reading = false

    /* AMSWS_WATCH_EXTRA=1 one offer, =2 two (the summary line), =list the list open, =counted the line after Count it. */
    static var sample: String? {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_WATCH_EXTRA"]
        #else
        return nil
        #endif
    }

    /* The key was changed or removed: nothing of the old account stays. */
    func forget() {
        activities = []
        readFor = nil
        lastTried = nil
        failed = false
    }

    /*
     * Called when the app comes to the front and when Today appears (with the watch's marks). At most one
     * read in ten minutes, two minutes after one Garmin did not answer. In a task of its own, so a screen
     * that is laid out twice cannot cut it short (2.20.1).
     */
    func readIfDue(today: String) async {
        await Task { await self.readNow(today: today) }.value
    }

    private func readNow(today: String) async {
        #if DEBUG
        if let sample = Self.sample {
            let invented = Self.invented(sample, today: today)
            if activities != invented { activities = invented }
            return
        }
        #endif
        guard GarminKey.isSaved, !GarminKey.isFake, !reading else { return }
        let now = Date()
        if readFor == today, let last = lastTried, now >= last,
           now.timeIntervalSince(last) < (failed ? GarminMorning.retryAfterFailure : Self.readEvery) { return }
        reading = true
        defer { reading = false }
        let yesterday = PlanView.addDays(today, -1)
        do {
            let list = try await GarminClient.shared.activities(from: yesterday, to: today)
            let mine = list.filter { $0.day == yesterday || $0.day == today }
            if activities != mine { activities = mine }
            failed = false
        } catch {
            // No internet, Garmin slow, its key refused: no line and no error here, and the read is tried again
            // (after 2 minutes). Settings › Connections says what is wrong with Garmin from its own morning read.
            failed = true
        }
        readFor = today
        lastTried = Date()
    }

    #if DEBUG
    static let sampleRide = 954_001

    /* Invented, for pictures and the screen test: an indoor ride of 45 minutes today; with "2" or "list" a run yesterday too. */
    static func invented(_ sample: String, today: String) -> [GarminActivitySummary] {
        guard sample != "counted" else { return [] }
        var out = [GarminActivitySummary(id: sampleRide, name: "Indoor ride", typeKey: "indoor_cycling", day: today,
                                         startGMT: Date(timeIntervalSince1970: 1_800_000_000), seconds: 45 * 60, metres: 18_200, avgHr: 124)]
        if sample == "2" || sample == "list" {
            out.insert(GarminActivitySummary(id: sampleRide + 1, name: "Evening run", typeKey: "running", day: PlanView.addDays(today, -1),
                                             startGMT: Date(timeIntervalSince1970: 1_799_950_000), seconds: 32 * 60, metres: 5_600, avgHr: 138), at: 0)
        }
        return out
    }
    #endif
}

/* What Today and the list behind it show now: read from the plan and from Garmin's list, nothing kept. */
@MainActor
struct WatchExtraNow {
    /* A watch workout counted today (by this device's clock) — with its Undo. */
    struct Counted: Identifiable {
        let id: Int
        let name: String
        let detail: String
        /* False for the invented one of a picture: its Undo only takes the line away. */
        var real = true
        var words: String { detail.isEmpty ? name : "\(name), \(detail)" }
    }

    var offers: [WatchExtra.Offer] = []
    var counted: [Counted] = []
    var isEmpty: Bool { offers.isEmpty && counted.isEmpty }

    static func read(store: Store, activities: [GarminActivitySummary], sampleGone: Bool = false) -> WatchExtraNow {
        var out = WatchExtraNow()
        let sample = WatchExtraReader.sample
        if sample == "counted" {
            if !sampleGone {
                out.counted = [Counted(id: 0, name: TodayActions.name(day: store.today, sport: "Bike"),
                                       detail: WatchExtra.detail(seconds: 45 * 60, km: 18.2, swim: false, hr: 124), real: false)]
            }
            return out
        }
        let extras = store.allExtras
        let book = store.book

        // Counted: read from the plan itself, so the iPad says it too.
        if let book {
            let now = GarminMorning.dayKey(Date())
            let recent = [store.today, PlanView.addDays(store.today, -1)]
            for x in extras {
                // The day it was counted, and only for a workout of today or yesterday: an extra he opens and
                // changes a week later is written again, and must not bring this line and its Undo back.
                guard let id = WatchExtra.activityId(ofRef: x.ref), recent.contains(x.dayKey),
                      let at = WatchExtra.countedAt(id, in: book), GarminMorning.dayKey(at) == now else { continue }
                out.counted.append(Counted(id: id, name: TodayActions.name(day: x.dayKey, sport: x.label),
                                           detail: WatchExtra.detail(seconds: x.seconds, km: Double(x.distance), swim: x.activity == "swim",
                                                                     hr: Double(x.avgHr))))
            }
            out.counted.sort { $0.id < $1.id }
        }

        guard !activities.isEmpty else { return out }
        let today = store.today
        let putAway = book.map { WatchExtra.putAway(in: $0) } ?? []
        if sample != nil {
            // A picture: the invented workouts are offered whatever the invented plan holds that day.
            out.offers = WatchExtra.offers(activities: activities, sessions: [], extras: extras.filter { WatchExtra.activityId(ofRef: $0.ref) != nil },
                                           putAway: putAway, today: today)
            return out
        }
        // Offers: only where he can answer them, and the answer can be kept in the plan.
        guard let book, store.canLog, store.canChangePlan else { return out }
        // Never one a session's log holds, nor one the watch is about to bring a rested session back with (2.53, 10b).
        var used = NeighbourRules.garminIdsUsed(store.displayed)
        let rested = GarminMark.rested(in: book, today: today, oldest: PlanView.addDays(today, -1)).filter { !store.isWaiting($0.key) }
        if !rested.isEmpty {
            used.formUnion(GarminMark.marks(open: rested, activities: activities, used: used, today: today).flatMap { $0.activities.map(\.id) })
        }
        out.offers = WatchExtra.offers(activities: activities, sessions: store.displayed, extras: extras,
                                       putAway: putAway, used: used, today: today)
        return out
    }

    static let notSaved = "That could not be saved just now. Nothing was changed. Try again in a moment."

    /* The three buttons. Each returns false only when the plan could not be saved. */
    static func count(_ offer: WatchExtra.Offer, store: Store) -> Bool {
        if store.changeByTheApp({ book in try WatchExtra.count(offer.activity, in: &book) }) { return true }
        // Nothing written because another device was first, or it was put away meanwhile: that is no failure.
        return settled(offer.id, store: store)
    }

    /* The workout is an extra already, or put away: a press that wrote nothing has nothing left to do. */
    private static func settled(_ id: Int, store: Store) -> Bool {
        WatchExtra.ids(inExtras: store.allExtras).contains(id) || (store.book.map { WatchExtra.putAway(in: $0).contains(id) } ?? false)
    }

    static func putAway(_ id: Int, store: Store) -> Bool {
        if store.changeByTheApp({ book in WatchExtra.putAway(id, in: &book) }) { return true }
        return settled(id, store: store)
    }

    static func undo(_ id: Int, store: Store) -> Bool {
        if store.changeByTheApp({ book in WatchExtra.undo(id, in: &book) }) { return true }
        return store.book != nil && !WatchExtra.ids(inExtras: store.allExtras).contains(id)
    }
}

struct WatchExtra254TodayArea: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var reader = WatchExtraReader.shared
    @State private var listing = false
    @State private var problem: String?
    /* Not this one was just tapped here: one quiet line until he leaves Today or the app, or a new offer appears. */
    @State private var putAwayNote = false
    @Environment(\.scenePhase) private var scenePhase
    /* Watched, so that the "still open" hint goes and comes with I am ill / I feel well again. */
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @State private var sampleGone = false

    var body: some View {
        let now = WatchExtraNow.read(store: store, activities: reader.activities, sampleGone: sampleGone)
        // `listing`: the list stays open while its last line is answered.
        if !now.isEmpty || problem != nil || listing || putAwayNote {
            VStack(alignment: .leading, spacing: 6) {
                if now.offers.count == 1, let offer = now.offers.first {
                    WatchExtraOfferLine(text: WatchExtra.offerWords(offer, today: store.today),
                                        // Not while he rests ill: the plan's sessions are skipped then, and the offer comments on nothing.
                                        hint: IllnessNow.status(keeper)?.0.resting == true ? nil
                                            : WatchExtra.nextDayWords(offer, sessions: store.view?.plan ?? [], today: store.today),
                                        count: { putAwayNote = false; act(WatchExtraNow.count(offer, store: store)) },
                                        away: {
                                            let saved = WatchExtraNow.putAway(offer.id, store: store)
                                            act(saved); putAwayNote = saved
                                        })
                } else if now.offers.count > 1 {
                    WatchExtraLine(text: WatchExtra.offerWords(count: now.offers.count), id: "watch-extra-offers") {
                        Button("Show them") { listing = true }
                            .settingsButton(tint: Theme.plan)
                            .accessibilityIdentifier("watch-extra-look")
                    }
                }
                if now.counted.count == 1, let c = now.counted.first {
                    WatchExtraLine(text: WatchExtra.countedWords(names: [c.words]), id: "watch-extra-counted") {
                        if store.canLog || !c.real {
                            Button("Undo") { undo(c) }
                                .settingsButton(tint: Theme.plan)
                                .accessibilityIdentifier("watch-extra-undo")
                        }
                    }
                } else if now.counted.count > 1 {
                    WatchExtraLine(text: WatchExtra.countedWords(names: now.counted.map(\.name)), id: "watch-extra-counted-all") {
                        Button("Show them") { listing = true }
                            .settingsButton(tint: Theme.plan)
                            .accessibilityIdentifier("watch-extra-counted-look")
                    }
                }
                if putAwayNote {
                    Text(WatchExtra.putAwayWords).font(.footnote).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 12)
                        .accessibilityIdentifier("watch-extra-put-away")
                }
                if let problem {
                    Text(problem).font(.footnote).foregroundStyle(Theme.danger)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 12)
                        .accessibilityIdentifier("watch-extra-problem")
                }
            }
            // What could not be saved belongs to the lines it was said under: when they change (the other device
            // answered, the day turned), the words go.
            // The same for "Put away for good": it speaks of the offer just answered, never of a later one.
            .onChange(of: now.offers.map(\.id)) { old, new in
                problem = nil
                if !Set(new).isSubset(of: Set(old)) { putAwayNote = false }
            }
            .onChange(of: scenePhase) { _, phase in if phase != .active { putAwayNote = false } }
            .onDisappear { putAwayNote = false }
            .onChange(of: now.counted.map(\.id)) { _, _ in problem = nil }
            .sheet(isPresented: $listing) { WatchExtraList().environmentObject(store) }
            #if DEBUG
            .onAppear { if WatchExtraReader.sample == "list" { listing = true } }
            #endif
        }
    }

    private func act(_ saved: Bool) { problem = saved ? nil : WatchExtraNow.notSaved }

    private func undo(_ c: WatchExtraNow.Counted) {
        guard c.real else { sampleGone = true; return }
        act(WatchExtraNow.undo(c.id, store: store))
    }
}

/* The offer: the words, then its two buttons side by side, equally wide. */
private struct WatchExtraOfferLine: View {
    let text: String
    var hint: String? = nil
    let count: () -> Void
    let away: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text)
                .font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("watch-extra-offer")
            if let hint {
                Text(hint).font(.footnote).foregroundStyle(Theme.text.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("watch-extra-next-day")
            }
            WatchExtraButtons(count: count, away: away)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("watch-extra")
    }
}

private struct WatchExtraButtons: View {
    var n: Int?
    let count: () -> Void
    let away: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At the largest text sizes the two stand one above the other, each as wide as the card.
        let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        row {
            // The main button in full colour, the other outlined, equally wide (the Welcome back card's buttons).
            BackButton253(title: WatchExtra.countButton, id: "watch-extra-count" + (n.map { "-\($0)" } ?? ""),
                          filled: true, tint: Theme.mainButton, action: count)
            BackButton253(title: WatchExtra.awayButton, id: "watch-extra-not" + (n.map { "-\($0)" } ?? ""), action: away)
        }
    }
}

/* One line in the look of "Marked from Garmin": the words, then its small button. */
private struct WatchExtraLine<Trailing: View>: View {
    let text: String
    let id: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(text)
                .font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(id)
            trailing()
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
    }
}

/* "Show them": every watch workout outside the plan, each with its own buttons; the counted ones with Undo. */
private struct WatchExtraList: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var reader = WatchExtraReader.shared
    @State private var problem: String?

    var body: some View {
        let now = WatchExtraNow.read(store: store, activities: reader.activities)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Your watch recorded these outside your plan. Count one as an extra workout, or put it away with Not this one.")
                        .font(.footnote).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("watch-extra-list-says")
                    if now.isEmpty {
                        Text("Nothing from your watch is waiting any more.")
                            .font(.subheadline).foregroundStyle(Theme.text)
                            .accessibilityIdentifier("watch-extra-list-empty")
                    }
                    ForEach(Array(now.offers.enumerated()), id: \.element.id) { i, offer in
                        VStack(alignment: .leading, spacing: 6) {
                            row(name: TodayActions.name(day: offer.activity.day, sport: Extras.activity(offer.kind).label),
                                detail: WatchExtra.detail(seconds: offer.activity.seconds, km: offer.activity.metres.map { $0 / 1000 },
                                                          swim: offer.kind == "swim", hr: offer.activity.avgHr))
                                .accessibilityIdentifier("watch-extra-row-\(i)")
                            WatchExtraButtons(n: i,
                                              count: { act(WatchExtraNow.count(offer, store: store)) },
                                              away: { act(WatchExtraNow.putAway(offer.id, store: store)) })
                        }
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
                    }
                    ForEach(Array(now.counted.enumerated()), id: \.element.id) { i, c in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            row(name: c.name, detail: c.detail.isEmpty ? WatchExtra.countedLine : "\(c.detail) \u{00B7} \(WatchExtra.countedLine.lowercased())")
                                .accessibilityIdentifier("watch-extra-counted-row-\(i)")
                            Spacer(minLength: 0)
                            if store.canLog {
                                Button("Undo") { act(WatchExtraNow.undo(c.id, store: store)) }
                                    .settingsButton(tint: Theme.plan)
                                    .accessibilityIdentifier("watch-extra-row-undo-\(i)")
                            }
                        }
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
                    }
                    if let problem {
                        Text(problem).font(.footnote).foregroundStyle(Theme.danger)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("watch-extra-list-problem")
                    }
                }
                .padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("From your watch")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("watch-extra-list-done")
                }
            }
        }
        .accessibilityIdentifier("watch-extra-list")
    }

    private func act(_ saved: Bool) { problem = saved ? nil : WatchExtraNow.notSaved }

    private func row(name: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
            if !detail.isEmpty {
                Text(detail).font(.footnote).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
