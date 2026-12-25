import XCTest
@testable import WorkoutCore

/* 2.50: the week card's one line, and which of Today's notes is open. Invented numbers. */
final class Today250Tests: XCTestCase {

    func testTheWeekLineSaysLessMoreAndAsPlanned() {
        XCTAssertEqual(WeekLine250.words(done: 4500, planned: 13200, paceDelta: -300), "1h 15m of 3h 40m \u{00B7} 5m less than planned")
        XCTAssertEqual(WeekLine250.words(done: 4500, planned: 13200, paceDelta: 600), "1h 15m of 3h 40m \u{00B7} 10m more than planned")
        XCTAssertEqual(WeekLine250.words(done: 4500, planned: 13200, paceDelta: 0), "1h 15m of 3h 40m \u{00B7} as planned")
        // Within five minutes either way is as planned, exactly as the old pace words had "on track".
        XCTAssertEqual(WeekLine250.pace(-299), "as planned")
        XCTAssertEqual(WeekLine250.pace(299), "as planned")
        XCTAssertEqual(WeekPace.words(done: 0, dueByToday: 299), "on track")
        XCTAssertEqual(WeekPace.words(done: 0, dueByToday: 300), "5m less than planned")
    }

    func testTheWeekLineOnMondayMorningAndWithNothingPlanned() {
        // Nothing done yet and nothing owed yet (today's session counts once it is recorded).
        XCTAssertEqual(WeekLine250.words(done: 0, planned: 13200, paceDelta: 0), "0m of 3h 40m \u{00B7} as planned")
        XCTAssertEqual(WeekLine250.words(done: 0, planned: 0, paceDelta: 0), "Nothing planned this week")
        XCTAssertEqual(WeekLine250.words(done: 2400, planned: 0, paceDelta: 2400), "40m done \u{00B7} nothing planned")
        XCTAssertEqual(WeekLine250.foldWord(open: false), "Show sports")
        XCTAssertEqual(WeekLine250.foldWord(open: true), "Hide sports")
    }

    func testTheWeekLineUsesThePaceRuleOfToday() {
        // An hour planned today and not recorded: not owed, so the line does not say "less than planned".
        let open = WeekPace.due([.init(day: "2026-09-14", seconds: 3600, settled: true),
                                 .init(day: "2026-09-15", seconds: 3600, settled: false)], today: "2026-09-15")
        XCTAssertEqual(WeekLine250.words(done: 3600, planned: 7200, paceDelta: 3600 - open.due), "1h of 2h \u{00B7} as planned")
        // From tomorrow it counts.
        let late = WeekPace.due([.init(day: "2026-09-14", seconds: 3600, settled: true),
                                 .init(day: "2026-09-15", seconds: 3600, settled: false)], today: "2026-09-16")
        XCTAssertEqual(WeekLine250.words(done: 3600, planned: 7200, paceDelta: 3600 - late.due), "1h of 2h \u{00B7} 1h less than planned")
    }

    func testTheOrderOfTodaysNotes() {
        XCTAssertEqual(TodayCard250.allCases, [.health, .stillSore, .suggestion, .race, .sinceYesterday, .coachCheckin, .nextWeek,
                                               .weekReview, .newBlock, .earlierDays, .zones, .garminOld, .gear])
        let there: [TodayCard250] = [.earlierDays, .gear, .sinceYesterday, .suggestion, .gear, .stillSore]
        XCTAssertEqual(TodayCard250.order(there), [.stillSore, .suggestion, .sinceYesterday, .earlierDays, .gear])
        XCTAssertEqual(TodayCard250.first(there), .stillSore)
        XCTAssertEqual(TodayCard250.waiting(there), [.suggestion, .sinceYesterday, .earlierDays, .gear])
        XCTAssertEqual(TodayCard250.first([.gear, .suggestion]), .suggestion)
        XCTAssertNil(TodayCard250.first([]))
    }

    func testHealthIsFirstAndNeverFolded() {
        XCTAssertEqual(TodayCard250.order([.suggestion, .health]).first, .health)
        XCTAssertFalse(TodayCard250.health.folds)
        XCTAssertFalse(TodayCard250.notes.contains(.health))
        // The illness card is not the open note and is not counted behind the line.
        XCTAssertEqual(TodayCard250.first([.health, .gear, .suggestion]), .suggestion)
        XCTAssertEqual(TodayCard250.waiting([.health, .gear, .suggestion]), [.gear])
        XCTAssertNil(TodayCard250.first([.health]))
    }

    func testTheCountWords() {
        XCTAssertNil(TodayCard250.moreWords(0))
        XCTAssertEqual(TodayCard250.moreWords(1), "1 more note")
        XCTAssertEqual(TodayCard250.moreWords(3), "3 more notes")
        XCTAssertEqual(TodayCard250.moreWords(TodayCard250.waiting([.suggestion]).count), nil)
        XCTAssertEqual(TodayCard250.fewerWords, "Show fewer")
    }

    /* 2.57 (his ask): sports are listed swim, bike, run, mobility, strength; reading the plan's words is unchanged. */
    func testSportsAreListedInHisOrder() {
        let his = ["swim", "bike", "run", "mobility", "strength"]
        XCTAssertEqual(Disciplines.five.map(\.id), his)
        XCTAssertEqual(Extras.defaultActivities.map(\.id).filter { his.contains($0) }, his)
        XCTAssertEqual(DoneTable.Sport.allCases.map { $0.rawValue.lowercased() }.filter { his.contains($0) }, his)
        XCTAssertEqual(Disciplines.all.suffix(5).map(\.id), ["swim", "bike", "run", "strength", "mobility"])
    }

    /* 2.57 (his ask): shown as bike, never ride; the rules know both words. */
    func testTheSportIsCalledBike() {
        XCTAssertEqual("Long ride: steady".bikeWords, "Long bike: steady")
        XCTAssertEqual("two rides, easy riding".bikeWords, "two bike sessions, easy biking")
        XCTAssertEqual("Easy spin \u{2014} third ride of the week".bikeWords, "Easy spin \u{2014} third bike session of the week")
        XCTAssertEqual("Bride Lake run, stride drills".bikeWords, "Bride Lake run, stride drills")
        for t in ["Long ride: steady", "Long bike: steady"] {
            XCTAssertTrue(RuleBook.labels(RBSession(id: "a", day: "2026-09-19", sport: .bike, title: t, plannedMin: 90, intensity: "Z2", originalWeek: 1)).long)
        }
    }
}
