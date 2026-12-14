import Foundation

/*
 * 2.49, the Connections page: the pure part. Nothing here touches the network, the disk or the screen.
 *
 * Every outside source the app reads or writes (Garmin, Claude, iCloud, Apple Health, the weather, the
 * gym sessions file, the notes from Magic Morning, Dropbox, the calendar, reminders) is described by ONE
 * small value, `ConnectionState`: is it switched on, when was the last good read, and what is wrong, if
 * anything. From that value alone come the row's mark and its words — so every row says the same thing
 * the same way, and one test per state covers them all.
 *
 * The mark means the same on every row:
 *   fine      a green dot                         read fine
 *   note      the orange exclamation circle       not read lately, or a hiccup that passes by itself —
 *                                                 nothing is wrong yet, nothing for him to do
 *   needsYou  a red dot                           cannot read, and only he can set it right
 *   off       no mark, the word "Off"             switched off, and where to switch it on
 */
public struct ConnectionState: Equatable, Sendable {
    public enum Problem: Equatable, Sendable {
        /* Passes by itself. One sentence with the reason, one with what the app does next. */
        case passing(String)
        /* Only he can set it right. One sentence with the reason, one with what he can do. */
        case needsYou(String)

        public var words: String {
            switch self {
            case .passing(let w), .needsYou(let w): return w
            }
        }
    }

    public enum Mark: String, Equatable, Sendable { case off, fine, note, needsYou }

    /* Switched on (a key saved, a permission given, a folder chosen). */
    public var isOn: Bool
    /* "Switch it on in Settings › Garmin." — said after "Off." */
    public var offHint: String
    /* The last time the source was read (or written) and answered properly. */
    public var lastGood: Date?
    public var problem: Problem?
    /* "Last read" for most; "Last written" for the calendar, "Last answered" for Claude. */
    public var lastWord: String
    /* Older than this without a problem: the gentle note. A day for everything read daily. */
    public var staleAfter: TimeInterval
    /* A source with no clock of its own (reminders): switched on and no problem is simply fine. */
    public var timeless: Bool
    /* Said when it is on and was never read. */
    public var neverWords: String
    /* Said when the last good read is older than `staleAfter` and nothing else is known. */
    public var staleWords: String

    public init(isOn: Bool, offHint: String, lastGood: Date? = nil, problem: Problem? = nil, lastWord: String = "Last read",
                staleAfter: TimeInterval = 24 * 3600, timeless: Bool = false,
                neverWords: String = "Not read yet. The app reads by itself.",
                staleWords: String = "Not read for over a day. The app reads again by itself.") {
        self.isOn = isOn; self.offHint = offHint; self.lastGood = lastGood; self.problem = problem
        self.lastWord = lastWord; self.staleAfter = staleAfter; self.timeless = timeless
        self.neverWords = neverWords; self.staleWords = staleWords
    }

    private func isStale(now: Date) -> Bool {
        guard let lastGood else { return !timeless }
        return now.timeIntervalSince(lastGood) > staleAfter
    }

    public func mark(now: Date) -> Mark {
        guard isOn else { return .off }
        switch problem {
        case .needsYou?: return .needsYou
        case .passing?: return .note
        case nil: return isStale(now: now) ? .note : .fine
        }
    }

    /*
     * The row's lines under its name. Off: one line. On: when it was last read, then — only when
     * something is not fine — one plain sentence with the reason and what happens next.
     */
    public func lines(now: Date, calendar: Calendar = .current) -> [String] {
        guard isOn else { return ["Off. " + offHint] }
        var out: [String] = []
        if let lastGood { out.append(lastWord + " " + Self.when(lastGood, now: now, calendar: calendar)) }
        if let problem {
            out.append(problem.words)
        } else if lastGood == nil {
            if !timeless { out.append(neverWords) }
        } else if isStale(now: now) {
            out.append(staleWords)
        }
        if out.isEmpty { out.append("On") }
        return out
    }

    /* "today 07:12" on the same day, else "Thu 10 Dec". */
    public static func when(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        if calendar.isDate(date, inSameDayAs: now) {
            f.dateFormat = "HH:mm"
            return "today " + f.string(from: date)
        }
        f.dateFormat = "EEE d MMM"
        return f.string(from: date)
    }

    /* The same, for "since …": "09:12" today, else "Thu 10 Dec". */
    public static func since(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        let w = when(date, now: now, calendar: calendar)
        return w.hasPrefix("today ") ? String(w.dropFirst(6)) : w
    }

    /*
     * The grey line on Today under the morning numbers: only while Garmin is switched on and its last
     * good read is more than 24 hours old. Within a week the day is named ("Thursday"); older than
     * that, the date ("Thu 3 Dec"), so the weekday is never taken for last week's.
     */
    public static func garminOldLine(on: Bool, lastGood: Date?, now: Date, calendar: Calendar = .current) -> String? {
        guard on, let lastGood, now.timeIntervalSince(lastGood) > 24 * 3600 else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = now.timeIntervalSince(lastGood) < 6.5 * 86400 ? "EEEE" : "EEE d MMM"
        return "Garmin not read since \(f.string(from: lastGood)). Tap to see why."
    }
}

/*
 * 2.49: "Same on all devices" only when it truly is.
 *
 * Before, the app said so as soon as a file was written into the iCloud folder ON THIS DEVICE. With
 * iCloud full, or the device without a connection for a week, every device showed the green words
 * while each held a different plan. Now the app asks iCloud about each shared file — has it gone up,
 * is it going up, why not; and is a newer one still on its way down — and says the truth.
 */
public enum CloudUpload {
    public enum Reason: String, Equatable, Sendable { case full, offline, other }

    /* One shared file, as iCloud describes it. A plain folder (tests, pictures) has nothing to send: uploaded. */
    public struct File: Equatable, Sendable {
        public var name: String
        public var uploaded: Bool
        public var uploading: Bool
        public var error: Reason?
        /* The newest version in iCloud is on this device (nothing still to fetch). */
        public var current: Bool

        public init(name: String, uploaded: Bool = true, uploading: Bool = false, error: Reason? = nil, current: Bool = true) {
            self.name = name; self.uploaded = uploaded; self.uploading = uploading; self.error = error; self.current = current
        }
    }

    public enum Truth: Equatable, Sendable {
        case same
        /* Changes from other devices still on their way to this one. */
        case receiving(Int)
        /* Changes made here that have not gone up yet; iCloud gives no reason. */
        case sending(Int)
        /* They cannot go up, and iCloud says why. */
        case stuck(Reason, Int)
    }

    /* What iCloud's own error means. The numbers are Apple's (Cocoa errors 4355 "over quota", 4353, 4356). */
    public static func reason(domain: String, code: Int) -> Reason {
        if domain == "NSCocoaErrorDomain" {
            if code == 4355 { return .full }
            if code == 4356 { return .offline }
        }
        if domain == "NSURLErrorDomain" { return .offline }
        return .other
    }

    public static func truth(_ files: [File]) -> Truth {
        let waiting = files.filter { !$0.uploaded }
        if !waiting.isEmpty {
            let reasons = waiting.compactMap(\.error)
            if reasons.contains(.full) { return .stuck(.full, waiting.count) }
            if reasons.contains(.offline) { return .stuck(.offline, waiting.count) }
            if !reasons.isEmpty { return .stuck(.other, waiting.count) }
            return .sending(waiting.count)
        }
        let coming = files.filter { !$0.current }.count
        return coming > 0 ? .receiving(coming) : .same
    }

    public static let needsYouAfter: TimeInterval = 24 * 3600

    /* Only he can set it right: iCloud is full (at once), or changes have waited here for a day. */
    public static func needsYou(_ truth: Truth, since: Date?, now: Date) -> Bool {
        switch truth {
        case .same, .receiving: return false
        case .stuck(.full, _): return true
        case .sending, .stuck:
            guard let since else { return false }
            return now.timeIntervalSince(since) >= needsYouAfter
        }
    }

    private static func changes(_ n: Int) -> String { n == 1 ? "1 change" : "\(n) changes" }

    /* The words beside the iCloud dot. */
    public static func headline(_ truth: Truth) -> String {
        switch truth {
        case .same: return "Same on all devices"
        case .receiving(let n): return "Fetching \(changes(n)) from iCloud"
        case .sending(let n): return "Waiting to send \(changes(n)) to iCloud"
        case .stuck(.full, _): return "iCloud is full"
        case .stuck(.offline, _): return "No connection"
        case .stuck(.other, _): return "iCloud is not taking changes"
        }
    }

    /* The line under it: since when, and what happens next or what he can do. Empty for "same". */
    public static func detail(_ truth: Truth, since: Date?, now: Date, device: String, calendar: Calendar = .current) -> String {
        let from = since.map { " since " + ConnectionState.since($0, now: now, calendar: calendar) } ?? ""
        let long = needsYou(truth, since: since, now: now)
        switch truth {
        case .same:
            return ""
        case .receiving(let n):
            return n == 1 ? "It arrives by itself." : "They arrive by themselves."
        case .sending(let n):
            if long {
                return "Waiting\(from), over a day. Check that this \(device) is signed in to iCloud and has a connection."
            }
            return "Waiting\(from). " + (n == 1 ? "It goes by itself when iCloud takes it." : "They go by themselves when iCloud takes them.")
        case .stuck(.full, let n):
            return "\(changes(n)) made on this \(device) \(n == 1 ? "waits" : "wait") here\(from). Free space in iCloud, and \(n == 1 ? "it goes by itself" : "they go by themselves")."
        case .stuck(.offline, let n):
            if long {
                return "\(changes(n)) made on this \(device) \(n == 1 ? "waits" : "wait") here\(from), over a day. Check Wi-Fi or mobile data on this \(device)."
            }
            return "\(changes(n)) made on this \(device) \(n == 1 ? "waits" : "wait") here\(from). \(n == 1 ? "It goes by itself" : "They go by themselves") when the connection is back."
        case .stuck(.other, let n):
            if long {
                return "\(changes(n)) made on this \(device) \(n == 1 ? "waits" : "wait") here\(from), over a day. Check iCloud in the Settings app on this \(device)."
            }
            return "\(changes(n)) made on this \(device) \(n == 1 ? "waits" : "wait") here\(from). The app keeps trying by itself."
        }
    }
}

/*
 * 2.49: one Claude limit for all his devices.
 *
 * Before, each device counted its own month, so an iPhone, an iPad and a Mac together could spend three
 * times the 12 dollars. Now a small file beside the other shared files (Sync/claude-spend.json) holds
 * one entry per device: that device's own total for its month. A device only ever writes its OWN entry.
 * Joining two copies takes, per device, that device's own latest entry — never one sum over another —
 * so two devices spending at the same moment both count, whichever file arrives last.
 *
 * "Latest" needs no clock: within a month a device's total only grows, so the higher one is the later
 * one; a later month replaces an earlier one. The month's spend is the sum of the entries of that month.
 * Offline, a device adds its own spend to the others' totals as it last knew them.
 *
 * Every key is optional when read; a build that does not know the file simply never opens it.
 */
public struct ClaudeSpendDoc: Equatable, Sendable {
    public static let fileName = "claude-spend.json"
    public static let currentFormat = 1

    public struct Entry: Equatable, Sendable {
        /* "2026-12" */
        public var month: String
        public var dollars: Double
        public var answers: Int
        /* "iPhone", "iPad", "Mac" — for the line in Settings. */
        public var kind: String?

        public init(month: String, dollars: Double, answers: Int = 0, kind: String? = nil) {
            self.month = month; self.dollars = dollars; self.answers = answers; self.kind = kind
        }
    }

    public var format: Int
    /* Keyed by the device's own lasting id (the same one that names its file in devices/). */
    public var devices: [String: Entry]

    public init(format: Int = ClaudeSpendDoc.currentFormat, devices: [String: Entry] = [:]) {
        self.format = format; self.devices = devices
    }

    public static func decoded(_ data: Data) throws -> ClaudeSpendDoc { try JSONDecoder().decode(ClaudeSpendDoc.self, from: data) }

    public func encoded() throws -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys]
        return try e.encode(self)
    }

    /* This device's own entry, from its own meter. */
    public mutating func setOwn(device: String, kind: String, meter: ClaudeMeter) {
        devices[device] = Entry(month: meter.month, dollars: meter.dollars, answers: meter.answers, kind: kind)
    }

    /*
     * Which of two entries of ONE device is its later one. A month that has not begun (a device whose
     * clock was wrong for a moment) never beats a real one, so one bad clock cannot hide a device's spend.
     */
    static func later(_ a: Entry, _ b: Entry, thisMonth: String) -> Entry {
        let aAhead = a.month > thisMonth, bAhead = b.month > thisMonth
        if aAhead != bAhead { return aAhead ? b : a }
        if a.month != b.month { return a.month > b.month ? a : b }
        if a.dollars != b.dollars { return a.dollars > b.dollars ? a : b }
        if a.answers != b.answers { return a.answers > b.answers ? a : b }
        return a.kind != nil ? a : b
    }

    /* Every device's own later entry, from any number of copies, in any order. */
    public static func joined(_ docs: [ClaudeSpendDoc], thisMonth: String) -> ClaudeSpendDoc {
        var out = ClaudeSpendDoc(format: max(currentFormat, docs.map(\.format).max() ?? currentFormat))
        for doc in docs {
            for (id, entry) in doc.devices {
                out.devices[id] = out.devices[id].map { later($0, entry, thisMonth: thisMonth) } ?? entry
            }
        }
        return out
    }

    public struct Join: Equatable, Sendable {
        public var doc: ClaudeSpendDoc
        public var changesLocal: Bool
        public var changesCloud: Bool
    }

    /* One meeting: this device's copy with the iCloud file and its conflict copies. */
    public static func join(local: ClaudeSpendDoc, cloud: [ClaudeSpendDoc], cloudFileThere: Bool, thisMonth: String) -> Join {
        let all = joined([local] + cloud, thisMonth: thisMonth)
        // A file from a newer app may hold parts this build would drop: it is read, never written over.
        let newer = cloud.contains { $0.format > currentFormat }
        let up = !newer && !all.devices.isEmpty && (!cloudFileThere || cloud.first?.devices != all.devices || cloud.count > 1)
        return Join(doc: all, changesLocal: all.devices != local.devices, changesCloud: up)
    }

    /* What the other devices spent in that month, as last known here. */
    public func others(month: String, except device: String) -> Double {
        devices.filter { $0.key != device && $0.value.month == month }.map(\.value.dollars).reduce(0, +)
    }

    /* The month's one number: this device's own meter plus the others. */
    public func total(own: ClaudeMeter, device: String, now: Date = Date(), calendar: Calendar = .current) -> Double {
        own.current(now: now, calendar: calendar).dollars + others(month: ClaudeMeter.monthKey(now, calendar: calendar), except: device)
    }

    /* May a new question start? The cap is checked against all devices together, plus what is on its way here. */
    public func canSpend(own: ClaudeMeter, device: String, reserved: Double = 0, cap: Double = ClaudeMeter.defaultCap,
                         now: Date = Date(), calendar: Calendar = .current) -> Bool {
        total(own: own, device: device, now: now, calendar: calendar) + max(0, reserved) < cap
    }

    /* "This month: 4.20 of 12 US dollars, all devices" */
    public static func monthLine(total: Double, cap: Double = ClaudeMeter.defaultCap) -> String {
        let whole = cap == cap.rounded() ? String(Int(cap)) : String(format: "%.2f", cap)
        return String(format: "This month: %.2f of ", total) + whole + " US dollars, all devices"
    }

    /* "Of that: this iPhone 2.10, Mac 1.60, iPad 0.50." — this device first, then the others, largest first. */
    public func partsLine(own: ClaudeMeter, device: String, kind: String, now: Date = Date(), calendar: Calendar = .current) -> String {
        let month = ClaudeMeter.monthKey(now, calendar: calendar)
        var parts = ["this \(kind) " + String(format: "%.2f", own.current(now: now, calendar: calendar).dollars)]
        let rest = devices.filter { $0.key != device && $0.value.month == month }
            .sorted { $0.value.dollars != $1.value.dollars ? $0.value.dollars > $1.value.dollars : $0.key < $1.key }
        for (_, e) in rest { parts.append((e.kind ?? "another device") + " " + String(format: "%.2f", e.dollars)) }
        return "Of that: " + parts.joined(separator: ", ") + "."
    }
}

extension ClaudeSpendDoc.Entry: Codable {
    enum CodingKeys: String, CodingKey { case month, dollars, answers, kind }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        month = (try? c.decodeIfPresent(String.self, forKey: .month)) ?? ""
        dollars = max(0, (try? c.decodeIfPresent(Double.self, forKey: .dollars)) ?? 0)
        answers = (try? c.decodeIfPresent(Int.self, forKey: .answers)) ?? 0
        kind = try? c.decodeIfPresent(String.self, forKey: .kind)
    }
}

extension ClaudeSpendDoc: Codable {
    enum CodingKeys: String, CodingKey { case format, devices }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        format = (try? c.decodeIfPresent(Int.self, forKey: .format)) ?? ClaudeSpendDoc.currentFormat
        devices = (try? c.decodeIfPresent([String: Entry].self, forKey: .devices)) ?? [:]
    }
}
