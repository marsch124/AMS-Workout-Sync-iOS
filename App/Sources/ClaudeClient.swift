import Foundation
import UIKit
import WorkoutCore

/* One answer, as kept in the log: never the key, never the plan itself. */
struct ClaudeLogEntry: Codable, Identifiable, Equatable {
    var id = UUID()
    let at: Date
    /* The menu's headlines: the rule book's pick first, then the other choices. */
    let menu: [String]
    /* 0 kept the plan, 1… a menu number; nil when no usable answer came back. */
    let pick: Int?
    let why: String
    let inputTokens: Int
    let outputTokens: Int
    let dollars: Double
    /* Why nothing came back, in a few plain words (never the key, never the reply itself). */
    var failure: String? = nil
    /* nil for a pick; "review" or "ask" for the week review and a question about the plan. */
    var kind: String? = nil
    /* What was done, for those two ("Wrote the week review"). */
    var label: String? = nil

    /* "Kept your plan" or "Chose: Tue bike: 60 → 40 min, easy". */
    var choiceWords: String {
        if let kind {
            if let failure { return failure }
            return label ?? (kind == "review" ? "Wrote the week review" : "Answered a question")
        }
        if let failure { return failure + ", the rule book's own pick stood" }
        guard let pick else { return "No usable answer, the rule book's own pick stood" }
        if pick == 0 { return "Kept your plan" }
        return "Chose: " + (menu.indices.contains(pick - 1) ? menu[pick - 1] : "choice \(pick)")
    }
}

/* What came of a review or a question: an answer that passed, one that did not, or nothing. */
enum ClaudeRun<T> {
    case answer(T)
    /* 2.74: with the true reason, as the log says it. */
    case notPassed(String)
    case none
}

enum ClaudeCheck: Equatable {
    case ok
    case rejected
    case unreachable
}

/*
 * The one place that talks to Anthropic. It returns nil whenever it is off,
 * has no key, the month's cap is reached, or anything at all goes wrong — and
 * the caller then simply keeps the rule book's own pick.
 */
@MainActor
final class ClaudeClient: ObservableObject {
    static let shared = ClaudeClient()

    private static let onKey = "claude-on"
    private static let refusedKey = "claude-refused"
    /* 2.48: the app version that was told "this version is no longer answered"; a newer version starts clean. */
    private static let refusedVersionKey = "claude-refused-version"
    private static var appVersion: String { (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "" }
    /* 2.48: what the questions still on their way may cost, held back against the month's cap (this run only). */
    private var reserved = 0.0
    /* 2.48: refusals of the question itself in a row; said from the second, so one odd question says nothing. */
    private var notUnderstoodInARow = 0

    @Published private(set) var meter: ClaudeMeter
    /*
     * 2.49: what every device spent this month — one entry per device, this device's own kept equal to `meter`.
     * Kept here so the sum is known without a connection, and met in iCloud as Sync/claude-spend.json.
     */
    @Published private(set) var spend: ClaudeSpendDoc
    /* The own entry changed: iCloud is met a moment later (set by Store, as for the diary). */
    var onChange: (() -> Void)?
    @Published private(set) var log: [ClaudeLogEntry]
    @Published private(set) var keySaved: Bool
    /* What Anthropic last refused for a reason that does not pass by itself; kept across restarts. */
    @Published private(set) var refused: ClaudeTrouble?

    private let session: URLSession
    /* 2.38: the Coach thinks longer than a pick; its own session waits up to ClaudeCoach.requestTimeout. */
    private let longSession: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = ClaudeCoach.requestTimeout
        c.timeoutIntervalForResource = ClaudeCoach.requestTimeout
        return URLSession(configuration: c)
    }()

    private static var folder: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
    private static var meterURL: URL { folder.appendingPathComponent("claude-meter.json") }
    private static var logURL: URL { folder.appendingPathComponent("claude-log.json") }
    private static var spendURL: URL { folder.appendingPathComponent(ClaudeSpendDoc.fileName) }

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = ClaudePick.requestTimeout
        config.timeoutIntervalForResource = ClaudePick.requestTimeout
        session = URLSession(configuration: config)
        keySaved = ClaudeKey.isSaved
        meter = (try? JSONDecoder().decode(ClaudeMeter.self, from: Data(contentsOf: Self.meterURL))) ?? .fresh()
        log = (try? JSONDecoder().decode([ClaudeLogEntry].self, from: Data(contentsOf: Self.logURL))) ?? []
        spend = (try? ClaudeSpendDoc.decoded(Data(contentsOf: Self.spendURL))) ?? ClaudeSpendDoc()
        refused = UserDefaults.standard.string(forKey: Self.refusedKey).flatMap(ClaudeTrouble.init(rawValue:))
        if refused == .notUnderstood, UserDefaults.standard.string(forKey: Self.refusedVersionKey) != Self.appVersion {
            // The app was updated since: the new version may well be answered.
            refused = nil
            UserDefaults.standard.removeObject(forKey: Self.refusedKey)
        }
        #if DEBUG
        if ClaudeKey.isFake {
            meter = ClaudeMeter(month: ClaudeMeter.monthKey(Date()), inputTokens: 7300, outputTokens: 420, dollars: 0.12, answers: 6)
            log = Self.invented()
            // AMSWS_CLAUDE_DEVICES=1: two more invented devices, for a picture of the per-device line.
            spend = ClaudeSpendDoc()
            if ProcessInfo.processInfo.environment["AMSWS_CLAUDE_DEVICES"] != nil {
                spend.devices["invented-mac"] = .init(month: meter.month, dollars: 1.60, answers: 14, kind: "Mac")
                spend.devices["invented-ipad"] = .init(month: meter.month, dollars: 0.50, answers: 5, kind: "iPad")
            }
        }
        #endif
    }

    // MARK: one limit for all devices (2.49)

    /* The month's one number: this device's own spend plus what the others spent, as last known here. */
    var monthTotal: Double { spend.total(own: meter, device: Device.id) }

    /* May a new question start? Checked against all devices together, plus what is on its way here. */
    private func canSpend(reserved: Double = 0) -> Bool {
        spend.canSpend(own: meter, device: Device.id, reserved: reserved)
    }

    /* After every answer: the meter, this device's own entry in the shared file, and a meeting with iCloud. */
    private func book(_ usage: ClaudeUsage) {
        meter.add(usage: usage)
        save(meter, to: Self.meterURL)
        spend.setOwn(device: Device.id, kind: Device.word, meter: meter)
        saveSpend()
        onChange?()
    }

    private func saveSpend() {
        if let data = try? spend.encoded() { try? data.write(to: Self.spendURL, options: .atomic) }
    }

    /* What this device takes to a meeting with iCloud: its own entry is always its own meter. Nothing while it never spent. */
    func spendForMeeting() -> ClaudeSpendDoc {
        if meter.dollars > 0 || spend.devices[Device.id] != nil {
            var doc = spend
            doc.setOwn(device: Device.id, kind: Device.word, meter: meter)
            if doc != spend { spend = doc; saveSpend() }
        }
        return spend
    }

    /*
     * The joined file from a meeting. The other devices' entries are taken as they are. This device's own entry
     * can only be higher than its meter when the meter's file was lost here: then the meter takes the higher sum,
     * so a lost file never gives the month's money a second time.
     */
    func takeFromCloud(_ joined: ClaudeSpendDoc) {
        #if DEBUG
        if ClaudeKey.isFake { return }
        #endif
        // Compared in the month it is NOW: a meter left in another month (a wrong clock for a moment) starts
        // from nothing, and the shared entry for this month must still be taken back, never given a second time.
        let nowMeter = meter.current()
        if let own = joined.devices[Device.id], own.month == nowMeter.month, own.dollars > nowMeter.dollars {
            meter = nowMeter
            meter.dollars = own.dollars
            meter.answers = max(meter.answers, own.answers)
            save(meter, to: Self.meterURL)
        }
        guard joined != spend else { return }
        spend = joined
        saveSpend()
    }

    /* For Settings › Connections: when Anthropic last answered a question, and whether the newest one got no answer. */
    var lastAnswered: Date? { log.first { $0.failure == nil || $0.inputTokens > 0 }?.at }
    var lastWentUnanswered: Bool { log.first.map { $0.failure != nil && $0.inputTokens == 0 } ?? false }

    /*
     * "Read all again" on Settings › Connections: one tiny question ("Reply OK", at most 16 tokens — a small
     * fraction of a cent, booked like any other), so the row says what is true now and a refusal that has
     * since been set right is cleared. Nothing is asked while Claude is off or the month's cap is reached.
     */
    func checkNow() async {
        #if DEBUG
        if ClaudeKey.isFake { return }
        #endif
        guard isOn, let key = ClaudeKey.read(), canSpend(reserved: reserved) else { return }
        let body = ClaudePick.testBody()
        let estimate = ClaudeUsage.estimate(forBody: body)
        guard let (status, data) = await post(body, key: key) else {
            note("No answer from Anthropic (timed out or offline)", menu: [], kind: "check")
            return
        }
        if status == Self.cutOff {
            book(estimate)
            note("The answer was cut off; counted at a cautious guess", menu: [], kind: "check")
            return
        }
        guard status == 200 else {
            let trouble = ClaudeTrouble.read(status: status, body: data)
            remember(trouble)
            note((trouble?.logWords ?? "Anthropic answered with an error") + " (\(status))", menu: [], kind: "check")
            return
        }
        notUnderstoodInARow = 0
        setRefused(nil)
        let usage = ClaudePick.usage(in: data) ?? estimate
        book(usage)
        let entry = ClaudeLogEntry(at: Date(), menu: [], pick: nil, why: "",
                                   inputTokens: usage.input + usage.cacheCreation + usage.cacheRead,
                                   outputTokens: usage.output, dollars: usage.dollars, kind: "check", label: "Checked the connection")
        log = Array(([entry] + log).prefix(200))
        save(log, to: Self.logURL)
    }

    /* The switch: off until he turns it on, and only usable with a key. */
    var isOn: Bool {
        get { keySaved && UserDefaults.standard.bool(forKey: Self.onKey) }
        set {
            UserDefaults.standard.set(newValue && keySaved, forKey: Self.onKey)
            objectWillChange.send()
        }
    }

    /*
     * Why Claude cannot choose just now, for the line on Settings → Claude and
     * on the suggestion card. nil while it is off (nothing to say) or all is well.
     */
    var trouble: ClaudeTrouble? {
        #if DEBUG
        // AMSWS_CLAUDE_TROUBLE=key|credit|cap shows the line for a picture.
        switch ProcessInfo.processInfo.environment["AMSWS_CLAUDE_TROUBLE"] {
        case "key": return .keyRefused
        case "credit": return .noCredit
        case "cap": return .capReached
        case "update": return .notUnderstood
        default: break
        }
        #endif
        guard isOn else { return nil }
        // 2.49: the cap counts all his devices together.
        return refused ?? (canSpend() ? nil : .capReached)
    }

    private func setRefused(_ trouble: ClaudeTrouble?) {
        guard refused != trouble else { return }
        refused = trouble
        UserDefaults.standard.set(trouble?.rawValue, forKey: Self.refusedKey)
        if trouble == .notUnderstood { UserDefaults.standard.set(Self.appVersion, forKey: Self.refusedVersionKey) }
    }

    /*
     * 2.48: what an error reply means for the page and the card. A refusal only he can set right is
     * remembered at once; "this version is no longer answered" from the second time in a row.
     */
    private func remember(_ trouble: ClaudeTrouble?) {
        guard let trouble else { return }
        if trouble == .notUnderstood {
            notUnderstoodInARow += 1
            if notUnderstoodInARow < 2 { return }
        }
        setRefused(trouble)
    }

    /* 2.49: "This month: 4.20 of 12 US dollars, all devices" — one number for all his devices. */
    var monthLine: String { ClaudeSpendDoc.monthLine(total: monthTotal) }

    /* "Of that: this iPhone 2.10, Mac 1.60, iPad 0.50." */
    var monthPartsLine: String { spend.partsLine(own: meter, device: Device.id, kind: Device.word) }

    /* 2.64: a key typed on another device arrives while the app is open. Only an arrival counts: a key that cannot be read for a moment is not a removed one. */
    func lookForKey() { ClaudeKey.lookAgain(); if !keySaved, ClaudeKey.isSaved { keyChanged() } }

    func keyChanged() {
        keySaved = ClaudeKey.isSaved
        setRefused(nil)
        if !keySaved { UserDefaults.standard.set(false, forKey: Self.onKey) }
        objectWillChange.send()
    }

    /* Pick one item of the rule book's menu, or nil. */
    func pick(for suggestion: Suggestion, context: ClaudeContext) async -> ClaudeAnswer? {
        #if DEBUG
        if ClaudeKey.isFake {
            return ClaudeAnswer(pick: 1, why: "Why: a shorter, easier bike suits a week like this.",
                                usage: ClaudeUsage(input: 1200, output: 40))
        }
        #endif
        guard isOn, let key = ClaudeKey.read(), canSpend(reserved: reserved) else { return nil }
        let request = ClaudePick.request(for: suggestion, context: context)
        let body = ClaudePick.body(system: request.system, user: request.user)
        // 2.48: held back against the cap until this question is answered, so questions asked together cannot all pass it.
        let estimate = ClaudeUsage.estimate(forBody: body)
        reserved += estimate.dollars
        defer { reserved = max(0, reserved - estimate.dollars) }
        let menu = [suggestion.choice.headline] + suggestion.otherChoices.map(\.headline)
        guard let (status, data) = await post(body, key: key) else {
            note("No answer from Anthropic (timed out or offline)", menu: menu)
            return nil
        }
        if status == Self.cutOff {
            book(estimate)
            note("The answer was cut off; counted at a cautious guess", menu: menu)
            return nil
        }
        guard status == 200 else {
            // An error reply is not billed: one line in the log, nothing on the meter.
            // A refusal only he can set right is remembered and said on the page and the card; a hiccup is not.
            let trouble = ClaudeTrouble.read(status: status, body: data)
            remember(trouble)
            note((trouble?.logWords ?? "Anthropic answered with an error") + " (\(status))", menu: menu)
            return nil
        }
        notUnderstoodInARow = 0
        setRefused(nil)

        let answer = ClaudePick.read(data, menuCount: ClaudePick.menuCount(for: suggestion))
        // What was asked for is paid for, usable or not. 2.48: an answer without its usage is booked at the cautious guess, not at 0.
        let usage = answer?.usage ?? ClaudePick.usage(in: data) ?? estimate
        book(usage)
        let entry = ClaudeLogEntry(at: Date(), menu: menu, pick: answer?.pick,
                                   why: answer?.why ?? "", inputTokens: usage.input + usage.cacheCreation + usage.cacheRead,
                                   outputTokens: usage.output, dollars: usage.dollars)
        log = Array(([entry] + log).prefix(200))
        save(log, to: Self.logURL)
        return answer
    }

    /*
     * The week review and "Ask about your plan" go through here and nowhere else:
     * the same key, the same month meter and cap, the same log, the same refused
     * state, one single try of at most 75 seconds (2.74; before 20: he asked and waits, nothing changes under his finger). `read` is the answer check; what it
     * refuses is paid for and logged, and nothing is shown.
     */
    func run<T>(kind: String, label: String, detail: String = "", body: Data, fake: T, timeout: TimeInterval = ClaudeCoach.requestTimeout,
                read: (Data) -> T?) async -> ClaudeRun<T> {
        #if DEBUG
        if ClaudeKey.isFake { return .answer(fake) }
        #endif
        guard isOn, let key = ClaudeKey.read(), canSpend(reserved: reserved) else { return .none }
        // 2.48: held back against the cap until this question is answered (see `pick`).
        let estimate = ClaudeUsage.estimate(forBody: body)
        reserved += estimate.dollars
        defer { reserved = max(0, reserved - estimate.dollars) }
        guard let (status, data) = await post(body, key: key, timeout: timeout) else {
            note("No answer from Anthropic (timed out or offline)", menu: [], kind: kind, detail: detail)
            return .none
        }
        if status == Self.cutOff {
            book(estimate)
            note("The answer was cut off; counted at a cautious guess", menu: [], kind: kind, detail: detail)
            return .none
        }
        guard status == 200 else {
            let trouble = ClaudeTrouble.read(status: status, body: data)
            remember(trouble)
            note((trouble?.logWords ?? "Anthropic answered with an error") + " (\(status))", menu: [], kind: kind, detail: detail)
            return .none
        }
        notUnderstoodInARow = 0
        setRefused(nil)
        let value = read(data)
        let why = value == nil ? ClaudeWords.whyUnused(data) : nil
        // 2.48: an answer without its usage is booked at the cautious guess, not at 0.
        let usage = ClaudePick.usage(in: data) ?? estimate
        book(usage)
        let entry = ClaudeLogEntry(at: Date(), menu: [], pick: nil, why: detail,
                                   inputTokens: usage.input + usage.cacheCreation + usage.cacheRead,
                                   outputTokens: usage.output, dollars: usage.dollars,
                                   failure: why,
                                   kind: kind, label: label)
        log = Array(([entry] + log).prefix(200))
        save(log, to: Self.logURL)
        if let value { return .answer(value) }
        return .notPassed((why ?? "") + ".")
    }

    /* One line in the log for an ask that brought no answer. */
    private func note(_ failure: String, menu: [String], kind: String? = nil, detail: String = "") {
        let entry = ClaudeLogEntry(at: Date(), menu: menu, pick: nil, why: detail, inputTokens: 0, outputTokens: 0,
                                   dollars: 0, failure: failure, kind: kind)
        log = Array(([entry] + log).prefix(200))
        save(log, to: Self.logURL)
    }

    /* The tiny check of a typed key, before it is kept. */
    func check(_ key: String) async -> ClaudeCheck {
        #if DEBUG
        if ClaudeKey.isFake { return .ok }
        #endif
        guard let (status, _) = await post(ClaudePick.testBody(), key: key) else { return .unreachable }
        switch status {
        case 200: return .ok
        case 401, 403: return .rejected
        default: return .unreachable
        }
    }

    /* One try, no retry; a pick waits 20 seconds (a late answer must not change the card under his finger), an answer he asked for up to 75. nil: nothing came back. */
    /* Whether the whole question left the device. */
    private final class Sent: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
        private let lock = NSLock()
        private var done = false
        var whole: Bool { lock.lock(); defer { lock.unlock() }; return done }
        func urlSession(_ session: URLSession, task: URLSessionTask, didSendBodyData bytesSent: Int64, totalBytesSent: Int64, totalBytesExpectedToSend: Int64) {
            guard totalBytesExpectedToSend > 0, totalBytesSent >= totalBytesExpectedToSend else { return }
            lock.lock(); done = true; lock.unlock()
        }
    }

    /* 2.64: sent, then cut off: it may have been answered and paid for, so the month counts it at the cautious guess. */
    private static let cutOff = -1

    private func post(_ body: Data, key: String, timeout: TimeInterval = ClaudePick.requestTimeout) async -> (Int, Data)? {
        var request = URLRequest(url: URL(string: ClaudePick.endpoint)!)
        request.httpMethod = "POST"
        request.httpBody = body
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(key, forHTTPHeaderField: "x-api-key")
        request.setValue(ClaudePick.version, forHTTPHeaderField: "anthropic-version")
        request.setValue(ClaudePick.beta, forHTTPHeaderField: "anthropic-beta")
        let use = timeout > ClaudePick.requestTimeout ? longSession : session
        // 2.64: a little time to finish when he leaves the app mid-answer.
        var hold = UIBackgroundTaskIdentifier.invalid
        hold = UIApplication.shared.beginBackgroundTask { UIApplication.shared.endBackgroundTask(hold); hold = .invalid }
        defer { if hold != .invalid { UIApplication.shared.endBackgroundTask(hold) } }
        let sent = Sent()
        do {
            let (data, response) = try await use.data(for: request, delegate: sent)
            guard let http = response as? HTTPURLResponse else { return nil }
            return (http.statusCode, data)
        } catch where sent.whole {
            return (Self.cutOff, Data())
        } catch {
            return nil
        }
    }

    private func save<T: Encodable>(_ value: T, to url: URL) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(value) { try? data.write(to: url, options: .atomic) }
    }

    #if DEBUG
    private static func invented() -> [ClaudeLogEntry] {
        let now = Date()
        let menu = ["Tue bike: 60 → 40 min, easy", "Tue bike: rest (your choice)"]
        return [
            ClaudeLogEntry(at: now.addingTimeInterval(-3_600), menu: menu, pick: 1,
                           why: "Why: two poor mornings, so a shorter easy bike.", inputTokens: 1200, outputTokens: 40, dollars: 0.006),
            ClaudeLogEntry(at: now.addingTimeInterval(-90_000), menu: menu, pick: 0,
                           why: "Why: the week looks fine as it is.", inputTokens: 1180, outputTokens: 38, dollars: 0.005),
            ClaudeLogEntry(at: now.addingTimeInterval(-260_000), menu: menu, pick: 2,
                           why: "Why: a full rest day gives the legs a clean start.", inputTokens: 1210, outputTokens: 44, dollars: 0.006),
        ]
    }
    #endif
}
