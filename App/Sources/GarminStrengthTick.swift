import Foundation
import WorkoutCore

/*
 * 2.53 "Mark it done by itself": a planned run, ride, swim or brick still open is marked done by itself
 * from the Garmin activity of that day, with the watch's time, distance and average pulse — on any
 * device where his Garmin key is saved. Strength as since 2.17. Which activity marks which session is
 * Core's rule (GarminMark): the same day, the same sport, a plausible length, one activity for one session.
 *
 * (The name is from 2.17, when only strength was ticked; Today and the app's start call it by that name.)
 *
 * Runs when the app comes to the front and when Today appears, after the neighbours' tick (Workout
 * Companion comes first). It never holds Today up: the read runs beside the screen. Asks Garmin at
 * most once in 10 minutes, and only when a session is still open in the last five weeks — so the days
 * he trained while away are marked when he comes back.
 *
 * Never twice: the activity's id is kept in the log itself ("garmin:<id>"), which travels through
 * iCloud, so no device uses it again. That source is also the record of every automatic mark:
 * "Marked from Garmin · Undo" on Today and the "Since yesterday" card read it. A session that ever
 * had a log (also one he took back with Undo or "Not done after all"), one marked missed, and one
 * whose day is still to come are never marked. No key, a refused key or no answer: nothing is
 * marked and nothing breaks; Settings › Connections says why. Nothing is written to Garmin.
 *
 * Fix round after the second reviewer: a look that got no answer is settled too, and the coming-back
 * card says so (14b); a session the lighter days turned into rest that he did all the same is brought
 * back at the watch's length and marked (10b, GarminMark.rested / bringBack).
 */
@MainActor
enum GarminStrengthTick {
    private static let lastKey = "garmin.strengthTick.lastTried"
    private static let readEvery: TimeInterval = 10 * 60
    private static var running = false

    /*
     * 2.53, joined at the merge: the lighter days after a break (SuggestionKeeper.refreshBack) wait for this.
     * What he trained while away must be marked before the app decides he was away — otherwise ten days of
     * training with the watch and a closed app would read as a break. Settled = no Garmin key here, or a
     * look at Garmin ended (with or without an answer) in the last 15 minutes.
     */
    private static var lastSettled: Date?
    /*
     * Fix round (14b): the last look ended WITHOUT an answer (no internet, Garmin down, its key refused).
     * It is settled all the same — before, it never was, so the card said "…when iCloud and your watch have
     * caught up" for good and the question about the days away was never asked. The coming-back card reads
     * this and says "Garmin did not answer." with its button "Make the days lighter now".
     */
    private(set) static var lastLookFailed = false
    /*
     * Fix round 2: "Garmin did not answer" is true only while a Garmin key is saved here. Before, the line
     * stayed for good after he removed the key in Settings: no look runs without a key, so nothing ever
     * cleared it, and the lighter days were never made by themselves until the app was started anew.
     * A later look that is answered clears it too (in `run`).
     */
    static var silentForBack: Bool {
        guard GarminKey.isSaved else { lastLookFailed = false; return false }
        return lastLookFailed
    }
    static var settledForBack: Bool {
        guard GarminKey.isSaved else { return true }
        guard let at = lastSettled else { return false }
        // A look without an answer stays settled until one is answered (the card then says "Garmin did not answer."
        // and keeps asking, once a minute at most) — so the card and the question do not come and go.
        if silentForBack { return true }
        let age = Date().timeIntervalSince(at)
        return age >= 0 && age < 15 * 60
    }

    static func run(store: Store) async {
        // 2.54: today's and yesterday's watch workouts for "Offer it on Today" — beside this, never waited for.
        Task { await WatchExtraReader.shared.readIfDue(today: store.today) }
        guard !running, GarminKey.isSaved, store.book != nil else { return }
        // Whatever the outcome, the coming-back card looks again: settled or still waiting for the watch.
        defer { SuggestionKeeper.shared.refreshBack() }
        guard store.canLog else { lastSettled = Date(); lastLookFailed = false; return }
        // Nothing open in the last five weeks, and nothing the lighter days rested: nothing the watch could mark.
        let restedDays = store.book.map { GarminMark.rested(in: $0, today: store.today, oldest: PlanView.addDays(store.today, -(GarminMark.daysBack - 1))).map(\.day) } ?? []
        guard let first = GarminMark.firstDay(open: open(store).map(\.day) + restedDays, today: store.today) else {
            lastSettled = Date(); lastLookFailed = false
            return
        }
        if !GarminKey.isFake, let last = UserDefaults.standard.object(forKey: lastKey) as? Date,
           Date().timeIntervalSince(last) < readEvery, Date() >= last { lastSettled = last; lastLookFailed = false; return }
        running = true
        defer { running = false }
        let day = store.today
        let list: [GarminActivitySummary]
        if GarminKey.isFake {
            list = invented(for: open(store).filter { $0.day == day }, day: day,
                            everySport: ProcessInfo.processInfo.environment["AMSWS_FAKE_GARMIN_MARK"] != nil)
        } else {
            do { list = try await GarminClient.shared.activities(from: first, to: day) } catch is CancellationError {
                return   // cut off is not "no answer"
            } catch {
                GarminRecent.shared.failed()
                lastSettled = Date()
                lastLookFailed = true
                return
            }
        }
        lastLookFailed = false
        // Only an answer counts as "asked": with no internet the next look at Today tries again.
        UserDefaults.standard.set(Date(), forKey: lastKey)
        GarminRecent.shared.keep(list, from: first, to: day)
        // This device first hears what the others did (he may have taken a mark back on another one): a short
        // wait for iCloud, beside the screen. If iCloud does not answer, the marks are made all the same — when
        // the copies meet, his own "Not done after all" or Missed stands over a watch's mark (LogMerge).
        if !GarminKey.isFake {
            for _ in 0..<30 where !hasMet(store) { try? await Task.sleep(nanoseconds: 500_000_000) }
        }
        // Read again after the wait: something may have been logged meanwhile.
        guard store.canLog else { lastSettled = Date(); return }
        let marks = GarminMark.marks(open: open(store), activities: list, used: used(store), today: store.today)
        for mark in marks {
            // One at a time, with a breath between them, so many marks after a break never hold Today up.
            await Task.yield()
            guard store.canLog, let w = store.workout(mark.key), !w.logged, !store.isWaiting(w.key),
                  !GarminMark.ids(inSource: mark.source).contains(where: used(store).contains),
                  let entry = GarminMark.entry(for: mark, sport: w.discipline.id) else { continue }
            store.log(w, entry)
        }
        // Fix round (10b): a session the lighter days turned into rest that he did all the same. After the open
        // sessions have taken their activities, an activity of its day and sport brings it back into the plan at
        // the watch's length, and it is marked like any other ("Marked from Garmin … Undo" on Today).
        if store.canChangePlan, let book = store.book {
            let oldest = PlanView.addDays(store.today, -(GarminMark.daysBack - 1))
            let taken = used(store).union(marks.flatMap { GarminMark.ids(inSource: $0.source) })
            let rested = GarminMark.rested(in: book, today: store.today, oldest: oldest).filter { !store.isWaiting($0.key) }
            for mark in GarminMark.marks(open: rested, activities: list, used: taken, today: store.today) {
                await Task.yield()
                guard store.canLog, store.canChangePlan,
                      !GarminMark.ids(inSource: mark.source).contains(where: used(store).contains),
                      store.changeByTheApp({ book in try GarminMark.bringBack(mark, in: &book) != nil }),
                      let w = store.workout(mark.key), GarminMark.sports.contains(w.discipline.id), !w.logged, !store.isWaiting(w.key),
                      let entry = GarminMark.entry(for: mark, sport: w.discipline.id) else { continue }
                store.log(w, entry)
            }
        }
        // Garmin answered and its sessions are marked: the lighter days after a break may be worked out now.
        lastSettled = Date()
    }

    /*
     * The activities no mark may take: those a session's log already holds, and (2.54) those he counted as an
     * extra workout — so a session added to that day later is never marked from the same watch workout.
     */
    private static func used(_ store: Store) -> Set<Int> {
        NeighbourRules.garminIdsUsed(store.displayed).union(WatchExtra.ids(inExtras: store.allExtras))
    }

    /* Asked by the coming-back card while it waits for the watch: look now (no more than the usual once in ten minutes). */
    private static var lastKick: Date?
    static func kick(_ store: Store) {
        guard !running, GarminKey.isSaved else { return }
        // At most once a minute: with no internet every look ends unsettled, and must not ask again at once.
        if let at = lastKick, Date().timeIntervalSince(at) < 60, Date() >= at { return }
        lastKick = Date()
        Task { await run(store: store) }
    }

    /* iCloud is not in use here, or this device met it in the last ten minutes. */
    private static func hasMet(_ store: Store) -> Bool {
        guard store.cloud.root != nil else { return true }
        guard let met = store.cloud.lastMet else { return false }
        return Date().timeIntervalSince(met) < 600
    }

    /* The sessions an activity may still mark: today and the five weeks before. */
    private static func open(_ store: Store) -> [GarminMark.Session] {
        let day = store.today
        let oldest = PlanView.addDays(day, -(GarminMark.daysBack - 1))
        let book = store.book
        return store.displayed.filter {
            GarminMark.open($0, everLogged: book?.everLogged($0.key) ?? false, waiting: store.isWaiting($0.key), today: day, oldest: oldest)
        }.map { w in
            GarminMark.Session(key: w.key, day: w.dayKey, sport: w.discipline.id,
                               plannedSeconds: store.mapping.flatMap { Plan.plannedSeconds(w, $0) }, row: w.row)
        }
    }

    /*
     * AMSWS_FAKE_GARMIN: no network, no key — one invented strength activity of today, 40 minutes, as since 2.17.
     * With AMSWS_FAKE_GARMIN_MARK as well: an invented activity for each of today's open sessions, whatever the sport.
     */
    private static func invented(for sessions: [GarminMark.Session], day: String, everySport: Bool) -> [GarminActivitySummary] {
        var out: [GarminActivitySummary] = []
        var id = 917_001
        guard everySport else {
            return [GarminActivitySummary(id: id, name: "Strength", typeKey: "strength_training", day: day, startGMT: Date(), seconds: 40 * 60)]
        }
        func add(_ type: String, _ minutes: Double, km: Double?, hr: Double?) {
            out.append(GarminActivitySummary(id: id, name: type, typeKey: type, day: day, startGMT: Date().addingTimeInterval(Double(out.count) * 60),
                                             seconds: minutes * 60, metres: km.map { $0 * 1000 }, avgHr: hr))
            id += 1
        }
        for s in sessions {
            let planned = (s.plannedSeconds ?? 2400) / 60
            switch s.sport {
            case "strength": add("strength_training", 40, km: nil, hr: nil)
            case "run": add("running", max(12, planned - 2), km: max(12, planned - 2) / 5.6, hr: 141)
            case "bike": add("indoor_cycling", max(12, planned + 3), km: max(12, planned + 3) * 0.45, hr: 128)
            case "swim": add("lap_swimming", max(12, planned - 4), km: 1.5, hr: 119)
            case "brick":
                add("cycling", max(10, planned * 0.7), km: planned * 0.7 * 0.45, hr: 131)
                add("running", max(10, planned * 0.3), km: planned * 0.3 / 5.6, hr: 149)
            default: break
            }
        }
        if out.isEmpty { add("strength_training", 40, km: nil, hr: nil) }
        return out
    }
}

/*
 * What Garmin last listed, kept in memory only (numbers, never the key): the log form fills a session
 * that is still open with the watch's numbers from it, without asking Garmin again.
 */
@MainActor
final class GarminRecent: ObservableObject {
    static let shared = GarminRecent()

    @Published private(set) var activities: [GarminActivitySummary] = []
    /* The last read for marking did not get an answer (Settings › Connections says why). */
    @Published private(set) var lastReadFailed = false

    func keep(_ list: [GarminActivitySummary], from: String, to: String) {
        activities = list; lastReadFailed = false
    }
    func failed() { lastReadFailed = true }
    func forget() { activities = []; lastReadFailed = false }

    /*
     * The watch's activity for one session that is still open: the same day and sport, not used by another
     * session, the closest in length. Read from what is kept; one small read of that day when nothing kept fits.
     */
    func activity(for w: Workout, plannedSeconds: Double?, used: Set<Int>, today: String) async -> GarminActivitySummary? {
        guard GarminKey.isSaved, w.dayKey <= today, ["run", "bike", "swim", "strength"].contains(w.discipline.id) else { return nil }
        func fits(_ list: [GarminActivitySummary]) -> [GarminActivitySummary] {
            list.filter { $0.day == w.dayKey && !used.contains($0.id) && $0.seconds >= 60
                && GarminActivity.family(ofGarmin: $0.typeKey) == w.discipline.id }
        }
        var found = fits(activities)
        // Nothing kept for it (the watch may have sent the activity only a minute ago): one small read of that day.
        if found.isEmpty, !GarminKey.isFake, let read = try? await GarminClient.shared.activities(from: w.dayKey, to: w.dayKey) {
            found = fits(read)
        }
        let target = plannedSeconds ?? 0
        return found.min { abs($0.seconds - target) < abs($1.seconds - target) }
    }
}
