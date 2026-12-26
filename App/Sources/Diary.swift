import Foundation
import SwiftUI
import WorkoutCore

/*
 * What he tells the app and the plan has no column for: how he felt each
 * morning, and how hard a workout was that lives in Apple Health and not in
 * the plan. Kept in one small file on each device and, since 2.1, shared with
 * his other devices through iCloud (DiaryDoc: the newest answer per day
 * wins) — the plan itself is not touched by any of it.
 *
 * It also keeps the last list of workouts Health handed over, so the Load
 * card can draw at once and Health is asked only for what is new.
 */
@MainActor
final class Diary: ObservableObject {
    static let shared = Diary()

    @Published private(set) var feel = FeelLog()
    /* How hard a Health workout was, 1 to 10, by the workout's own id. */
    @Published private(set) var answers: [String: Double] = [:]
    /* The workouts Health held when it was last asked (eight weeks back). */
    @Published private(set) var found: [Load.Found] = []
    /* When each answer was given ("feel:<day>", "answer:<id>"), so the newest wins between devices. */
    private var stamps: [String: Date] = [:]
    /* Day → the other app that gave that morning's answer ("morning" = Magic Morning); none when he answered here. */
    @Published private(set) var feelFrom: [String: String] = [:]
    /* Day → the few words he added to that morning's answer (2.10). */
    @Published private(set) var notes: [String: String] = [:]

    /* A change here: iCloud is met a moment later. */
    var onChange: (() -> Void)?
    /* 2.48: the file was there at the start but could not be read. It is put aside before anything is written (KeptFile). */
    private var unread = false

    private struct Saved: Codable {
        var feel = FeelLog()
        var answers: [String: Double] = [:]
        var found: [Load.Found] = []
        var stamps: [String: Date] = [:]
        var feelFrom: [String: String] = [:]
        var notes: [String: String] = [:]

        init(feel: FeelLog, answers: [String: Double], found: [Load.Found], stamps: [String: Date], feelFrom: [String: String],
             notes: [String: String]) {
            self.feel = feel; self.answers = answers; self.found = found; self.stamps = stamps; self.feelFrom = feelFrom
            self.notes = notes
        }

        /* A field that is missing is an older file, and gets its default — never "unreadable, start empty". */
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            feel = try c.decodeIfPresent(FeelLog.self, forKey: .feel) ?? FeelLog()
            answers = try c.decodeIfPresent([String: Double].self, forKey: .answers) ?? [:]
            found = (try? c.decodeIfPresent([Load.Found].self, forKey: .found)) ?? []
            stamps = (try? c.decodeIfPresent([String: Date].self, forKey: .stamps)) ?? [:]
            feelFrom = (try? c.decodeIfPresent([String: String].self, forKey: .feelFrom)) ?? [:]
            notes = (try? c.decodeIfPresent([String: String].self, forKey: .notes)) ?? [:]
        }
    }

    /* How many weeks the Load card draws, this one included. */
    static let weeks = 8

    private var fileURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("diary.json")
    }

    init() {
        #if DEBUG
        let env = ProcessInfo.processInfo.environment
        if env["AMSWS_RESET"] != nil { try? FileManager.default.removeItem(at: fileURL) }
        #endif
        if let data = try? Data(contentsOf: fileURL), let saved = try? JSONDecoder().decode(Saved.self, from: data) {
            feel = saved.feel
            answers = saved.answers
            found = saved.found
            stamps = saved.stamps
            feelFrom = saved.feelFrom
            notes = saved.notes
        } else if FileManager.default.fileExists(atPath: fileURL.path) {
            unread = true
        }
        #if DEBUG
        // AMSWS_FEEL=4 answers this morning's question for a picture; "week"
        // fills a fortnight of mornings so the Mornings bars have something to draw.
        if let raw = env["AMSWS_FEEL"] {
            let today = env["AMSWS_TODAY"] ?? PlanView.todayKey()
            if raw == "week" {
                let pattern = [3, 4, 4, 2, 3, 5, 4, 3, 0, 4, 2, 3, 4]
                for (i, n) in pattern.enumerated() {
                    if let f = Feel(rawValue: n) { feel.set(f, on: PlanView.addDays(today, i - pattern.count)) }
                }
            } else if let n = Int(raw), let f = Feel(rawValue: n) {
                feel.set(f, on: today)
            }
        }
        // AMSWS_FEEL_NOTE=1: Good is picked and the card waits in its comment step.
        if env["AMSWS_FEEL_NOTE"] != nil {
            feel.set(.good, on: env["AMSWS_TODAY"] ?? PlanView.todayKey())
        }
        #endif
    }

    private func save() {
        // 2.48: never a fresh diary over one that could not be read — that one is kept under a dated name first.
        // 2.64: it reads now (the device was locked at the start): what was entered since joins it.
        if unread, let held = (try? Data(contentsOf: fileURL)).flatMap({ try? JSONDecoder().decode(Saved.self, from: $0) }) {
            unread = false
            let joined = DiaryDoc.merged(doc, DiaryDoc(feel: held.feel.days, answers: held.answers, stamps: held.stamps, feelFrom: held.feelFrom, notes: held.notes))
            feel = FeelLog(days: joined.feel); answers = joined.answers; stamps = joined.stamps
            feelFrom = joined.feelFrom; notes = joined.notes
            if found.isEmpty { found = held.found }
            DispatchQueue.main.async { self.onChange?() }   // the other devices get it too
        }
        if unread {
            guard KeptFile.putAside(fileURL, readsNow: { (try? JSONDecoder().decode(Saved.self, from: $0)) != nil }) else {
                SaveTrouble264.shared.report("your diary", saved: false)
                return
            }
            unread = false
        }
        let saved = Saved(feel: feel, answers: answers, found: found, stamps: stamps, feelFrom: feelFrom, notes: notes)
        let written = (try? JSONEncoder().encode(saved)).map { (try? $0.write(to: fileURL, options: .atomic)) != nil } ?? false
        SaveTrouble264.shared.report("your diary", saved: written)
    }

    func saveAgain() { save() }

    /* One tap: this morning's answer. A second tap the same day replaces it. */
    func setFeel(_ value: Feel, on day: String, from: String? = nil, at: Date = Date()) {
        var doc = self.doc
        doc.setFeel(value.rawValue, on: day, from: from, now: at)
        feel.set(value, on: day)
        stamps = doc.stamps
        feelFrom = doc.feelFrom
        save()
        onChange?()
        Neighbours.shared.writeFeel(value, day: day)
    }

    /* The few words with this morning's answer; empty = none. Saved here and in the iCloud join like the answer. */
    func setFeelNote(_ text: String, on day: String, at: Date = Date()) {
        var doc = self.doc
        doc.setNote(text, on: day, now: at)
        notes = doc.notes
        stamps = doc.stamps
        save()
        onChange?()
    }

    func feelNote(on day: String) -> String? {
        guard let n = notes[day]?.trimmingCharacters(in: .whitespacesAndNewlines), !n.isEmpty else { return nil }
        return n
    }

    /* Today's answer is the one another app gave: say so to the other devices too (the answer itself stays). */
    func noteFeelFrom(_ from: String, on day: String) {
        guard feelFrom[day] != from, feel.answer(on: day) != nil else { return }
        feelFrom[day] = from
        save()
        onChange?()
    }

    /* How hard a workout from Health was. */
    func setAnswer(_ score: Int, for id: String) {
        guard (1...10).contains(score) else { return }
        var doc = self.doc
        doc.setAnswer(Double(score), for: id)
        answers[id] = Double(score)
        stamps = doc.stamps
        save()
        onChange?()
    }

    // MARK: iCloud (2.1)

    /* The answers as they travel. */
    var doc: DiaryDoc { DiaryDoc(feel: feel.days, answers: answers, stamps: stamps, feelFrom: feelFrom, notes: notes) }

    /* The answers joined with the other devices', put in place here. */
    func takeFromCloud(_ joined: DiaryDoc) {
        feel = FeelLog(days: joined.feel)
        answers = joined.answers
        stamps = joined.stamps
        feelFrom = joined.feelFrom
        notes = joined.notes
        save()
    }

    /*
     * The Mac has no Apple Health, and an iPad's may hold nothing: the workouts
     * the Load card draws then come from the iPhone. An iPad whose own Health
     * answers keeps its own.
     */
    func foundFromIPhone(_ shared: [Load.Found]) {
        guard !Device.isPhone, Device.isMac || !HealthImport.shared.inUse || found.isEmpty, shared != found else { return }
        found = shared
        save()
    }

    /* Ask Health for the weeks the Load card draws. What it last said is kept if it says nothing now. */
    func readHealth(today: String) async {
        guard HealthImport.shared.inUse else { return }
        let from = Stats.recentWeekStarts(Self.weeks, today: today).first ?? today
        guard let fresh = await HealthImport.shared.found(from: from, to: today) else { return }
        // An iPad's own Health with nothing in it does not wipe what the iPhone shared.
        if !Device.isPhone, fresh.isEmpty { return }
        if fresh != found {
            found = fresh
            save()
        }
    }
}
