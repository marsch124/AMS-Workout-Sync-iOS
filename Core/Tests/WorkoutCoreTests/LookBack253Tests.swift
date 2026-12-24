import XCTest
@testable import WorkoutCore

/*
 * 2.53, lane Progress: one figure per name, totals that only grow, a named
 * break that is not counted. One invented book (four weeks in March 2031, an
 * ill week in the middle); every number here is made up.
 */
final class LookBack253Tests: XCTestCase {
    private let mapping = Mapping(sheets: ["S"], headerRow: 1, firstDataRow: 2, lastDataRow: 80, mode: "simple", sectionColumn: nil,
                                  columns: [:], units: Units(duration: "minutes", distance: "km", paceIsTime: false),
                                  doneValue: "Yes", missedValue: "Missed")

    private func session(_ day: String, _ sport: String, planned: Double = 60, did: Double? = nil, km: Double? = nil,
                         hr: Double? = nil, rpe: Double? = nil, missed: Bool = false, key: Bool = false,
                         title: String = "Invented", zone: String = "") -> Workout {
        var results: [String: ResultValue] = [:]
        if let did { results["actualDuration"] = ResultValue(text: "", number: did, date: nil) }
        if let km { results["actualDistance"] = ResultValue(text: "", number: km, date: nil) }
        if let hr { results["avgHr"] = ResultValue(text: "", number: hr, date: nil) }
        if let rpe { results["rpe"] = ResultValue(text: "", number: rpe, date: nil) }
        let logged = did != nil || missed
        var w = Workout(key: day + sport, sheet: "S", row: 1, rows: [1], date: parseDayKey(day)!, dayKey: day, disciplineRaw: sport,
                        discipline: Discipline(id: sport, label: sport.capitalized, synonyms: []), title: title, phase: "",
                        sections: [], planned: Planned(durationRaw: planned, distanceRaw: nil, intensity: zone, description: ""),
                        results: results, loggedInSheet: logged, missed: missed, logged: logged)
        if key { w.source = ["Key": "\u{2605}"] }
        return w
    }

    private func extra(_ id: String, _ day: String, _ activity: String, _ minutes: Double, training: Bool, km: String = "") -> ExtraSummary {
        ExtraSummary(id: id, dayKey: day, activity: activity, label: Extras.activity(activity).label, what: "", minutes: minutes,
                     isTraining: training, pending: false, distance: km)
    }

    private let today = "2031-03-26"   // a Wednesday

    /* The break: Ill, Monday 17 to Sunday 23 March. */
    private var breaks: [TrainingBreak] { [TrainingBreak(id: "ill|2031-03-17", kind: .ill, from: "2031-03-17", to: "2031-03-23")] }
    private var breakDays: Set<String> { Breaks253.breakDays(breaks, today: today) }

    private var plan: [Workout] {
        [   // week 1: all three done
            session("2031-03-03", "run", planned: 40, did: 42, km: 7, key: true),
            session("2031-03-05", "bike", did: 65, km: 26),
            session("2031-03-07", "swim", planned: 30, did: 30, km: 1.2),
            // week 2: one done, one never marked, one marked missed
            session("2031-03-10", "run", planned: 50, did: 50, km: 8.5),
            session("2031-03-12", "bike", planned: 90, key: true),
            session("2031-03-14", "swim", planned: 30, missed: true),
            session("2031-03-15", "rest", planned: 0),
            // week 3, ill: two passed, one easy ride done all the same
            session("2031-03-17", "run", planned: 45, key: true),
            session("2031-03-19", "bike", planned: 60, did: 30, km: 10),
            session("2031-03-21", "swim", planned: 30),
            // week 4, this week: two done before today, one done today, one still to come
            session("2031-03-24", "run", did: 61, km: 10.4),
            session("2031-03-25", "strength", planned: 30, did: 30),
            session("2031-03-26", "bike", did: 62, km: 25),
            session("2031-03-28", "swim", planned: 30)
        ]
    }

    private var extras: [ExtraSummary] {
        [extra("a", "2031-03-05", "run", 20, training: true, km: "3,5"),
         extra("b", "2031-03-06", "meditation", 10, training: false),
         extra("c", "2031-03-12", "strength", 25, training: true),
         extra("d", "2031-02-20", "run", 30, training: true)]      // before the plan began: in no total
    }

    private func plain(_ s: String) -> String { s.replacingOccurrences(of: "\u{00A0}", with: " ") }

    // MARK: D5 — one figure per name

    func testDoneIsOneNumberOnSessionsAndProgress() {
        let chip = LookBack.chip("Done", plan, today: today, breakDays: breakDays)
        let soFar = LookBack.soFar(plan, today: today, breakDays: breakDays)
        let built = LookBack.built(plan, extras: extras, mapping: mapping, today: today, breakDays: breakDays)
        let season = LookBack.season(plan, extras: extras, mapping: mapping, today: today, breakDays: breakDays)
        XCTAssertEqual(chip, 8)
        // The Sessions filter, Progress's Done tile and So far card, What you built and the race card: the same 8.
        XCTAssertEqual([soFar.doneAll, built.sessions, season.done], [8, 8, 8])
        // Extras are beside it, never inside it; a break changes nothing about what was done.
        XCTAssertEqual(LookBack.chip("Done", plan, today: today, breakDays: []), 8)
        XCTAssertEqual(built.extras, 2)
    }

    func testMissedIsOneNumberAndABreakIsNotCounted() {
        let soFar = LookBack.soFar(plan, today: today, breakDays: breakDays)
        // Missed = before today, not done (marked missed or never marked), outside the break.
        XCTAssertEqual(LookBack.chip("Missed", plan, today: today, breakDays: breakDays), 2)
        XCTAssertEqual(soFar.missed, 2)
        XCTAssertEqual(soFar.planned - soFar.done, soFar.missed)
        // Planned = every session outside the break with an outcome: 7 done (one of them today) and the 2 missed.
        XCTAssertEqual([soFar.planned, soFar.done, soFar.doneInBreak, soFar.passedInBreak], [9, 7, 1, 2])
        XCTAssertEqual(soFar.done + soFar.doneInBreak, soFar.doneAll, "the sentence and the Done figure are one number")
        // The same rule behind the ★ tile: the ★ run that passed while ill is not due and not missed.
        let keys = LookBack.keys(plan, today: today, breakDays: breakDays)
        XCTAssertEqual([keys.done, keys.due, keys.missed], [1, 2, 1])
        // Without a break the two that passed count as missed, on every page alike.
        XCTAssertEqual(LookBack.chip("Missed", plan, today: today, breakDays: []), 4)
        XCTAssertEqual(LookBack.soFar(plan, today: today, breakDays: []).missed, 4)
        XCTAssertEqual(LookBack.keys(plan, today: today, breakDays: []).missed, 2)
        XCTAssertNil(LookBack.chip("Upcoming", plan, today: today, breakDays: breakDays))
    }

    func testSoFarNeverShowsTwoNumbersForMissedOrDone() throws {
        // He marks TODAY's open session missed: "missed" counts it at once — and so does "N of M planned sessions were done".
        var marked = plan
        let i = try XCTUnwrap(marked.firstIndex { $0.dayKey >= today && !LookBack.isDone($0) && LookBack.isSession($0) })
        marked[i] = session(today, "run", planned: 40, missed: true)
        for (name, p) in [("as it stands", plan), ("today marked missed", marked)] {
            for days in [breakDays, []] {
                let s = LookBack.soFar(p, today: today, breakDays: days)
                XCTAssertEqual(s.planned - s.done, s.missed, "\(name): planned less done is the Missed figure")
                XCTAssertEqual(s.done + s.doneInBreak, s.doneAll, "\(name): done outside and inside a break is the Done figure")
                XCTAssertEqual(s.missed, LookBack.chip("Missed", p, today: today, breakDays: days), name)
            }
        }
        let before = LookBack.soFar(plan, today: today, breakDays: breakDays), after = LookBack.soFar(marked, today: today, breakDays: breakDays)
        XCTAssertEqual(after.missed, before.missed + 1)
        XCTAssertEqual(after.planned, before.planned + 1, "the session he marked missed today is planned too")
        XCTAssertEqual(after.done, before.done)
        // A coming session without a mark has no outcome yet: in neither number.
        let open = plan + [session("2031-04-20", "bike", planned: 60)]
        XCTAssertEqual(LookBack.soFar(open, today: today, breakDays: breakDays), before)
    }

    func testThisWeeksSportRowsAddUpToTheLineAboveThem() {
        // A training extra this week: it stands in its own line on Today, in neither the rows nor the week line.
        let withExtra = extras + [extra("e", "2031-03-25", "run", 35, training: true)]
        let rows = WeekSoFar.sums(plan: plan, extras: withExtra, mapping: mapping, today: today)
        let line = WeekSoFar.line(plan: plan, mapping: mapping, today: today)
        XCTAssertEqual(rows.reduce(0) { $0 + $1.hours.done }, line.done, accuracy: 0.5)
        XCTAssertEqual(rows.reduce(0) { $0 + $1.hours.planned }, line.planned, accuracy: 0.5)
        XCTAssertEqual(line.done, (61 + 30 + 62) * 60, accuracy: 0.5)
        // The wide Plan page's "By sport" for the same week is the same count.
        XCTAssertEqual(rows, PlanOverview.bySport(plan, mapping, from: "2031-03-24", to: "2031-03-30"))
    }

    func testLoadIsOneFigureWhereverItIsShown() {
        let items = Load.items(plan, extras: extras, mapping: mapping, outside: [], answers: [:])
        let figure = LookBack.loadThisWeek(items, today: today)
        // The Load card draws eight weeks, the Plan page twelve: this week's figure is the same one.
        XCTAssertEqual(Load.weeks(items, starts: Stats.recentWeekStarts(8, today: today)).last?.total, figure)
        XCTAssertEqual(Load.weeks(items, starts: Stats.recentWeekStarts(12, today: today)).last?.total, figure)
        XCTAssertGreaterThan(figure, 0)
    }

    // MARK: D2 — What you built

    func testWhatYouBuiltUsesOnlyWhatWasLoggedAndSaysTheExtras() {
        let b = LookBack.built(plan, extras: extras, mapping: mapping, today: today, breakDays: breakDays)
        XCTAssertEqual(b.since, "2031-03-03")
        XCTAssertEqual(b.planSeconds, (42 + 65 + 30 + 50 + 30 + 61 + 30 + 62) * 60, accuracy: 0.5)
        XCTAssertEqual(b.extraSeconds, 45 * 60, accuracy: 0.5)      // the extra from before the plan and the meditation are in no total
        XCTAssertEqual([b.extras, b.otherExtras, b.inBreak], [2, 1, 1])
        // Run and bike carry logged kilometres (the run's extra included); strength has none and shows time.
        XCTAssertEqual(plain(LookBack.builtLine(b)), "8 sessions \u{00B7} 6h 55m \u{00B7} run 29 km \u{00B7} bike 61 km \u{00B7} swim 1.2 km \u{00B7} strength 55m")
        XCTAssertEqual(plain(LookBack.builtExtrasLine(b) ?? ""), "Done 8 \u{00B7} +2 extras that count as training, 45m, included")
        // The season's hours say the same, and say the extras.
        let s = LookBack.season(plan, extras: extras, mapping: mapping, today: today, breakDays: breakDays)
        XCTAssertEqual(s.training, b.seconds, accuracy: 0.5)
        XCTAssertEqual(plain(LookBack.trainingWords(s)), "Training done 6h 55m \u{00B7} plan 6h 10m + extras 45m")
        // Planned so far leaves the two sessions that passed while ill out: 9 sessions before today, the done ride of the ill week among them.
        XCTAssertEqual(s.plannedSoFar, (40 + 60 + 30 + 50 + 90 + 30 + 60 + 60 + 30) * 60, accuracy: 0.5)
        XCTAssertEqual(s.sessions, 13)
    }

    func testASportWithNoDistancesShowsTime() {
        let noKm = [session("2031-03-03", "run", did: 40), session("2031-03-04", "run", did: 35)]
        let b = LookBack.built(noKm, extras: [], mapping: mapping, today: today, breakDays: [])
        XCTAssertEqual(plain(LookBack.builtLine(b)), "2 sessions \u{00B7} 1h 15m \u{00B7} run 1h 15m")
        XCTAssertNil(LookBack.builtExtrasLine(b))
    }

    // MARK: D3 — How the long ones grew

    func testHowTheLongOnesGrew() {
        let runs = [session("2031-01-08", "run", did: 50), session("2031-01-20", "run", did: 44),
                    session("2031-02-12", "run", did: 68), session("2031-03-19", "run", did: 95),
                    session("2031-03-22", "run", planned: 120),                         // not done: never a best
                    session("2031-03-05", "swim", planned: 30, did: 31)]                // one month only: no line yet
        let grew = LookBack.grew(runs, mapping, today: today, breakDays: breakDays)
        XCTAssertEqual(grew.map(\.kind), [.run])
        XCTAssertEqual(plain(LookBack.grewLine(grew[0])), "Jan 50m \u{00B7} Feb 1h 08m \u{00B7} Mar 1h 35m")
        // March holds break days: the view draws that month grey.
        XCTAssertEqual(grew[0].months.map(\.breakDays), [0, 0, 7])
    }

    // MARK: D1 — weeks trained, never a row that breaks

    func testWeeksTrainedAndABreakWeekIsGrey() {
        let marks = LookBack.weekMarks(plan, extras: extras, today: today, breakDays: breakDays)
        // No square before the plan began; one ride was done in the ill week, so it stays trained.
        XCTAssertEqual(marks.map(\.kind), [.trained, .trained, .trained, .trained])
        // Without that ride it is the break's: grey.
        let idle = plan.filter { $0.dayKey != "2031-03-19" }
        XCTAssertEqual(LookBack.weekMarks(idle, extras: [], today: today, breakDays: breakDays).map(\.kind), [.trained, .trained, .away, .trained])
        XCTAssertEqual(marks.last?.isNow, true)
        let tally = LookBack.weekTally(idle, extras: [], today: today, breakDays: breakDays)
        XCTAssertEqual(LookBack.weekWords(tally, away: LookBack.awayWord(breaks.map(\.kind))), "3 weeks trained \u{00B7} 1 week ill")
        // Three break days do not make a break week; four do.
        XCTAssertFalse(LookBack.isBreakWeek("2031-03-17", breakDays: ["2031-03-17", "2031-03-18", "2031-03-19"]))
        XCTAssertTrue(LookBack.isBreakWeek("2031-03-17", breakDays: ["2031-03-17", "2031-03-18", "2031-03-19", "2031-03-23"]))
        // A healthy week with nothing done is open, and the count of trained weeks never falls for it.
        let later = LookBack.weekTally(idle, extras: [], today: "2031-04-09", breakDays: breakDays)
        XCTAssertEqual([later.trained, later.away], [3, 1])
        XCTAssertEqual(LookBack.weekMarks(plan, extras: extras, today: "2031-04-09", breakDays: breakDays).suffix(2).map(\.kind), [.open, .open])
        XCTAssertEqual(LookBack.awayWord([.ill, .travel]), "on a break")
        XCTAssertEqual(LookBack.awayWord([.travel]), "away")
    }

    func testEnteringABreakNeverLowersAGrowingFigure() {
        // A break over everything so far: the worst case.
        let whole = Breaks253.breakDays([TrainingBreak(id: "x", kind: .ill, from: "2031-03-03", to: "2031-03-26")], today: today)
        for days in [breakDays, whole] {
            XCTAssertEqual(LookBack.weekTally(plan, extras: extras, today: today, breakDays: days).trained,
                           LookBack.weekTally(plan, extras: extras, today: today, breakDays: []).trained)
            let with = LookBack.built(plan, extras: extras, mapping: mapping, today: today, breakDays: days)
            let without = LookBack.built(plan, extras: extras, mapping: mapping, today: today, breakDays: [])
            XCTAssertEqual(with.sessions, without.sessions)
            XCTAssertEqual(with.seconds, without.seconds)
            XCTAssertEqual(LookBack.season(plan, extras: extras, mapping: mapping, today: today, breakDays: days).training,
                           LookBack.season(plan, extras: extras, mapping: mapping, today: today, breakDays: []).training)
            XCTAssertEqual(LookBack.twelve(plan, mapping, today: today, breakDays: days).actual,
                           LookBack.twelve(plan, mapping, today: today, breakDays: []).actual)
            XCTAssertEqual(LookBack.month(plan, extras: extras, mapping: mapping, month: "2031-03", today: today, breakDays: days).daysTrained,
                           LookBack.month(plan, extras: extras, mapping: mapping, month: "2031-03", today: today, breakDays: []).daysTrained)
        }
    }

    // MARK: the four lists on Sessions

    func testTheFourNumbersAddUpAndEqualTheirRows() {
        // One marked missed for today as well: it stands under Missed at once, and is counted at once.
        let view = PlanView(plan: plan + [session("2031-03-26", "swim", missed: true), session("2031-03-29", "rest", planned: 0)],
                            mapping: mapping, extras: extras)
        for days in [breakDays, []] {
            let n = LookBack.listCounts(view, today: today, breakDays: days)
            func rows(_ name: String) -> Int { LookBack.listed(name, view, today: today).filter(LookBack.isSession).count }
            XCTAssertEqual(n.all, n.upcoming + n.done + n.missed)
            XCTAssertEqual(rows("Upcoming"), n.upcoming)
            XCTAssertEqual(rows("Done"), n.done)
            XCTAssertEqual(rows("Missed"), n.missed + n.passedInBreak, "the rest is named in the break line")
            XCTAssertEqual(rows("All"), n.all + n.passedInBreak)
            XCTAssertEqual(n.done, LookBack.done(view.plan), "the number on Progress")
            XCTAssertEqual(n.missed, LookBack.missed(view.plan, today: today, breakDays: days), "the number on Progress")
        }
        let n = LookBack.listCounts(view, today: today, breakDays: breakDays)
        XCTAssertEqual([n.missed, n.passedInBreak], [3, 2])
        XCTAssertEqual(n.alsoListed("Done"), "Also listed, not counted: \(extras.count) extras.")
        XCTAssertEqual(n.alsoListed("All"), "Also listed, not counted: \(extras.count) extras, 2 that passed in a break, rest days.")
        XCTAssertEqual(n.alsoListed("Upcoming"), "Also listed, not counted: rest days.")
        XCTAssertNil(n.alsoListed("Missed"))
    }

    // MARK: a day of the Year, and the break days kept

    func testADayOfTheYear() {
        func day(_ d: String, _ sessions: [Workout], _ days: Set<String>) -> LookBack.YearDay {
            LookBack.yearDay(d, sessions: sessions, mapping: mapping, today: today, breakDays: days)
        }
        let short = session("2031-03-12", "swim", planned: 20, did: 20), long = session("2031-03-12", "bike", planned: 90)
        XCTAssertEqual(day("2031-03-12", [short, long], []), .session(sport: "swim", look: .done), "something was trained")
        XCTAssertEqual(day("2031-03-12", [long], []), .session(sport: "bike", look: .missed))
        let rest = session("2031-03-18", "rest", planned: 0)
        XCTAssertEqual(day("2031-03-18", [rest], breakDays), .onBreak)
        XCTAssertEqual(day("2031-03-18", [rest], []), .rest)
        XCTAssertEqual(day("2031-03-17", [session("2031-03-17", "run")], breakDays), .session(sport: "run", look: .onBreak))
    }

    func testBreakDaysAreWorkedOutOncePerChange() {
        var cache = BreakDayCache()
        for _ in 0..<50 { XCTAssertEqual(cache.days(breaks, today: today), breakDays) }
        XCTAssertEqual(cache.rounds, 1)
        let running = [TrainingBreak(id: "r", kind: .ill, from: "2031-03-25", to: nil)]
        XCTAssertEqual(cache.days(running, today: today), ["2031-03-25", "2031-03-26"])
        XCTAssertEqual(cache.days(running, today: "2031-03-27").count, 3, "a new day, a running break is a day longer")
        XCTAssertEqual(cache.days([], today: "2031-03-27"), [])
        XCTAssertEqual(cache.rounds, 4)
    }

    // MARK: D4 — the month, the Plan page's stretch, twelve weeks

    func testTheMonthSaysWhatWasDoneAndNamesTheBreakWithNoPerCent() {
        let m = LookBack.month(plan, extras: extras, mapping: mapping, month: "2031-03", today: today, breakDays: breakDays)
        XCTAssertTrue(m.running)
        XCTAssertEqual([m.sessionsDone, m.sessionsPlanned, m.extras, m.daysTrained, m.breakDays], [8, 10, 2, 9, 7])
        let line = plain(LookBack.monthLine(m, away: "ill"))
        XCTAssertEqual(line, "March so far \u{00B7} 8 sessions \u{00B7} 6h 10m \u{00B7} +2 extras 45m \u{00B7} 7 days ill")
        XCTAssertFalse(line.contains("%"))
        // Once the month is over the words "so far" go; the session still to come on 28 March is then planned too.
        let over = LookBack.month(plan, extras: extras, mapping: mapping, month: "2031-03", today: "2031-04-02", breakDays: breakDays)
        XCTAssertFalse(over.running)
        XCTAssertEqual(over.sessionsPlanned, 11)
        XCTAssertTrue(LookBack.monthLine(over, away: "ill").hasPrefix("March \u{00B7} 8 sessions"))
    }

    func testThePlanPagesStretchLeavesTheBreakOutAndCountsItsDays() {
        let s = LookBack.stretch(plan, mapping, from: "2031-03-01", to: "2031-03-31", today: today, breakDays: breakDays)
        XCTAssertEqual([s.done, s.due, s.ahead, s.breakDays], [8, 10, 0, 7])
        // Without the break the two that passed are due as well.
        XCTAssertEqual(LookBack.stretch(plan, mapping, from: "2031-03-01", to: "2031-03-31", today: today, breakDays: []).due, 12)
        // It is the month's own count: the two pages agree.
        let m = LookBack.month(plan, extras: extras, mapping: mapping, month: "2031-03", today: today, breakDays: breakDays)
        XCTAssertEqual([s.done, s.due], [m.sessionsDone, m.sessionsPlanned])
    }

    func testTwelveWeeksDrawABreakWeekGreyAndStillCountWhatWasDone() {
        let t = LookBack.twelve(plan, mapping, today: today, breakDays: breakDays)
        XCTAssertEqual(t.weeks.map(\.start), ["2031-03-03", "2031-03-10", "2031-03-17"])   // this week is not over
        XCTAssertEqual(t.weeks.map(\.away), [false, false, true])
        XCTAssertEqual(t.weeks.last?.planned, 0)                                             // no plan line across a break week
        XCTAssertEqual(t.actual, (42 + 65 + 30 + 50 + 30) * 60, accuracy: 0.5)
    }

    // MARK: D5 — Is it working? compares like with like

    func testIsItWorkingComparesEasyOutdoorSessionsOutsideABreak() {
        // Twelve easy runs: six at 9 km/h, then six at 10 km/h, the same pulse. One more on an ill day, one hard, one with no pulse.
        var runs: [Workout] = []
        for i in 0..<6 { runs.append(session(PlanView.addDays("2031-01-06", i * 3), "run", did: 60, km: 9, hr: 140, rpe: 4)) }
        for i in 0..<6 { runs.append(session(PlanView.addDays("2031-02-03", i * 3), "run", did: 60, km: 10, hr: 140, rpe: 4)) }
        let odd = [session("2031-03-18", "run", did: 60, km: 6, hr: 150, rpe: 3),          // ill day
                   session("2031-03-04", "run", did: 40, km: 9, hr: 172, rpe: 8),          // hard
                   session("2031-03-06", "run", did: 40, km: 6, rpe: 3)]                    // no pulse
        // Rides: an indoor one by its name, a slow spin, and too few road rides to answer.
        let rides = [session("2031-01-09", "bike", did: 60, km: 9, hr: 120, rpe: 3, title: "Easy spin on the trainer"),
                     session("2031-01-16", "bike", did: 60, km: 10, hr: 118, rpe: 3),
                     session("2031-01-23", "bike", did: 90, km: 36, hr: 128, zone: "Z2")]   // no effort typed: the plan's Z2 says easy
        let trends = LookBack.trends(runs + odd + rides, mapping, breakDays: breakDays)
        let run = trends.first { $0.sport == "run" }
        XCTAssertEqual(run?.enough, true)
        XCTAssertEqual([run?.then?.sessions, run?.now?.sessions], [6, 6])
        XCTAssertEqual([run?.then?.from, run?.then?.to, run?.now?.from, run?.now?.to], ["2031-01-06", "2031-01-21", "2031-02-03", "2031-02-18"])
        XCTAssertEqual(LookBack.trendWord(run?.verdict ?? ""), "Better")
        let ride = trends.first { $0.sport == "bike" }
        XCTAssertEqual(ride?.enough, false)
        XCTAssertEqual([ride?.have, ride?.need], [1, 12])
        XCTAssertNil(trends.first { $0.sport == "swim" })       // nothing swum: no row at all
        // The run on the ill day would have joined without the break; then thirteen are compared, six against six.
        XCTAssertEqual(LookBack.trendRows(runs + odd, mapping, breakDays: []).count, 13)
        XCTAssertEqual(LookBack.trendWord("down"), "A little lower")
    }
}
