import XCTest
@testable import WorkoutCore

/*
 * 2.54 "Offer it on Today": which watch workouts are offered as an extra workout, what Count it, Undo and
 * Not this one write, and that two devices end with ONE extra. Invented data only.
 */
final class WatchExtra254Tests: XCTestCase {
    private let today = "2026-09-16"
    private let yesterday = "2026-09-15"
    private let t0 = 1_789_000_000.0
    private func at(_ s: Double) -> Date { Date(timeIntervalSince1970: t0 + s) }

    private func session(_ key: String, _ sport: String, on d: String? = nil) -> Workout {
        Workout(key: key, sheet: "Weekly Schedules", row: 1, rows: [1],
                date: parseDayKey(d ?? today)!, dayKey: d ?? today, disciplineRaw: sport,
                discipline: Discipline(id: sport, label: sport.capitalized, synonyms: []),
                title: "A session", phase: "", sections: [],
                planned: Planned(durationRaw: 60, distanceRaw: nil, intensity: "", description: ""),
                results: [:], loggedInSheet: false, missed: false, logged: false)
    }

    private func extra(_ id: String, _ activity: String, on d: String? = nil, ref: String = "") -> ExtraSummary {
        ExtraSummary(id: id, dayKey: d ?? today, activity: activity, label: activity.capitalized, what: "",
                     minutes: 30, isTraining: false, pending: false, ref: ref)
    }

    private func watch(_ id: Int, _ type: String, minutes: Double = 45, on d: String? = nil, hour: Double = 10,
                       km: Double? = nil, hr: Double? = nil, name: String = "") -> GarminActivitySummary {
        GarminActivitySummary(id: id, name: name, typeKey: type, day: d ?? today, startGMT: at(hour * 3600),
                              seconds: minutes * 60, metres: km.map { $0 * 1000 }, avgHr: hr)
    }

    private func offered(_ acts: [GarminActivitySummary], sessions: [Workout] = [], extras: [ExtraSummary] = [],
                         putAway: Set<Int> = [], used: Set<Int> = []) -> [Int] {
        WatchExtra.offers(activities: acts, sessions: sessions, extras: extras, putAway: putAway, used: used, today: today).map(\.id)
    }

    /* Review of 25 Dec: one planned session takes one workout of its sport; the second of the day is outside the plan. */
    func testASecondRunOfTheDayIsOfferedAndABrickKeepsItsLegs() {
        let runs = [watch(1, "running", minutes: 30, hour: 7), watch(2, "running", minutes: 40, hour: 18)]
        XCTAssertEqual(offered(runs, sessions: [session("s-run", "run")]), [2])
        XCTAssertEqual(offered(runs, sessions: [session("s-run", "run")], used: [2]), [], "the one about to mark a session is never offered")
        XCTAssertEqual(offered(runs, sessions: [session("a", "run"), session("b", "run")]), [], "two planned runs take two")
        let legs = [watch(3, "cycling", hour: 8), watch(4, "running", minutes: 20, hour: 9), watch(5, "running", minutes: 15, hour: 19)]
        XCTAssertEqual(offered(legs, sessions: [session("s-brick", "brick")]), [], "a Brick keeps every leg")
    }

    /* He did tomorrow's ride today: the offer says the planned one is still open. */
    func testTheOfferSaysWhenTheNextDaysSessionIsStillOpen() {
        let tomorrow = "2026-09-17"
        let ride = WatchExtra.Offer(activity: watch(7, "indoor_cycling"), kind: "bike")
        XCTAssertEqual(WatchExtra.nextDayWords(ride, sessions: [session("t", "bike", on: tomorrow)], today: today),
                       "Tomorrow\u{2019}s ride is still open in your plan.")
        XCTAssertNil(WatchExtra.nextDayWords(ride, sessions: [session("t", "run", on: tomorrow)], today: today))
        XCTAssertNil(WatchExtra.nextDayWords(ride, sessions: [session("t", "bike", on: "2026-09-18")], today: today))
        var done = session("t", "bike", on: tomorrow); done.logged = true
        XCTAssertNil(WatchExtra.nextDayWords(ride, sessions: [done], today: today))
        let old = WatchExtra.Offer(activity: watch(8, "running", on: yesterday), kind: "run")
        XCTAssertEqual(WatchExtra.nextDayWords(old, sessions: [session("n", "run")], today: today),
                       "Today\u{2019}s run is still open in your plan.")
    }

    private func base() throws -> PlanBook {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/plan", withExtension: "xlsx"))
        return try PlanImport.read(try Data(contentsOf: url), fileName: "plan.xlsx", today: today, now: at(0)).book
    }

    /* What the screens hand in: the plan's extras as summaries. */
    private func summaries(_ book: PlanBook) -> [ExtraSummary] {
        book.extras.map { ExtraSummary(id: $0.id, dayKey: $0.date, activity: $0.activity, label: $0.label, what: $0.what,
                                       minutes: $0.minutes, isTraining: $0.isTraining, pending: false, ref: $0.ref) }
    }

    /* One save, as the Store makes it: marked by difference with what was there. */
    private func saved(_ book: PlanBook, _ s: Double, _ change: (inout PlanBook) throws -> Bool) rethrows -> PlanBook {
        var copy = book
        guard try change(&copy) else { return book }
        return copy.stamped(after: book, now: at(s))
    }

    // MARK: which are offered

    func testARideOnAMobilityDayIsOfferedAndOneInThePlanIsNot() {
        let ride = watch(812, "indoor_cycling")
        // The plan says Mobility: the ride matches nothing.
        XCTAssertEqual(offered([ride], sessions: [session("mob", "mobility"), session("rest", "rest")]), [812])
        // A ride is planned that day: the 2.53 mark's business, never an offer — done or not, missed or not.
        XCTAssertEqual(offered([ride], sessions: [session("bike-1", "bike")]), [])
        var missed = session("bike-1", "bike"); missed.missed = true
        XCTAssertEqual(offered([ride], sessions: [missed]), [])
        // A brick or a race takes the day's ride and run; tomorrow's ride is not today's.
        XCTAssertEqual(offered([ride, watch(813, "running", hour: 12)], sessions: [session("brick-1", "brick")]), [])
        XCTAssertEqual(offered([ride], sessions: [session("bike-2", "bike", on: "2026-09-17")]), [812])
        // One a session's log already holds, or is about to take, is not offered.
        XCTAssertEqual(offered([ride], used: [812]), [])
    }

    func testAnExtraOfThatDayAndSportIsNotOfferedAgain() {
        let ride = watch(812, "cycling"), gym = watch(813, "strength_training", hour: 15)
        // Added by hand, and the Workout Companion's strength extra: Body opens that extra, so Today offers nothing.
        XCTAssertEqual(offered([ride, gym], extras: [extra("x1", "bike"), extra("x2", "strength")]), [])
        // An extra of another day or another sport is not it.
        XCTAssertEqual(offered([ride], extras: [extra("x1", "bike", on: yesterday), extra("x3", "run")]), [812])
        // Counted already (whatever day the extra stands on now): never again.
        XCTAssertEqual(offered([ride], extras: [extra("garmin-812", "bike", on: yesterday, ref: "garmin-812")]), [])
    }

    func testPutAwayIsNeverOffered() {
        XCTAssertEqual(offered([watch(812, "cycling"), watch(813, "running", hour: 12)], putAway: [812]), [813])
    }

    func testTwoOnOneDayAreBothOfferedAndCountingOneLeavesTheOther() {
        let acts = [watch(813, "cycling", hour: 17), watch(812, "indoor_cycling", hour: 7)]
        XCTAssertEqual(offered(acts), [812, 813])   // oldest first
        // The morning ride is counted: the evening ride is still offered, not taken for the first one's extra.
        let counted = [extra("garmin-812", "bike", ref: WatchExtra.ref(812))]
        XCTAssertEqual(offered(acts, extras: counted), [813])
        // Body says the same: the counted ride opens its own extra, the other the plate.
        let body = acts.map { BodyDay.Workout(id: String($0.id), name: "", type: $0.typeKey, start: $0.startGMT!, end: $0.startGMT!.addingTimeInterval(60), drain: nil) }
        XCTAssertEqual(BodyTap.targets(for: body, day: today, sessions: [], extras: counted), [.facts, .extra("garmin-812")])
        // An extra added by hand still stands for every workout of its sport that day, as on Body before.
        XCTAssertEqual(BodyTap.targets(for: body, day: today, sessions: [], extras: [extra("x1", "bike")]), [.extra("x1"), .extra("x1")])
    }

    func testYesterdayIsOfferedAndOlderDaysAreNot() {
        let acts = [watch(810, "running", on: "2026-09-14"), watch(811, "lap_swimming", on: yesterday), watch(812, "cycling"),
                    watch(814, "running", on: "2026-09-17")]
        let offers = WatchExtra.offers(activities: acts, sessions: [], extras: [], putAway: [], today: today)
        XCTAssertEqual(offers.map(\.id), [811, 812])
        XCTAssertEqual(WatchExtra.offerWords(offers[0], today: today), "Your watch recorded a swim yesterday, 45m. It is not in your plan.")
        XCTAssertEqual(WatchExtra.offerWords(offers[1], today: today), "Your watch recorded a ride, 45m. It is not in your plan.")
        XCTAssertEqual(WatchExtra.offerWords(count: 2), "Your watch recorded 2 workouts that are not in your plan.")
    }

    func testKindsThatAreNeverOffered() {
        let acts = [watch(1, "padel"), watch(2, "walking"), watch(3, "hiking"), watch(4, "motorcycling"), watch(5, "multi_sport"),
                    watch(6, "running", minutes: 6), watch(7, ""), watch(8, "yoga"), watch(9, "indoor_rowing"), watch(10, "strength_training")]
        XCTAssertEqual(offered(acts), [8, 9, 10])
        XCTAssertEqual(WatchExtra.kind(ofGarmin: "yoga"), "yoga")
        XCTAssertEqual(WatchExtra.kind(ofGarmin: "pilates"), "mobility")
        XCTAssertEqual(WatchExtra.kind(ofGarmin: "open_water_swimming"), "swim")
        XCTAssertEqual(WatchExtra.kind(ofGarmin: "treadmill_running"), "run")
        XCTAssertNil(WatchExtra.kind(ofGarmin: "walking"))
        XCTAssertNil(WatchExtra.kind(ofGarmin: "other"))
        // The same list twice over (two reads of Garmin) is one workout each.
        XCTAssertEqual(offered(acts + acts), [8, 9, 10])
    }

    // MARK: what the buttons write

    func testCountItWritesTheWatchsOwnNumbers() throws {
        var book = try base()
        let before = book.extras.count
        let ride = watch(812, "indoor_cycling", km: 18.234, hr: 123.6, name: " Indoor ride ")
        XCTAssertTrue(try WatchExtra.count(ride, in: &book, now: at(10)))
        XCTAssertEqual(book.extras.count, before + 1)
        let x = try XCTUnwrap(book.extras.first { $0.ref == "garmin-812" })
        XCTAssertEqual(x.id, "garmin-812")
        XCTAssertEqual(x.date, today)
        XCTAssertEqual(x.activity, "bike")
        XCTAssertEqual(x.what, "Indoor ride")
        XCTAssertEqual(x.minutes, 45)
        XCTAssertEqual(x.distance, "18.23")
        XCTAssertEqual(x.avgHr, "124")
        XCTAssertEqual(x.effort, "")
        XCTAssertTrue(x.isTraining)
        XCTAssertEqual(x.notes, "From Garmin")
        // A second press, or the same press arriving again, writes nothing.
        XCTAssertFalse(try WatchExtra.count(ride, in: &book, now: at(11)))
        XCTAssertEqual(book.extras.count, before + 1)
        // Strength has no distance; mobility is not training and keeps no pulse; a swim's distance is in km like every extra's.
        let gym = try XCTUnwrap(WatchExtra.entry(for: watch(1, "strength_training", km: 0.4, hr: 101), kind: "strength"))
        XCTAssertNil(gym.distance); XCTAssertEqual(gym.avgHr, 101); XCTAssertTrue(gym.isTraining)
        let yoga = try XCTUnwrap(WatchExtra.entry(for: watch(2, "yoga", hr: 80), kind: "yoga"))
        XCTAssertNil(yoga.avgHr); XCTAssertFalse(yoga.isTraining)
        XCTAssertEqual(WatchExtra.entry(for: watch(3, "lap_swimming", km: 1.5), kind: "swim")?.distance, 1.5)
        XCTAssertNil(WatchExtra.entry(for: watch(4, "running", minutes: 0.2), kind: "run"))
        // A walk is never counted through this door.
        XCTAssertFalse(try WatchExtra.count(watch(5, "walking"), in: &book, now: at(12)))
    }

    func testCountedThenUndoneIsGoneAndNeverOfferedAgain() throws {
        let ride = watch(812, "cycling")
        var book = try base()
        book = try saved(book, 10) { try WatchExtra.count(ride, in: &$0, now: self.at(10)) }
        XCTAssertNotNil(WatchExtra.countedAt(812, in: book))
        XCTAssertEqual(offered([ride], extras: summaries(book), putAway: WatchExtra.putAway(in: book)), [])
        book = saved(book, 20) { WatchExtra.undo(812, in: &$0, now: self.at(20)) }
        XCTAssertFalse(book.extras.contains { $0.ref == "garmin-812" })
        XCTAssertNil(WatchExtra.countedAt(812, in: book))
        XCTAssertEqual(WatchExtra.putAway(in: book), [812])
        XCTAssertEqual(offered([ride], extras: summaries(book), putAway: WatchExtra.putAway(in: book)), [])
        // And it cannot be counted again through the offer; Undo twice is Undo once.
        XCTAssertFalse(try WatchExtra.count(ride, in: &book, now: at(30)))
        XCTAssertFalse(WatchExtra.undo(812, in: &book, now: at(31)))
    }

    func testNotThisOneLeavesOnlyAMark() throws {
        var book = try base()
        let extras = book.extras
        XCTAssertTrue(WatchExtra.putAway(812, in: &book, now: at(10)))
        XCTAssertFalse(WatchExtra.putAway(812, in: &book, now: at(11)))
        XCTAssertEqual(book.extras, extras)
        XCTAssertEqual(WatchExtra.putAway(in: book), [812])
        // The plan still opens from what was saved, with the mark in it.
        XCTAssertEqual(WatchExtra.putAway(in: try PlanBook.decoded(try book.encoded())), [812])
        // A counted one is not put away by a stale press: it has its Undo.
        XCTAssertTrue(try WatchExtra.count(watch(813, "running"), in: &book, now: at(12)))
        XCTAssertFalse(WatchExtra.putAway(813, in: &book, now: at(13)))
    }

    // MARK: two devices

    func testTwoDevicesCountingTheSameWorkoutEndWithOneExtra() throws {
        let start = try base()
        let ride = watch(812, "cycling", km: 20, hr: 120)
        // The iPhone and the iPad both see the offer and both press Count it before they meet.
        let phone = try saved(start, 10) { try WatchExtra.count(ride, in: &$0, now: self.at(10)) }
        let pad = try saved(start, 10.4) { try WatchExtra.count(ride, in: &$0, now: self.at(10.4)) }
        for joined in [try BookMerge.merged(phone, pad), try BookMerge.merged(pad, phone),
                       try OldBookMerge.merged(phone, pad), try BookMerge.merged([start, pad, phone])] {
            XCTAssertEqual(joined.extras.filter { $0.ref == "garmin-812" }.count, 1)
            XCTAssertEqual(joined.extras.count, start.extras.count + 1)
            XCTAssertEqual(offered([ride], extras: summaries(joined), putAway: WatchExtra.putAway(in: joined)), [])
        }
        // Counted on the iPhone only: the iPad's offer goes when the copies meet.
        let met = try BookMerge.merged(start, phone)
        XCTAssertEqual(offered([ride], extras: summaries(met), putAway: WatchExtra.putAway(in: met)), [])
    }

    func testUndoAndNotThisOneReachTheOtherDeviceAlsoThroughAnOlderApp() throws {
        let start = try base()
        let ride = watch(812, "cycling"), run = watch(813, "running", hour: 12)
        // Counted on the iPhone, seen by the iPad, undone on the iPhone: gone on both, never offered again.
        let counted = try saved(start, 10) { try WatchExtra.count(ride, in: &$0, now: self.at(10)) }
        let pad = try BookMerge.merged(start, counted)
        var phone = saved(counted, 20) { WatchExtra.undo(812, in: &$0, now: self.at(20)) }
        // Not this one for the run, on the iPhone.
        phone = saved(phone, 21) { WatchExtra.putAway(813, in: &$0, now: self.at(21)) }
        for joined in [try BookMerge.merged(pad, phone), try BookMerge.merged(phone, pad), try OldBookMerge.merged(pad, phone)] {
            XCTAssertFalse(joined.extras.contains { $0.ref == "garmin-812" })
            XCTAssertEqual(joined.extras.count, start.extras.count)
            XCTAssertEqual(WatchExtra.putAway(in: joined), [812, 813])
            XCTAssertEqual(offered([ride, run], extras: summaries(joined), putAway: WatchExtra.putAway(in: joined)), [])
        }
        // Both counted, then one Undo: the later Undo stands over the other device's count.
        let padCounted = try saved(start, 11) { try WatchExtra.count(ride, in: &$0, now: self.at(11)) }
        XCTAssertFalse(try BookMerge.merged(padCounted, phone).extras.contains { $0.ref == "garmin-812" })
        // Joining twice is joining once.
        let once = try BookMerge.merged(pad, phone)
        XCTAssertEqual(try BookMerge.merged(once, phone).encoded(), try once.encoded())
    }

    // MARK: the words

    func testTheWords() {
        XCTAssertEqual(WatchExtra.countedWords(names: ["Wed bike, 45m \u{00B7} 18.2 km \u{00B7} pulse 124"]),
                       "Counted as an extra workout: Wed bike, 45m \u{00B7} 18.2 km \u{00B7} pulse 124.")
        XCTAssertEqual(WatchExtra.countedWords(names: ["a", "b"]), "Counted as extra workouts: 2 from your watch.")
        XCTAssertEqual(WatchExtra.detail(seconds: 2700, km: 18.234, swim: false, hr: 123.6), "45m \u{00B7} 18.2 km \u{00B7} pulse 124")
        XCTAssertEqual(WatchExtra.detail(seconds: 1860, km: 1.5, swim: true, hr: nil), "31m \u{00B7} 1500 m")
        XCTAssertEqual(WatchExtra.detail(seconds: 2400, km: nil, swim: false, hr: nil), "40m")
        XCTAssertEqual(WatchExtra.noun("strength"), "a strength session")
        XCTAssertEqual(WatchExtra.activityId(ofRef: WatchExtra.ref(812)), 812)
        XCTAssertNil(WatchExtra.activityId(ofRef: "xk3j2a9"))
    }
}
