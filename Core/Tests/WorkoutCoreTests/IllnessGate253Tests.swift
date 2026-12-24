import XCTest
@testable import WorkoutCore

/* 2.53 (A7): "I've been ill" gets a coach's answer; a warning sign, pain or an injury gets the doctor line only. Invented sentences. */
final class IllnessGate253Tests: XCTestCase {

    func testAPlainIllnessIsPutToTheCoach() {
        for q in ["I\u{2019}ve been sick for two weeks, how do I start again?",
                  "I had a fever last week. How do I come back?",
                  "Still have a cold, should I do tomorrow's swim?",
                  "I have a sore throat, can I ride easy?",
                  "Not well since Tuesday. What now?",
                  "I\u{2019}m ill"] {
            XCTAssertEqual(ClaudeAsk.gate(q), .coach, q)
            XCTAssertTrue(ClaudeAsk.isAboutIllness(q), q)
        }
    }

    func testAWarningSignPainOrAnInjuryIsTheDoctorLineOnly() {
        for q in ["I get chest pain on the bike",
                  "Pressure in my chest after the run",
                  "I felt dizzy and nearly fainted in the pool",
                  "My heart was racing at rest this morning",
                  "An uneven heartbeat since Monday",
                  "Short of breath on the stairs since the flu",
                  "The fever came back last night",
                  "My cough is getting worse, can I train?",
                  "I\u{2019}ve been sick and now my knee hurts",
                  "My knee hurts, should I ride?",
                  "My legs are sore",
                  "Is this injury a problem?",
                  "Which medicine helps with a cold?"] {
            XCTAssertEqual(ClaudeAsk.gate(q), .doctor, q)
        }
    }

    func testOrdinaryQuestionsAreAskedAsTheyAre() {
        for q in ["Why is Thursday\u{2019}s ride only 45 minutes?",
                  "Will it still fit this week?",
                  "What should my heart rate be on easy runs?",
                  "Which tyre pressure for the long ride?",
                  "Went well, legs fresh"] {
            XCTAssertEqual(ClaudeAsk.gate(q), .open, q)
            XCTAssertFalse(ClaudeAsk.isAboutIllness(q), q)
        }
    }

    func testThePlaceOfTheDoctorListComesFromOneConstant() {
        // The app's two fixed lines and both of Claude's instructions name the place in NotWellWords' words, never their own.
        for text in [ClaudeAsk.doctorLine, ClaudeAsk.doctorPointer, ClaudeAsk.system, ClaudeCoach.system] {
            XCTAssertTrue(text.contains(NotWellWords.whereStopSign), text)
            XCTAssertFalse(text.contains("first face at the top of Today") && !NotWellWords.whereStopSign.contains("first face"), text)
        }
        XCTAssertTrue(ClaudeAsk.doctorLine.hasPrefix("That is a question for a doctor."))
        XCTAssertTrue(ClaudeAsk.doctorPointer.hasPrefix("For the illness itself, ask a doctor."))
        // The Coach: training only, nothing medical, and no doctor line of its own.
        XCTAssertTrue(ClaudeCoach.illness.contains("Never diagnose") && ClaudeCoach.illness.contains("answer about TRAINING only"))
        XCTAssertTrue(ClaudeCoach.system.contains(ClaudeCoach.illness))
        XCTAssertTrue(ClaudeCoach.sentWords.contains("the step you are on and your breaks of the last 30 days"))
    }
}
