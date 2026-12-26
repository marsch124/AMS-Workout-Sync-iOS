import Foundation
import WorkoutCore

/*
 * The part that talks to Garmin's free, read-only Personal API: the key is
 * handed in once, turned into an access token that lasts about a day (kept
 * in memory only), and the few GET calls below fetch the morning's numbers.
 * What Garmin answers is read by GarminMorning (Core), which forgives
 * anything missing.
 *
 * Nothing here ever prints, logs or returns the key; an error says what went
 * wrong in plain words and never what was sent.
 */
enum GarminFailure: Error, Equatable {
    case noKey
    case keyRefused     // Garmin did not accept the key
    case offline        // no connection, or Garmin did not answer
    case busy           // 2.48: Garmin answered "too many" or with a fault of its own — never "no data"
    case other

    var words: String {
        switch self {
        case .noKey: return "No key is saved."
        case .keyRefused: return "Garmin did not accept this key."
        case .offline: return "Could not reach Garmin. Try again in a moment."
        case .busy: return "Garmin did not answer properly. The app tries again later."
        case .other: return "Garmin did not answer as expected."
        }
    }
}

actor GarminClient {
    static let shared = GarminClient()

    private static let base = "https://personal.connectapi.garmin.com"
    private static let tokenPath = "/personalapitoken-service/personal-api/personal-api-key/token"

    private var token: (value: String, expires: Date)?
    /*
     * 2.19.3: one Garmin pass at a time. Several readings at once (Progress opens Routes, Fitter and the
     * zones together) each minted their own pass; a newer pass made the older one invalid, so some of
     * them failed and their cards stayed empty. Callers that arrive while a pass is being fetched wait
     * for that same one.
     */
    private var minting: Task<(value: String, expires: Date), Error>?
    private let session: URLSession

    init() {
        // Nothing kept on disk: no cache, no cookies.
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 120   // 2.64: an answer that trickles in ends too
        config.urlCache = nil
        config.httpCookieStorage = nil
        session = URLSession(configuration: config)
    }

    func forgetToken() { token = nil }

    // MARK: Token

    /* Asks Garmin for an access token with the saved key; throws when it will not give one. */
    @discardableResult
    func checkKey(_ key: String) async throws -> Date? {
        token = nil
        return try await mint(key: key).expires
    }

    private func mint(key: String) async throws -> (value: String, expires: Date) {
        guard let url = URL(string: Self.base + Self.tokenPath) else { throw GarminFailure.other }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        // No Accept header on purpose: Garmin answers 406 when asked for JSON here.
        request.setValue("ApiKey " + key, forHTTPHeaderField: "Authorization")
        let (data, status) = try await send(request)
        if status == 401 || status == 403 { throw GarminFailure.keyRefused }
        // 2.64: Garmin busy is "busy", never "no data".
        if status == 429 || status >= 500 || status == 0 { throw GarminFailure.busy }
        guard (200..<300).contains(status) else { throw GarminFailure.other }
        var text = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        // The answer is the bare token; tolerate a wrapped one.
        if text.hasPrefix("{"), let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let inner = (obj["access_token"] ?? obj["accessToken"] ?? obj["token"]) as? String {
            text = inner
        }
        // 2.64: a web page is not a pass.
        guard !text.isEmpty else { throw GarminFailure.other }
        guard !text.contains(where: { $0.isWhitespace || $0 == "<" || $0 == "{" }) else { throw GarminFailure.busy }
        let expires = GarminMorning.tokenExpiry(text) ?? Date().addingTimeInterval(24 * 3600)
        let made = (text, expires)
        token = made
        return made
    }

    private func validToken() async throws -> String {
        if let token, token.expires.timeIntervalSinceNow > 5 * 60 { return token.value }
        if let minting { return try await minting.value.value }
        guard let key = GarminKey.read() else { throw GarminFailure.noKey }
        let task = Task { try await self.mint(key: key) }
        minting = task
        defer { minting = nil }
        return try await task.value.value
    }

    private func send(_ request: URLRequest) async throws -> (Data, Int) {
        do {
            let (data, response) = try await session.data(for: request)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch let error as URLError where error.code == .cancelled {
            // 2.48: a read that was cut off (he left the page) is not "could not reach Garmin".
            throw CancellationError()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw GarminFailure.offline
        }
    }

    // MARK: Calls

    /*
     * One GET, read as JSON. Nil only when Garmin has nothing for it (no content, not found).
     * 2.48: an error answer is never "nothing". "Too many" (429) and Garmin's own faults (5xx) are tried once
     * more after two seconds and then thrown as `.busy`; any other refusal, and an answer that is not JSON,
     * is thrown as `.other`. Before, all of these read as "Garmin has no data" and emptied cards.
     */
    func get(_ path: String, _ query: [String: String] = [:]) async throws -> Any? {
        var comps = URLComponents(string: Self.base + path)
        if !query.isEmpty { comps?.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) } }
        guard let url = comps?.url else { throw GarminFailure.other }
        for attempt in 0..<3 {
            var request = URLRequest(url: url)
            let used = try await validToken()
            request.setValue("Bearer " + used, forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            let (data, status) = try await send(request)
            if status == 401 {
                // The pass may simply have run out, or a newer one replaced it: a fresh one, then give up.
                // 2.20: only the pass THIS request used is dropped. Readings running at the same time each
                // dropped the shared pass — also the new one another reading had just fetched — so they
                // knocked each other out in a chain (the Fitter card on his Mac, 27 Nov 2026).
                if token?.value == used { token = nil }
                if attempt < 2 { continue }
                throw GarminFailure.keyRefused
            }
            if status == 403 { throw GarminFailure.keyRefused }
            if status == 429 || status >= 500 || status == 0 {
                if attempt == 0 {
                    try await Task.sleep(nanoseconds: 2_000_000_000)
                    continue
                }
                throw GarminFailure.busy
            }
            if status == 204 || status == 404 { return nil }
            guard (200..<300).contains(status) else { throw GarminFailure.other }
            if data.isEmpty { return nil }
            guard let answer = try? JSONSerialization.jsonObject(with: data) else { throw GarminFailure.other }
            return answer
        }
        return nil
    }

    /* A call whose failure only means "no number": the key, the connection and a busy Garmin (2.48) still end the read. */
    func tolerant(_ path: String, _ query: [String: String] = [:]) async throws -> Any? {
        do { return try await get(path, query) } catch let f as GarminFailure {
            if f == .noKey || f == .keyRefused || f == .offline || f == .busy { throw f }
            return nil
        }
    }

    /*
     * 2.48: the list of activities, strictly. Any failure is thrown, and so is an answer that is not a list
     * of activities — an empty list here is only ever Garmin saying "no activities in these days".
     */
    func activityList(_ query: [String: String]) async throws -> Any? {
        let answer = try await get("/activitylist-service/activities/search/activities", query)
        guard GarminActivity.isActivityList(answer) else { throw GarminFailure.other }
        return answer
    }

    /* This morning's numbers and the fortnight before them: six small reads. */
    func morning(day: String, bodyBatteryDays: [String: Double]) async throws -> MorningNumbers {
        let from = GarminMorning.addDays(day, -GarminMorning.fortnight)
        let before = GarminMorning.addDays(day, -1)
        let summary = try await tolerant("/usersummary-service/usersummary/daily", ["calendarDate": day])
        let sleep = try await tolerant("/sleep-service/sleep/dailySleep", ["date": day])
        let hrv = try await tolerant("/hrv-service/hrv/" + day)
        let hrvRange = try await tolerant("/hrv-service/hrv/daily/\(from)/\(before)")
        let sleepRange = try await tolerant("/sleep-service/sleep/dailySleepSummariesByDate", ["startDate": from, "endDate": day])
        let summaries = try await tolerant("/usersummary-service/v2/dailysummaries", ["startDate": from, "endDate": day])
        let byDay = GarminMorning.summaryDays(summaries)
        return GarminMorning.build(day: day, readAt: Date(),
                                   sleep: GarminMorning.sleep(sleep), hrv: GarminMorning.hrv(hrv),
                                   summary: GarminMorning.summary(summary),
                                   sleepDays: GarminMorning.sleepDays(sleepRange), hrvDays: GarminMorning.hrvDays(hrvRange),
                                   restingDays: byDay.resting, stressDays: byDay.stress,
                                   bodyBatteryDays: bodyBatteryDays)
    }
    /*
     * The Body page's numbers: six small reads, any one of which may fail
     * without losing the rest, and a seventh for yesterday's curve unless
     * the whole of it is already held (`yesterday`).
     */
    func body(day: String, yesterday held: [BodyDay.Point]? = nil, week heldWeek: [BodyDay.BatteryDay]? = nil) async throws -> BodyDay {
        let now = Date()
        let from = GarminMorning.addDays(day, -GarminBody.history)
        let weekAgo = GarminMorning.addDays(day, -(GarminBody.shownDays - 1))
        let nightDay = GarminMorning.morningDay(now: now)
        let curve = try await tolerant("/wellness-service/wellness/bodyBattery/reports/daily", ["startDate": day, "endDate": day])
        let workouts = try await tolerant("/activitylist-service/activities/search/activities",
                                          ["startDate": day, "endDate": day, "limit": "99", "start": "0"])
        let sleepRange = try await tolerant("/sleep-service/sleep/dailySleepSummariesByDate", ["startDate": weekAgo, "endDate": day])
        let hrvNight = try await tolerant("/hrv-service/hrv/" + nightDay)
        let hrvRange = try await tolerant("/hrv-service/hrv/daily/\(weekAgo)/\(day)")
        let summaries = try await tolerant("/usersummary-service/v2/dailysummaries", ["startDate": from, "endDate": day])
        var battery = GarminBody.battery(curve, activities: workouts, day: day, now: now)
        var week: [BodyDay.BatteryDay]?
        if let b = battery {
            if let held, !held.isEmpty, GarminBody.weekIsHeld(heldWeek, day: day) {
                // The days before today cannot change: only today's own curve is new.
                battery?.yesterday = held
                week = heldWeek
                week?[6] = GarminBody.batteryWeek(nil, day: day, todayPoints: b.points)[6]
            } else {
                // Today's own call stays exactly as it was; yesterday and the week before come from one report of seven days
                // (start = 6 days ago, end = today). Yesterday's thin line is cut from it, as before.
                let start = GarminMorning.addDays(day, -6)
                let old = try await tolerant("/wellness-service/wellness/bodyBattery/reports/daily", ["startDate": start, "endDate": day])
                let points = GarminBody.yesterday(old, day: day)
                battery?.yesterday = points.isEmpty ? nil : points
                let made = GarminBody.batteryWeek(old, day: day, todayPoints: b.points)
                week = made.dropLast().contains { !$0.points.isEmpty } ? made : nil
            }
        }
        return GarminBody.build(day: day, nightDay: nightDay, readAt: now,
                                battery: battery,
                                sleepDays: GarminBody.sleepDays(sleepRange),
                                hrv: GarminMorning.hrv(hrvNight), hrvDays: GarminBody.hrvDays(hrvRange),
                                summaries: GarminBody.summaryDays(summaries),
                                activity: GarminBody.activityDays(summaries), batteryWeek: week)
    }

    /*
     * The longer views' days (4 or 12 weeks), asked for only when he picks
     * one: sleep and HRV in pieces of at most 31 days (the Board's limit),
     * and one daily-summaries read for the rest. `from` is the first day
     * still missing; the caller keeps what is already held.
     */
    func history(from: String, to day: String) async throws -> BodyHistory {
        var h = BodyHistory()
        var s = from
        while s <= day {
            let e = min(GarminMorning.addDays(s, 30), day)
            let sleep = try await tolerant("/sleep-service/sleep/dailySleepSummariesByDate", ["startDate": s, "endDate": e])
            let hrv = try await tolerant("/hrv-service/hrv/daily/\(s)/\(e)")
            h.sleep.merge(GarminBody.sleepDays(sleep)) { _, new in new }
            h.hrv.merge(GarminBody.hrvDays(hrv)) { _, new in new }
            s = GarminMorning.addDays(e, 1)
        }
        let summaries = try await tolerant("/usersummary-service/v2/dailysummaries", ["startDate": from, "endDate": day])
        let d = GarminBody.summaryDays(summaries)
        let a = GarminBody.activityDays(summaries)
        h.resting = d.resting; h.stress = d.stressAverage; h.steps = a.steps; h.intensity = a.intensity
        return h
    }

    // MARK: Finished sessions (round 28)

    /* One GET whose answer is a file, not JSON (the recorded session). Nil when Garmin has nothing for it. */
    func getData(_ path: String) async throws -> Data? {
        guard let url = URL(string: Self.base + path) else { throw GarminFailure.other }
        for attempt in 0..<2 {
            var request = URLRequest(url: url)
            let used = try await validToken()
            request.setValue("Bearer " + used, forHTTPHeaderField: "Authorization")
            let (data, status) = try await send(request)
            if status == 401 {
                // 2.48: only the pass this request used is dropped, as in `get` (2.20).
                if token?.value == used { token = nil }
                if attempt == 0 { continue }
                throw GarminFailure.keyRefused
            }
            if status == 403 { throw GarminFailure.keyRefused }
            if status == 429 || status >= 500 || status == 0 { throw GarminFailure.busy }
            return (200..<300).contains(status) && !data.isEmpty ? data : nil
        }
        return nil
    }

    /* The activities between two days, newest first: the short list, one small read. */
    func activities(from: String, to: String) async throws -> [GarminActivitySummary] {
        // 2.53: Garmin hands over 99 at a time. After weeks away (walks count too) the list is longer, and
        // the oldest days must not be cut off: read on while a full page comes back — five pages at most.
        var out: [GarminActivitySummary] = []
        var seen = Set<Int>()
        for page in 0..<5 {
            let answer = try await activityList(["startDate": from, "endDate": to, "limit": "99", "start": String(page * 99)])
            for a in GarminActivity.summaries(answer) where seen.insert(a.id).inserted { out.append(a) }
            if GarminActivity.listed(answer) < 99 { break }
        }
        return out
    }

    /* One session's route, pulse and laps: the recorded file, and where it holds no laps Garmin's own split list. */
    func recording(activityId: Int) async throws -> GarminRecording { try await wholeRecording(activityId: activityId).recording }

    /*
     * 2.64: `whole` is false when the file did not come: the laps still show, but nothing is kept on the device as
     * "no map" for good. No connection, a refused key and a page he left still end the read.
     */
    func wholeRecording(activityId: Int) async throws -> (recording: GarminRecording, whole: Bool) {
        var rec = GarminRecording(), whole = true
        do {
            if let file = try await getData("/download-service/files/activity/\(activityId)") {
                rec = GarminFit.recording(fromDownload: file)
            }
        } catch let f as GarminFailure {
            switch f {
            case .offline, .noKey: throw f
            default: whole = false
            }
        }
        if rec.laps.isEmpty, let detail = try await tolerant("/activity-service/activity/\(activityId)") {
            rec.laps = GarminActivity.laps(detail: detail)
        }
        return (rec, whole)
    }
}
