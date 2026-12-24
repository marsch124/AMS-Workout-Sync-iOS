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

    func testWarningSignsBesideAPlainWordStayOnTheDevice() {
        for q in ["I'm ill and passed out yesterday",
                  "flu and can\u{2019}t breathe properly",
                  "fever 40 for five days",
                  "I had a fever of 39,5\u{00B0}C, can I ride?",
                  "I fainted after the swim",
                  "I threw up after the run",
                  "Sick and vomiting since last night",
                  "I can not breathe lying down",
                  "Trouble breathing at night",
                  "A cold, and my breathing is odd",
                  "I have a bad headache",
                  "On antibiotics, may I train?",
                  "Fever for three days, when can I run?",
                  "I have had a fever since Monday",
                  "My temperature was 39.2 this morning"] {
            XCTAssertEqual(ClaudeAsk.gate(q), .doctor, q)
        }
    }

    func testTheWordDoctorAloneIsNoWarningSign() {
        for q in ["My doctor has cleared me, how do I start?",
                  "I was ill and my doctor has cleared me, how do I start?",
                  "I had the flu, the doctor says I can train again",
                  "The fever has been gone for three days, how do I start?",
                  "I had a fever two weeks ago, how do I come back?",
                  "I had a fever last week, is the 40 min run too much?",
                  "After the fever, can I race in 3 weeks?"] {
            XCTAssertEqual(ClaudeAsk.gate(q), .coach, q)
        }
        for q in ["Should I see a doctor?",
                  "My doctor has not cleared me yet, can I ride?",
                  "I'm ill and the doctor said I can't train",
                  "My doctor has cleared me but I still get chest pain"] {
            XCTAssertEqual(ClaudeAsk.gate(q), .doctor, q)
        }
    }

    func testOrdinaryQuestionsAreAskedAsTheyAre() {
        for q in ["Why is Thursday\u{2019}s ride only 45 minutes?",
                  "Will it still fit this week?",
                  "What should my heart rate be on easy runs?",
                  "Which tyre pressure for the long ride?",
                  "How do I practise breathing every three strokes?",
                  "It is 40 degrees outside, should I ride for 3 days?",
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
        // What is sent, said in full.
        for part in ["Stop sign and its day", "a cold or rest and since when", "whether you said you feel well and since when", "your step on the way back",
                     "Illness breaks of the last 30 days", "the reason when the app refused one", "nor breaks named Travel or Other"] {
            XCTAssertTrue(ClaudeCoach.sentWords.contains(part), part)
        }
    }
}
