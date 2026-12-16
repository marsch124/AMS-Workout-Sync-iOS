import Foundation

/*
 * 2.50 (T8) — Settings › "Your plan is safe": ONE row that says whether the plan is kept somewhere
 * outside this device, and how the app knows. It may say "safe" only with proof:
 *
 *   proof = iCloud says "Same on all devices" (the plan really went up), or the spreadsheet copy in
 *           Dropbox was really saved (and the last try did not fail).
 *
 * Safety copies and the weekly spreadsheet copy sit on this device: they are named in the proof line,
 * but they are never proof on their own. iCloud still "on its way" with no other proof is "not checked
 * yet", never "safe". When the plan does not live in the app (still in Excel, or not arrived on this
 * iPad or Mac), the app cannot check its copies and says so.
 *
 * The app gathers the facts it already knows (PlanCloud's status, Store's safety copies, Dropbox copy
 * and spreadsheet copy); this file only decides. Every date in its tests is invented.
 */
public enum PlanSafety250 {

    public enum Home: Equatable {
        case app            // the plan lives in this app
        case excel          // the iPhone's plan still lives in the Excel file in Dropbox
        case notHereYet     // an iPad or Mac waiting for the plan from iCloud
    }

    public enum Cloud: Equatable {
        case off                    // iCloud is off, or this device is not signed in
        case same                   // "Same on all devices": the plan really went up
        case onItsWay               // still meeting / sending: not known yet
        case trouble(String)        // a problem, or waiting on something only he can set right
    }

    public enum DropboxCopy: Equatable {
        case notUsed                // not on this device, or Dropbox is not connected
        case notYet                 // connected, no copy saved yet
        case saved(Date)
        case failed(Date?)          // the last try failed; the date of the last good copy, if any
    }

    public struct Facts: Equatable {
        public var home: Home
        public var cloud: Cloud
        public var safetyCopies: Int
        /* The newest safety copy's day, "yyyy-MM-dd". */
        public var newestSafetyCopy: String?
        public var dropbox: DropboxCopy
        public var spreadsheet: Date?
        public init(home: Home, cloud: Cloud, safetyCopies: Int, newestSafetyCopy: String?,
                    dropbox: DropboxCopy, spreadsheet: Date?) {
            self.home = home; self.cloud = cloud; self.safetyCopies = safetyCopies
            self.newestSafetyCopy = newestSafetyCopy; self.dropbox = dropbox; self.spreadsheet = spreadsheet
        }
    }

    public enum State: Equatable {
        case safe([String])         // the proof, a few words each: "In iCloud", "safety copy from today"
        case attention(String)      // what is wrong, then what to do (2.51.1: no longer repeats the title)
        case unknown(String)        // why the app cannot tell yet

        public var isSafe: Bool { if case .safe = self { return true }; return false }
    }

    /* A safety copy older than this is named as old in the reason (the plan may simply not have changed). */
    public static let oldCopyDays = 7

    public static func state(_ f: Facts, now: Date, calendar: Calendar = .current) -> State {
        switch f.home {
        case .excel:
            return .unknown("Your plan lives in the Excel file in Dropbox, so the app cannot check its copies")
        case .notHereYet:
            return .unknown("Your plan has not arrived on this device yet")
        case .app:
            break
        }

        var proof: [String] = []
        if f.cloud == .same { proof.append("In iCloud") }
        // A Dropbox copy older than a week is no proof: the plan may have changed since (reviewer, 2.50).
        if case .saved(let at) = f.dropbox, now.timeIntervalSince(at) <= Double(oldCopyDays) * 86_400 { proof.append("copy in Dropbox from " + day(at, now: now, calendar: calendar)) }
        let safety = safetyWords(f, now: now, calendar: calendar)

        if !proof.isEmpty {
            var lines = proof
            if let copyDay = safety.day { lines.append("safety copy from " + copyDay) }
            else if let sheet = f.spreadsheet { lines.append("spreadsheet copy from " + day(sheet, now: now, calendar: calendar)) }
            return .safe(lines)
        }

        // No copy outside this device is proven.
        if f.cloud == .onItsWay, !isFailed(f.dropbox) {
            return .unknown(stillSending)
        }
        var why: [String] = []
        switch f.cloud {
        case .off: why.append("iCloud is off")
        case .trouble: why.append("iCloud has a problem")
        case .onItsWay: why.append("iCloud has not finished sending")
        case .same: break
        }
        if isFailed(f.dropbox) { why.append("the copy in Dropbox could not be saved") }
        switch safety.state {
        case .none: why.append("there is no safety copy yet")
        case .old(let days): why.append("the newest safety copy is \(days) days old")
        case .fresh: why.append("your copies are only on this device")
        }
        // 2.51.1: the title already says "Your plan needs a look" — the line gives the reason, then what to do.
        return .attention(capitalised(joined(why)) + ". " + whatToDo(f.cloud))
    }

    /* 2.51.1: the line under "Not checked yet" (before: it repeated "Not checked yet"). */
    public static let stillSending = "iCloud is still sending your plan. Nothing to do: the app checks again by itself."

    /* What he can do about it, in one sentence (2.51.1). */
    static func whatToDo(_ cloud: Cloud) -> String {
        switch cloud {
        case .off: return "Sign in to iCloud on this device, then open the app again."
        case .trouble: return "Open iCloud on the next page to see what it needs."
        case .onItsWay, .same: return "The app tries the Dropbox copy again the next time you open it."
        }
    }

    private static func capitalised(_ s: String) -> String {
        guard let first = s.first, !s.hasPrefix("iCloud") else { return s }
        return first.uppercased() + s.dropFirst()
    }

    /* The row's title for each state. */
    public static func title(_ s: State) -> String {
        switch s {
        case .safe: return "Your plan is safe"
        case .attention: return "Your plan needs a look"
        case .unknown: return "Not checked yet"
        }
    }

    /* The grey line under the title: the proof, or the reason. */
    public static func line(_ s: State) -> String {
        switch s {
        case .safe(let lines): return lines.joined(separator: " \u{00B7} ")
        case .attention(let why): return why
        case .unknown(let why): return why
        }
    }

    // MARK: helpers

    private enum SafetyAge { case none, fresh, old(Int) }

    private static func safetyWords(_ f: Facts, now: Date, calendar: Calendar) -> (state: SafetyAge, day: String?) {
        guard f.safetyCopies > 0, let key = f.newestSafetyCopy, let date = dayKeyDate(key, calendar: calendar) else {
            return (.none, nil)
        }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        return (days > oldCopyDays ? .old(days) : .fresh, day(date, now: now, calendar: calendar))
    }

    private static func isFailed(_ d: DropboxCopy) -> Bool { if case .failed = d { return true }; return false }

    /* "a", "a and b", "a, b and c". */
    private static func joined(_ parts: [String]) -> String {
        guard parts.count > 1 else { return parts.first ?? "" }
        return parts.dropLast().joined(separator: ", ") + " and " + parts.last!
    }

    static func dayKeyDate(_ key: String, calendar: Calendar) -> Date? {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
    }

    /* "today", "yesterday", "12 Dec". */
    public static func day(_ d: Date, now: Date, calendar: Calendar = .current) -> String {
        if calendar.isDate(d, inSameDayAs: now) { return "today" }
        if let y = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(d, inSameDayAs: y) { return "yesterday" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = "d MMM"
        return f.string(from: d)
    }
}
