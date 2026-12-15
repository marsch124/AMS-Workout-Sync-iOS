import XCTest
@testable import WorkoutCore

/* 2.49, lane "words": one word for one thing. Invented values only. */
final class Words249Tests: XCTestCase {

    // MARK: the guard — a banned word must not come back in the main word sources

    /* The repository's root, from this file: Core/Tests/WorkoutCoreTests/Words249Tests.swift. */
    private var root: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
    }

    /* Every "…" on a line of code (comment lines are left out), lower-cased. */
    private func spokenWords(_ path: String) throws -> [String] {
        let text = try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
        let quoted = try NSRegularExpression(pattern: "\"(?:[^\"\\\\]|\\\\.)*\"")
        var out: [String] = []
        for line in text.components(separatedBy: "\n") {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("//") || t.hasPrefix("/*") || t.hasPrefix("*") { continue }
            let ns = t as NSString
            for m in quoted.matches(in: t, range: NSRange(location: 0, length: ns.length)) {
                out.append(ns.substring(with: m.range).lowercased())
            }
        }
        return out
    }

    func testBannedWordsStayOutOfTheMainWordSources() throws {
        let core = ["RuleBookWords", "RuleBookHealth", "RuleBookTriggers", "ReturnLadder", "TodayNext", "WeekPace", "CoachAsk", "CoachChange", "ClaudeCoach"]
            .map { "Core/Sources/WorkoutCore/\($0).swift" }
        let app = ["CoachView", "IllnessStatusView", "StopSignView", "TodayView", "PlanChangesView", "GuideContent"]
            .map { "App/Sources/\($0).swift" }
        let banned = ["symptom-free", "quality session", "key session", "your guide", "week 1 back", "week 2 back",
                      "catching up", "make this one up", "still to do", "under plan changes", "\u{203A} plan changes", "› plan changes", "at half,", "row instead,"]
        for path in core + app {
            let words = try spokenWords(path)
            XCTAssertFalse(words.isEmpty, "\(path) was not read")
            for b in banned {
                // The swim drill "Catch-up" is a name, not a debt.
                let hit = words.first { $0.contains(b) && !$0.contains("catch-up") }
                XCTAssertNil(hit, "\(b) is back in \(path): \(hit ?? "")")
            }
        }
        // The Coach's card answers with the same two buttons as every other card: never Apply / Cancel.
        let coach = try spokenWords("App/Sources/CoachView.swift")
        XCTAssertFalse(coach.contains("\"apply\""), "the Coach card says Apply again")
        XCTAssertFalse(coach.contains { $0.contains("applied") && $0.contains(" ") }, "the Coach card says Applied again")
    }

    // MARK: A — one word for a session's state

    func testDoneAndTheWeekPaceWords() {
        let run = SessionBrief(key: "k", dayKey: "2026-09-15", sportID: "run", sportLabel: "Run", title: "Easy run", plannedSeconds: 2700, done: false, missed: false)
        XCTAssertTrue(SystemWords.loggedWords(run).hasPrefix("Done: "))
        XCTAssertEqual(ProgressNav.Part.kept.name, "Done")
        // Less time than planned is said as that, never as "behind": a missed session is gone, nothing is owed.
        XCTAssertEqual(WeekPace.words(done: 3600, dueByToday: 7200), "1h less than planned")
        XCTAssertEqual(WeekPace.words(done: 7200, dueByToday: 3600), "1h more than planned")
        XCTAssertFalse(TodayNext.weekBehind(today: "2026-09-16").lowercased().contains("catch"))
    }

    // MARK: B — one vocabulary for accepting a change

    func testTheCoachCardSpeaksLikeEveryOtherCard() {
        // 2.49.6: the buttons say what they do.
        XCTAssertEqual(RuleBookWords.takeIt, "Change my plan")
        XCTAssertEqual(RuleBookWords.keepMyPlan, "Train as planned")
        XCTAssertTrue(ClaudeCoach.neverChanges.contains("Change my plan"))
        XCTAssertTrue(CoachChange.instructions.contains("Train as planned and Change my plan"))
        XCTAssertTrue(TodayNext.changed.contains("Changes to the plan"))
    }

    // MARK: C — the way back's steps are named by what they are

    func testTheStepsAreNamedByWhatTheyAre() {
        XCTAssertEqual(ReturnLadder.title(.week1), "Half and all easy")
        XCTAssertEqual(ReturnLadder.title(.week2), "Three quarters")
        XCTAssertEqual(ReturnLadder.title(.easyDays), "Two easy days")
        XCTAssertEqual(ReturnLadder.title(.back), "Back on your plan")
        for step in [RBLadder.rest, .easyDays, .cold, .week1, .week2, .back] {
            let all = (RuleBookWords.ladderText(step) + " " + ReturnLadder.plain(step) + " " + ReturnLadder.title(step)).lowercased()
            XCTAssertFalse(all.contains("week 1") || all.contains("week 2"), "\(step) is still named by a week")
            XCTAssertFalse(all.contains("symptom") || all.contains("guide") || all.contains("key session") || all.contains("quality"), "\(step): \(all)")
        }
        XCTAssertTrue(RuleBookWords.ladderText(.week1).contains("half the planned minutes"))
        XCTAssertTrue(RuleBookWords.rowInstead.contains("instead of each run"))
    }

    // MARK: E — a number has a name and the week's length reads the same everywhere

    func testTheCoachWeekLineIsWrittenLikeTheWeekCard() throws {
        let f = Fixture.standard()
        let ride = f.id(1, "Long ride, even pace")
        let line = try XCTUnwrap(CoachChange.card(headline: "x", moves: [.shorten(session: ride, minutes: 70)],
                                                  input: f.input(Fixture.day(1, 0))).weekLine)
        XCTAssertTrue(line.contains("h") && line.contains("\u{2192}") && !line.contains("min"), line)
        XCTAssertEqual(Effort.standing(freshness: -15), "Building up", "not the name of a plan phase")
    }

    // MARK: F — a session he missed is gone for ever

    func testTheCoachNeverOffersToMakeUpAMissedSession() {
        for state in [CoachFocus.State.missed, .past] {
            for chip in CoachAsk.chips(state) { XCTAssertFalse(chip.lowercased().contains("make"), chip) }
            let about = CoachAsk.about(key: "k", day: "2026-09-14", sport: "Run", plannedMinutes: 50, zone: "Z2", state: state, figures: [])
            XCTAssertTrue(about.contains("gone for ever"))
        }
        XCTAssertTrue(ClaudeCoach.system.contains(ClaudeCoach.missedIsGone))
        XCTAssertTrue(ClaudeCoach.missedIsGone.contains("Never propose making it up"))
        XCTAssertTrue(ClaudeAsk.rulesInWords().contains("gone for ever"))
        XCTAssertEqual(RuleBookWords.gone, "Gone for good.")
    }
}
