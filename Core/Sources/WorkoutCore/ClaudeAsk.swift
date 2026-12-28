import Foundation

/*
 * "Ask about your plan": the pure part.
 *
 * He types a question; Claude explains the plan and the rule book INSIDE the
 * rule book. It never changes the plan, and its answer has no button that
 * does: when he asks for a change it says what the rule book allows and points
 * to the app's own buttons (Move, Change, the suggestion card). A question
 * with a warning sign (chest, breath, dizzy, passed out, a racing heart, a high,
 * long or returning fever), pain or an injury never leaves the phone: the app answers it itself
 * with one fixed line. 2.53: a plain "I have been ill" is put to the Coach,
 * who speaks about training only; the app adds the doctor line under it
 * (see `gate`). Everything Claude writes passes the same word check as the rest.
 */

/* One coming or past day of the plan, as one short line ("Tue bike 60 min Z2; strength 30 min"). */
public struct ClaudeAskDay: Equatable, Sendable {
    public var day: String
    public var sessions: String
    public init(day: String, sessions: String) { self.day = day; self.sessions = sessions }
}

public struct ClaudeAskPlan: Equatable, Sendable {
    public var today: String
    /* "Build 2, week 12, test week" */
    public var phase: String
    /* The current week and the next two, day by day. */
    public var days: [ClaudeAskDay]
    /* Names only: "Zone 1", "Zone 2" … never a figure. */
    public var zoneNames: [String]

    public init(today: String, phase: String, days: [ClaudeAskDay], zoneNames: [String]) {
        self.today = today; self.phase = phase; self.days = days; self.zoneNames = zoneNames
    }
}

public struct ClaudeAskItem: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public let at: Date
    public let question: String
    public let answer: String
    /* The app's own fixed answer: nothing was sent. */
    public let local: Bool
    public init(id: UUID = UUID(), at: Date, question: String, answer: String, local: Bool = false) {
        self.id = id; self.at = at; self.question = question; self.answer = answer; self.local = local
    }
}

public enum ClaudeAsk {
    public static let maxTokens = 4000   // 2.74: thinking counts toward it too (before: 1200)
    public static let longestQuestion = 300
    public static let longestAnswer = 900
    public static let kept = 5

    public static let examples = ["Why is Thursday\u{2019}s bike only 45 minutes?",
                                  "What does this week\u{2019}s easy week change?",
                                  "Can I move Saturday\u{2019}s long run to Sunday?"]

    public static let sentWords = "Your question, this week and the next two weeks of the plan (day, sport, minutes, effort), the phase, the rule book\u{2019}s limits in words, and the names of your zones \u{2014} no figures, no names, no notes. \(ClaudeCoach.sentWhenIll) A question in which the app finds illness or pain is not sent: the app answers it with the doctor line. It knows the usual words, not every way of saying them."
    public static let costWords = "Costs a few cents from your Claude credit; never more than 12 US dollars a month."
    public static let didNotPass = "Claude\u{2019}s answer did not pass the app\u{2019}s check \u{2014} nothing shown."
    public static let nothingCame = "No answer came back. Try again in a minute."
    public static let noChange = "Claude explains only. To change something, use Move or Change on a session, or the suggestion card on Today."
    /* A warning sign, pain or an injury is never put to Claude: the app says this instead. (2.56: no page to point to any more.) */
    public static let doctorLine = "That is a question for a doctor."
    /* 2.53: the app's own line under every Coach answer to "I have been ill". */
    public static let doctorPointer = "For the illness itself, ask a doctor."
    /*
     * 2.53, second fix round: "Ask about your plan" knows what the app knows of an illness, a rest or the way back
     * — the same lines the Coach gets (CoachBreak253.lines), without the two rules about change cards (there are
     * no cards here). What Claude reads after them, never shown to him:
     */
    public static let askIllNote = "The app's record above comes first. While it says he is sick: say that training is paused until he taps I am back on Today, and suggest no session, however easy. When he is back his plan goes on as written. Nothing medical; the app adds its own doctor line under your answer."
    public static func healthLines(_ coach: [String]) -> [String] {
        coach.filter { $0 != CoachBreak253.restCardRule }
    }

    /* 2.53: what Claude reads with a question that speaks of being ill (never shown to him). */
    public static let coachIllNote = "He speaks of being ill or having been ill. Answer as his coach about training only: how to come back, and what the app's own record says. No diagnosis, no medicine. The app adds the doctor line under your answer."

    public static let system = """
    Always say bike, never ride.
    You explain ONE athlete's training plan and the app's rule book, in plain British English, in at most 120 words. Answer only from the plan and rules you are given, inside them. You never change the plan.
    If he wants a change, say what the rule book allows and point to the app's own buttons: Move or Change on a session, or the suggestion card on Today. Never offer a button or a step of your own.
    No medical advice: for illness or pain say only "That is a question for a doctor". Never promise or guess race times. Say "Zone 2", never heart rate, pulse or HRV. Never mention sleep.
    Reply with the JSON only: {"answer": "<text>"}.
    """

    // MARK: the gate

    /*
     * 2.53: three answers to "is this about illness or pain?".
     *   .open   no such word: asked as it is;
     *   .coach  a plain illness word only (ill, sick, a cold, flu, fever, a sore throat, not well):
     *           the Coach is asked and speaks about training; the app adds `doctorPointer` under the answer;
     *   .doctor a warning sign (chest, breath, dizzy, faint or passed out, vomiting, a headache, a racing or
     *           uneven heart or one that skipped beats, blood, a high fever or one of 39 or more, one that
     *           lasts days or came back, an illness getting worse), pain, an injury or a question about
     *           medicine (antibiotics too): the app answers with `doctorLine`, and nothing is sent.
     * It is a list of the usual words, not an understanding of the sentence: a warning sign said in other
     * words can still pass (the words shown to him say so: ClaudeCoach.sentWords).
     * A warning sign always wins over a plain word. The word "doctor" alone is no warning sign: "my doctor
     * has cleared me", or a doctor beside a plain illness word, goes to the Coach; a doctor who said no does not.
     */
    public enum IllnessGate: Equatable, Sendable { case open, coach, doctor }

    /* Plain illness: the Coach may speak about the training around it. */
    private static let plainIll: Set<String> = ["ill", "illness", "sick", "sickness", "fever", "feverish", "flu", "cold", "colds",
                                                 "covid", "cough", "coughs", "coughing"]
    /* A doctor's business, never a coach's. */
    private static let doctorWords: Set<String> = ["nausea", "hurt", "hurts", "hurting", "pain", "pains", "painful", "ache",
                                                    "aches", "aching", "niggle", "niggles", "symptom", "symptoms", "blood", "heartbeat",
                                                    "puke", "puked", "puking", "migraine"]
    private static let doctorPrefixes = ["injur", "medic", "diagnos", "infect", "chest", "faint", "dizz", "breathless", "palpitat", "bleed", "vomit", "antibiotic", "headache",
                                         "arrhythm", "fibrillat", "tachycard"]
    private static let heartWords: Set<String> = ["heart", "pulse", "heartbeat"]
    private static let unevenWords: Set<String> = ["racing", "races", "uneven", "unevenly", "irregular", "irregularly", "skipping", "skips", "flutter", "flutters",
                                                   "fluttering", "fluttered", "pounding", "pounded", "thumping", "thumped", "stumbling", "stumbled"]
    /* Second fix round: what the heart DID, in the past — only right after the heart word ("my heart skipped", "my pulse raced"): "skipped" and "missed" alone are sessions. */
    private static let heartDid: Set<String> = ["skipped", "skip", "raced", "missed", "rhythm"]
    /* "skipped a beat", "extra beats", "an irregular beat". */
    private static let beatBefore: Set<String> = ["skipped", "skipping", "skips", "skip", "missed", "missing", "misses", "extra", "irregular", "uneven", "dropped", "dropping"]
    private static let backWords: Set<String> = ["back", "again", "returned", "returns"]
    /* "a cold" is the illness unless it is plainly the weather or the water: "cold water", "a cold morning", "it was cold", "in the cold". */
    private static let beforeColdWeather: Set<String> = ["too", "very", "so", "is", "was", "are", "were", "get", "gets", "getting", "got", "feel", "feels", "felt",
                                                         "how", "when", "it's", "be", "stay", "keep", "freezing", "bitterly"]
    private static let coldThings: Set<String> = ["water", "weather", "morning", "mornings", "day", "days", "evening", "night", "nights", "shower", "showers", "pool", "lake", "sea",
                                                  "air", "wind", "outside", "conditions", "rain", "swim", "swims", "ride", "rides", "bike", "bikes", "run", "runs", "start", "bath", "plunge",
                                                  "temperatures", "feet", "hands", "fingers", "toes", "legs", "muscles", "season", "months", "winter"]
    private static let worseWords: Set<String> = ["worse", "worsening"]

    private static func words(_ text: String) -> [String] {
        plainMarks(text).split(whereSeparator: { !($0.isLetter || $0 == "'") }).map(String.init)
    }

    /* Small letters, straight apostrophes, and "can not" as one word. */
    private static func plainMarks(_ text: String) -> String {
        text.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
            .replacingOccurrences(of: "can not ", with: "cannot ").replacingOccurrences(of: "could not ", with: "couldn't ")
    }

    // MARK: 2.53 warning signs that take more than one word

    private static let cannotWords: Set<String> = ["cannot", "can't", "cant", "couldn't", "couldnt", "unable", "hardly", "barely", "hard",
                                                   "harder", "difficult", "trouble", "struggle", "struggled", "struggling"]
    private static let betweenBreath: Set<String> = ["to", "even", "really", "properly", "fully"]

    /* "passed out", "threw up", "I collapsed", "can't breathe", "trouble breathing". A swim question about breathing is none of these. */
    private static func collapseOrBreath(_ w: [String]) -> Bool {
        for (i, word) in w.enumerated() {
            let one = i > 0 ? w[i - 1] : "", two = i > 1 ? w[i - 2] : "", next = i + 1 < w.count ? w[i + 1] : ""
            switch word {
            case "out": if ["pass", "passed", "passing", "black", "blacked", "blacking"].contains(one) { return true }
            case "up": if ["throw", "threw", "throwing", "thrown"].contains(one) { return true }
            case "collapsed": if ["i", "i've", "ive", "have", "had", "nearly", "almost", "just"].contains(one) { return true }   // not "my pace collapsed"
            case "breathe": if cannotWords.contains(one) || (betweenBreath.contains(one) && cannotWords.contains(two)) { return true }
            case "breath": if one == "my", two == "catch", w[..<i].suffix(4).contains(where: cannotWords.contains) { return true }
            case "breathing":
                if ["trouble", "difficulty", "difficulties", "painful", "laboured", "labored", "stopped"].contains(one)
                    || ["trouble", "difficulty", "difficulties"].contains(next) { return true }
            default: break
            }
        }
        return false
    }

    private static let countWords: Set<String> = ["two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "several", "few", "couple", "many"]
    /* A number before one of these is no temperature ("40 min"). */
    private static let figureUnits: Set<String> = ["min", "mins", "minute", "minutes", "m", "metres", "meters", "km", "k", "mi", "mile", "miles", "h", "hour",
                                                   "hours", "s", "sec", "seconds", "w", "watts", "percent", "bpm", "laps", "reps", "day", "days", "week", "weeks", "years"]

    /* Second fix round: "a high fever", "the fever is very high" — no figure needed. */
    private static let highWords: Set<String> = ["high", "higher", "bad", "severe", "raging", "burning", "terrible", "awful", "strong", "heavy", "serious", "nasty",
                                                 "rising", "climbing", "spiking", "spiked", "soaring"]
    private static let veryWords: Set<String> = ["very", "really", "quite", "so", "too", "pretty", "rather"]
    private static let linkWords: Set<String> = ["is", "was", "got", "gets", "getting", "went", "goes", "has", "been", "became", "feels", "felt", "seems", "still",
                                                 "now", "running", "stays", "stayed", "remains", "'s"]
    private static let notWords: Set<String> = ["no", "not", "without", "never", "isn't", "wasn't", "hardly", "barely", "haven't", "havent", "hasn't", "hasnt",
                                                "didn't", "didnt", "don't", "dont", "doesn't"]
    /* Right after the fever: it is over. */
    private static let goneWords: Set<String> = ["gone", "stopped", "free", "broke", "broken", "left", "ended", "passed", "disappeared", "down", "normal"]
    /* A temperature beside one of these is the weather's or the water's, not his. */
    private static let outsideWords: Set<String> = ["outside", "outdoors", "weather", "water", "pool", "lake", "sea", "air", "forecast", "sun", "shade", "room", "race"]

    /* A high fever, one of 39 or more (102 in Fahrenheit), or one that has lasted days. One that is gone is neither. */
    private static func highOrLongFever(_ text: String, plain: Bool) -> Bool {
        // Words and figures, a figure apart from its unit: "39,5°C" → "39.5", "c"; "40km" → "40", "km".
        var t: [String] = []
        for raw in plainMarks(text).replacingOccurrences(of: "%", with: " percent ")
            .split(whereSeparator: { !($0.isLetter || $0.isNumber || "'.,".contains($0)) }) {
            let word = raw.trimmingCharacters(in: CharacterSet(charactersIn: ".,'")).replacingOccurrences(of: ",", with: ".")
            let figure = word.prefix { $0.isNumber || $0 == "." }
            if !figure.isEmpty { t.append(String(figure)) }
            if figure.count < word.count { t.append(String(word.dropFirst(figure.count))) }
        }
        func at(_ i: Int) -> String { t.indices.contains(i) ? t[i] : "" }
        let fevers = t.indices.filter { ["fever", "feverish", "fever's"].contains(t[$0]) }
        // "My temperature was 39.5", "I have a temperature of 40"; never "a temperature of 30 outside".
        func feverFigure(_ i: Int) -> Bool {
            guard let n = Double(at(i)), (39..<44).contains(n) || (102..<110).contains(n) else { return false }
            return !figureUnits.contains(at(i + 1)) && !["week", "zone", "age", "aged"].contains(at(i - 1))
        }
        let having: Set<String> = ["have", "had", "has", "got", "with", "running"]
        let temperatures = t.indices.filter { t[$0] == "temperature" || t[$0] == "temp" }
        let outside = t.contains(where: outsideWords.contains)
        // "My temperature was 39.5", "I have a temperature of 40", "Temperature 39.8 this morning"; never "a temperature of 30 outside".
        let ownTemperature = temperatures.contains { i in
            plain || at(i - 1) == "my" || (at(i - 1) == "a" && having.contains(at(i - 2)))
                || (!outside && (i + 1...i + 3).contains(where: feverFigure))
        }
        // "a high fever", "a very high fever", "the fever is really high", "I have a high temperature" — never "no high fever", "the fever is not high".
        func saidHigh(_ i: Int, temperature: Bool) -> Bool {
            // Before it: "high fever", "high grade fever", "a very high temperature".
            var b = i - 1
            if at(b) == "grade" { b -= 1 }
            if highWords.contains(at(b)), !(b - 3...b - 1).contains(where: { notWords.contains(at($0)) }) {
                // A temperature must be his own: "my …", "I have a …", or beside a plain illness word.
                if !temperature || plain || (b - 4...b - 1).contains(where: { at($0) == "my" || having.contains(at($0)) }) { return true }
            }
            // After it: "the fever is high", "my temperature was really high" — only linking words between.
            var a = i + 1
            while a <= i + 4, linkWords.contains(at(a)) || veryWords.contains(at(a)) { a += 1 }
            return a > i + 1 && highWords.contains(at(a)) && (!temperature || plain || at(i - 1) == "my")
        }
        if fevers.contains(where: { saidHigh($0, temperature: false) }) { return true }
        if !outside, temperatures.contains(where: { saidHigh($0, temperature: true) }) { return true }
        guard !fevers.isEmpty || ownTemperature else { return false }

        if t.indices.contains(where: feverFigure) { return true }

        // Gone: only the words right beside the fever count ("the fever has gone", "no fever", "three days without a fever"),
        // so "fever for five days and no appetite" is still a long fever.
        let gone = (fevers + temperatures).contains { i in
            (i + 1...i + 4).contains(where: { goneWords.contains(at($0)) }) || (i - 3...i - 1).contains(where: { notWords.contains(at($0)) || at($0) == "free" })
        }
        guard !gone else { return false }
        for i in fevers {
            // "a fever since Monday"
            if let s = (i + 1...i + 2).first(where: { at($0) == "since" }), !["", "this", "today", "yesterday", "last"].contains(at(s + 1)) { return true }
        }
        for i in t.indices where ["days", "nights", "week", "weeks"].contains(t[i]) {
            // "for five days", "a couple of days", "a week", "for days"; not "in 3 days", "two weeks later".
            var c = i - 1
            if at(c) == "of" { c -= 1 }
            let counted = countWords.contains(at(c)) || (Double(at(c)) ?? 0) >= 2
                || (t[i] == "week" && ["a", "one", "whole"].contains(at(c))) || (t[i] != "week" && at(c) == "for")
            guard counted, !["in", "within", "next"].contains(at(c - 1)), !["later", "after", "before", "off"].contains(at(i + 1)) else { continue }
            if at(i + 1) == "ago", !t.contains("started"), !t.contains("began") { continue }
            return true
        }
        return false
    }

    private enum DoctorSaid { case nothing, yes, no, named }

    /* What stands within a few words after "doctor": cleared, not cleared, or only the word. */
    private static func doctorSaid(_ w: [String]) -> DoctorSaid {
        guard let i = w.firstIndex(where: { ["doctor", "doctors", "doctor's"].contains($0) }) else { return .nothing }
        let after = w[(i + 1)...].prefix(6)
        let no: Set<String> = ["not", "no", "never", "cannot", "can't", "hasn't", "hasnt", "haven't", "didn't", "doesn't", "don't", "mustn't", "shouldn't", "won't", "isn't"]
        if after.prefix(5).contains(where: no.contains) { return .no }
        if after.contains(where: ["cleared", "clears", "okayed", "approved", "allowed", "allows"].contains) { return .yes }
        if after.contains(where: ["say", "says", "said", "told", "thinks"].contains),
           after.contains(where: ["can", "may", "ok", "okay", "fine", "healthy", "fit"].contains) { return .yes }
        return .named
    }

    public static func gate(_ question: String) -> IllnessGate {
        let w = words(question)
        var has = Set(w)
        var soreThroat = false, soreElse = false, feverBack = false, heartOdd = false, aCold = false, ownTemperature = false
        for (i, word) in w.enumerated() {
            if word == "sore" {
                if i + 1 < w.count, w[i + 1] == "throat" { soreThroat = true } else { soreElse = true }
            }
            // "the fever came back", "fever again": within the next four words — the fever, not he
            // ("after the fever, can I train again?" is a plain question).
            if word == "fever" || word == "feverish" {
                let next = Array(w[(i + 1)...].prefix(4))
                if let b = next.firstIndex(where: backWords.contains), !next[..<b].contains(where: { $0 == "i" || $0 == "we" }) { feverBack = true }
            }
            // "my heart skipped beats", "my pulse raced", "skipped a beat".
            if heartWords.contains(word), w[(i + 1)...].prefix(2).contains(where: heartDid.contains) { heartOdd = true }
            if word == "beat" || word == "beats" {
                let one = i > 0 ? w[i - 1] : "", two = i > 1 ? w[i - 2] : ""
                if beatBefore.contains(one) || (["a", "some", "several", "few", "two", "three"].contains(one) && beatBefore.contains(two)) { heartOdd = true }
            }
            // "my temperature", "I have a temperature": his own, a plain illness word like "fever" (the weather's is not).
            if word == "temperature" || word == "temp" {
                let one = i > 0 ? w[i - 1] : "", two = i > 1 ? w[i - 2] : ""
                if one == "my" || (one == "a" && ["have", "had", "has", "got", "with", "running"].contains(two)) { ownTemperature = true }
            }
            // "a cold", "my cold" — not "cold water", "a cold morning", "it was cold", "in the cold".
            if word == "cold" {
                let one = i > 0 ? w[i - 1] : "", two = i > 1 ? w[i - 2] : "", next = i + 1 < w.count ? w[i + 1] : ""
                if !coldThings.contains(next), !beforeColdWeather.contains(one), !(one == "the" && two == "in") { aCold = true }
            }
        }
        if !aCold { has.remove("cold") }
        let plain = !has.isDisjoint(with: plainIll) || has.contains("fever's") || ownTemperature
            || NotWellWords.saysNotWell(question)   // 2.50 (T10): "unwell" and "not well"
        let doctor = w.contains { doctorWords.contains($0) || doctorPrefixes.contains(where: $0.hasPrefix) }
            || soreElse || feverBack || heartOdd
            || (!has.isDisjoint(with: heartWords) && !has.isDisjoint(with: unevenWords))
            || (has.contains("breath") && (has.contains("short") || has.contains("shortness")))
            || ((plain || soreThroat) && !has.isDisjoint(with: worseWords))
            || collapseOrBreath(w)
            || (plain && !has.isDisjoint(with: ["breath", "breathe", "breathing"]))
            || highOrLongFever(question, plain: plain)
        if doctor { return .doctor }
        let ill = plain || soreThroat
        switch doctorSaid(w) {
        case .no: return .doctor
        case .yes: return .coach
        case .named: return ill ? .coach : .doctor
        case .nothing: return ill ? .coach : .open
        }
    }

    /* Whether the question touches illness or pain at all (either kind). "Ask about your plan" and the Sunday check-in read this. */
    public static func isAboutIllness(_ question: String) -> Bool { gate(question) != .open }

    /* The question as it is sent: one line, control marks gone, not too long; nil when nothing is left. */
    public static func cleanQuestion(_ raw: String) -> String? {
        let scalars = raw.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) || $0 == "\n" }
        let one = ClaudeWords.oneLine(String(String.UnicodeScalarView(scalars)))
        guard !one.isEmpty else { return nil }
        return String(one.prefix(longestQuestion))
    }

    // MARK: the rule book in words

    public static func rulesInWords(_ s: RuleBookSettings = RuleBookSettings()) -> String {
        let ramp = Int(((s.rampCeiling - 1) * 100).rounded())
        let step = Int((s.longStepFraction * 100).rounded())
        return [
            "Friday is the rest day: a change never leaves a training session on a Friday.",
            "A change never makes two hard days in a row (the plan\u{2019}s own pairs are left alone).",
            "A week never goes over the planned minutes it first had.",
            "A week may grow only up to \(ramp) per cent above the average of the last \(s.rampWeeks) weeks.",
            "A long bike or long run grows a step at a time: about \(step) per cent, at least \(s.longStepMinRide) minutes for a bike and \(s.longStepMinRun) for a run, from the longest of the last \(s.lookBackDays) days.",
            "Protected sessions (the starred main sessions, easy weeks and the taper) are never cut, shortened, made easier or moved by a suggestion; easy weeks and the taper only get easier.",
            "A suggestion never makes anything harder or longer and never adds a session.",
            "A missed session is gone for ever: nothing is made up, done later or added elsewhere.",
            "The Monday swim never goes two weeks running.",
            "While he is sick nothing is suggested; he says which days he is sick and when he is back, and then his plan goes on in full.",
            "Calm: one open suggestion, one a day, \(s.cardsPerSevenDays) a week, none in race week (week \(s.raceWeek)); a change he took is left alone for a week.",
            "A suggestion comes only from a fixed menu of moves, and nothing in the plan moves without his own tap. He can always change a session himself with Move or Change; the app then shows one calm grey line if that breaks a rule, and lets him go on.",
        ].map { "- " + $0 }.joined(separator: "\n")
    }

    // MARK: what is sent

    /* `health` = healthLines(CoachBreak253.lines(…)); empty when the app knows of no illness, rest or break: then nothing about it is sent. */
    public static func request(question: String, plan: ClaudeAskPlan, settings: RuleBookSettings = RuleBookSettings(),
                               health: [String] = []) -> (system: String, user: String) {
        var lines: [String] = []
        lines.append("Today is \(plan.today).")
        if !plan.phase.isEmpty { lines.append("The phase: \(plan.phase).") }
        if !health.isEmpty {
            lines.append("")
            lines.append(CoachBreak253.heading)
            lines.append(contentsOf: health)
            lines.append(askIllNote)
        }
        lines.append("")
        lines.append("The rule book's limits, in words:")
        lines.append(rulesInWords(settings))
        lines.append("")
        lines.append("His zones (names only): " + (plan.zoneNames.isEmpty ? "none entered" : plan.zoneNames.joined(separator: ", ")) + ".")
        lines.append("")
        lines.append("The plan, this week and the next two (minutes; done or missed where it is):")
        for d in plan.days { lines.append("\(d.day): \(d.sessions)") }
        lines.append("")
        lines.append("His question: \(question)")
        return (system, lines.joined(separator: "\n"))
    }

    public static func body(system: String, user: String) -> Data {
        let schema: [String: Any] = [
            "type": "object",
            "properties": ["answer": ["type": "string"]],
            "required": ["answer"],
            "additionalProperties": false,
        ]
        let root: [String: Any] = [
            "model": ClaudePick.model,
            "max_tokens": maxTokens,
            "fallbacks": "default",
            "output_config": ["effort": "low", "format": ["type": "json_schema", "schema": schema]],
            "system": system,
            "messages": [["role": "user", "content": user]],
        ]
        return (try? JSONSerialization.data(withJSONObject: root, options: [.sortedKeys])) ?? Data()
    }

    // MARK: what comes back

    /* The answer as it may be shown, or nil: short, plain text, no medical words, passes the rule book's word check. */
    public static func cleanAnswer(_ raw: String) -> String? {
        let text = ClaudeWords.oneLine(raw)
        guard !text.isEmpty, text.count <= longestAnswer, ClaudeWords.passes(text, allowPraise: true) else { return nil }
        return text
    }

    public static func read(_ data: Data) -> String? {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let stop = root["stop_reason"] as? String, stop == "end_turn" || stop == "stop_sequence",
              let blocks = root["content"] as? [[String: Any]],
              let text = blocks.first(where: { ($0["type"] as? String) == "text" })?["text"] as? String,
              let inner = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any],
              let answer = inner["answer"] as? String else { return nil }
        return cleanAnswer(answer)
    }

    /* DEBUG pictures and the fake switch. */
    public static let inventedQuestion = "Why is Thursday\u{2019}s bike only 45 minutes?"
    public static let inventedAnswer = "Thursday is the lighter day between the Wednesday run and the long bike on Saturday, so the plan keeps it short and easy. The rule book does not let a suggestion make a session longer. If you want it different, use Move or Change on that session; the app will show one grey line if it breaks a rule, and you can still go on."

    // MARK: the plan as text

    /* This week and the next two, day by day, from the app's own plan. Titles are left out: only day, sport, minutes and effort. */
    public static func plan(book: PlanBook, today: String) -> ClaudeAskPlan {
        let monday = PlanView.weekStart(today)
        var days: [ClaudeAskDay] = []
        for i in 0..<21 {
            let day = PlanView.addDays(monday, i)
            let of = book.sessions.filter { $0.dayKey == day && $0.discipline.id != "rest" }
            let names = ClaudeExport.weekdays
            let text = of.isEmpty ? "rest" : of.map { w -> String in
                var s = w.discipline.label
                if let p = Plan.plannedSeconds(w, book.mapping), p > 0 { s += " \(ClaudeExport.figure(p / 60)) min" }
                if !w.planned.intensity.isEmpty { s += " " + w.planned.intensity }
                if w.missed { s += " (missed)" } else if w.logged { s += " (done)" }
                return s
            }.joined(separator: "; ")
            days.append(ClaudeAskDay(day: "\(names[i % 7]) \(day)", sessions: text))
        }
        var phase = ""
        if let w = book.weeks.first(where: { $0.monday == monday }) {
            phase = "\(w.phase.isEmpty ? "no named phase" : w.phase), week \(w.number)" + (w.tag.isEmpty ? "" : ", " + w.tag.lowercased())
        }
        var zones: [String] = []
        if let z = book.zones {
            for table in z.tables {
                for row in table.rows where !zones.contains(row.label) { zones.append(row.label) }
            }
        }
        return ClaudeAskPlan(today: today, phase: phase, days: days, zoneNames: Array(zones.prefix(12)))
    }
}

// MARK: - kept on the device

public protocol ClaudeAskStoring {
    func load() -> [ClaudeAskItem]
    func save(_ items: [ClaudeAskItem])
}

/* Per device: the last five questions and answers, in UserDefaults. */
public struct UserDefaultsAskStore: ClaudeAskStoring {
    static let key = "claude-ask-history"
    let defaults: UserDefaults
    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public func load() -> [ClaudeAskItem] {
        guard let data = defaults.data(forKey: Self.key) else { return [] }
        return (try? JSONDecoder().decode([ClaudeAskItem].self, from: data)) ?? []
    }

    public func save(_ items: [ClaudeAskItem]) {
        if items.isEmpty { defaults.removeObject(forKey: Self.key); return }
        if let data = try? JSONEncoder().encode(items) { defaults.set(data, forKey: Self.key) }
    }
}

extension Array where Element == ClaudeAskItem {
    /* Newest first, the last five. */
    public func adding(_ item: ClaudeAskItem) -> [ClaudeAskItem] {
        Array(([item] + self).prefix(ClaudeAsk.kept))
    }
}
