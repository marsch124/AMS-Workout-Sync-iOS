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

    // MARK: - second fix round (review 2, finding 3): the sentences that were still sent

    func testAHighFeverStaysOnTheDeviceWithoutAFigure() {
        for q in ["I have a high fever, can I train tomorrow?",
                  "A very high fever since this morning, ride or rest?",
                  "I had a bad fever, when can I run?",
                  "High grade fever today, skip the swim?",
                  "My fever is really high, should I rest?",
                  "The fever was very high last night",
                  "I have a high temperature, can I swim?",
                  "My temperature is very high today",
                  "Temperature 39.8 this morning, train?",
                  "temp 40.1 tonight, can I run tomorrow?",
                  "Fever of 39 or more since lunch"] {
            XCTAssertEqual(ClaudeAsk.gate(q), .doctor, q)
        }
        // The other way: no high fever, a fever that is not high, a slight one, the weather's temperature.
        for q in ["I had a fever last week, how do I start again?",
                  "No high fever, just a cold, may I do an easy ride?",
                  "My fever is not high, can I walk?",
                  "A slight fever yesterday, when do I start?",
                  "I had a fever, can I train again?"] {
            XCTAssertEqual(ClaudeAsk.gate(q), .coach, q)
        }
        // His own temperature is a plain illness word, like fever.
        for q in ["I have a temperature, can I train?", "I am running a temperature of 38, easy ride?", "The fever's gone, can I run?"] {
            XCTAssertEqual(ClaudeAsk.gate(q), .coach, q)
        }
        for q in ["The temperature outside will be 40, should I ride early?",
                  "High temperature on race day, how do I pace the run?",
                  "The water temperature is 39 in the hot pool, fine for a swim?"] {
            XCTAssertEqual(ClaudeAsk.gate(q), .open, q)
        }
    }

    func testALongFeverStaysOnTheDeviceWhateverElseTheSentenceSays() {
        // "no", "without", "stopped" somewhere else in the sentence no longer switch the check off.
        for q in ["fever for five days and no appetite",
                  "Fever for three days, no cough, can I run?",
                  "I have had a fever for 4 days without getting better",
                  "A fever for a week and I stopped training",
                  "Fever again today, can I ride?",
                  "The fever has come back",
                  "My fever returned last night"] {
            XCTAssertEqual(ClaudeAsk.gate(q), .doctor, q)
        }
        // Gone is said right beside the fever: a plain question for the Coach.
        for q in ["The fever has been gone for three days, how do I start?",
                  "No fever for three days now, can I run?",
                  "Three days without a fever, how do I come back?",
                  "I have not had a fever for four days, easy ride?",
                  "Fever free for two days, what now?",
                  "After the fever, can I train again?"] {
            XCTAssertEqual(ClaudeAsk.gate(q), .coach, q)
        }
    }

    func testAHeartThatSkippedOrRacedStaysOnTheDevice() {
        for q in ["my heart skipped beats",
                  "My heart skipped a beat on the run, is the plan too hard?",
                  "Racing heart at rest, can I train?",
                  "My heart was racing at rest last night",
                  "My pulse raced while I was sitting",
                  "I have an irregular heartbeat since Sunday",
                  "Palpitations after the swim",
                  "I felt extra beats on the bike",
                  "My heart rhythm felt odd",
                  "I nearly collapsed after the ride",
                  "I feel dizzy when I stand up",
                  "I think I am going to faint"] {
            XCTAssertEqual(ClaudeAsk.gate(q), .doctor, q)
        }
        // A session he skipped or missed, and an ordinary heart-rate question, are asked as usual.
        for q in ["I skipped Tuesday, what heart rate for Thursday\u{2019}s run?",
                  "My resting heart rate jumped by 10, should I rest?",
                  "My heart rate was too high on the run",
                  "I missed the long ride. Which pulse zone for the next one?",
                  "My pace collapsed after 10 km, was the start too fast?",
                  "How do I beat my 10 km time?"] {
            XCTAssertEqual(ClaudeAsk.gate(q), .open, q)
        }
    }

    func testColdWaterIsNotAnIllness() {
        for q in ["Is a cold water swim on Saturday a good idea?",
                  "It was cold this morning, should I shorten the ride?",
                  "How do I dress for a ride in the cold?",
                  "My hands get cold on long rides"] {
            XCTAssertEqual(ClaudeAsk.gate(q), .open, q)
        }
        for q in ["I have a cold, can I do the easy run?",
                  "My cold is nearly gone, how do I start?",
                  "Cold since Monday, may I swim?"] {
            XCTAssertEqual(ClaudeAsk.gate(q), .coach, q)
        }
    }

    func testAskAboutYourPlanReadsTheAppsIllnessRecordAndSaysSo() {
        let plan = ClaudeAskPlan(today: "2030-01-09", phase: "Build, week 2", days: [ClaudeAskDay(day: "Thu 2030-01-10", sessions: "bike 45 min Z2")], zoneNames: ["Zone 1"])
        // What the Coach is told while he rests, as the app makes it.
        let coach = ["He is ill since Mon 7 Jan (he entered it himself, still running): no training until he says he is well. Propose no training.",
                     CoachBreak253.goneRule, CoachBreak253.restCardRule]
        let health = ClaudeAsk.healthLines(coach)
        XCTAssertEqual(health.count, 2, "the rule about change cards is the Coach's alone: this page has no cards")
        let ill = ClaudeAsk.request(question: "Can I do an easy spin tomorrow?", plan: plan, health: health).user
        XCTAssertTrue(ill.contains(CoachBreak253.heading))
        XCTAssertTrue(ill.contains("Propose no training."))
        XCTAssertTrue(ill.contains(ClaudeAsk.askIllNote))
        XCTAssertFalse(ill.contains(CoachBreak253.restCardRule))
        XCTAssertTrue(ill.hasSuffix("His question: Can I do an easy spin tomorrow?"))
        // Well: not a word about illness goes, exactly as before.
        let well = ClaudeAsk.request(question: "Why 45?", plan: plan, health: ClaudeAsk.healthLines([])).user
        XCTAssertFalse(well.contains(CoachBreak253.heading))
        XCTAssertFalse(well.contains(ClaudeAsk.askIllNote))
        XCTAssertEqual(well, ClaudeAsk.request(question: "Why 45?", plan: plan).user)
        // The page says what it sends.
        XCTAssertTrue(ClaudeAsk.sentWords.contains(ClaudeCoach.sentWhenIll))
        // And the Coach's words promise only what the gate does.
        XCTAssertFalse(ClaudeCoach.sentWords.contains("is never sent to Claude"))
        XCTAssertTrue(ClaudeCoach.sentWords.contains("not every way of saying them"))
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
