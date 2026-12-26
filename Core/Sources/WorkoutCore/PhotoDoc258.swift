import Foundation

/*
 * 2.58: the list of his training photos that all his devices share
 * (`Sync/photos.json` in the app's iCloud folder). The pictures themselves lie
 * beside it in `Photos/`, each named by what is in it (its SHA-256), so a
 * picture is never written over and the same picture is there once.
 *
 * Every photo has a name for good (its id). What can change about it is kept
 * in three groups, each with its own time: where it belongs, its place in the
 * order, and the picture (cropped, turned, put back). When two lists meet, per
 * group the newest wins, so a crop on the iPad and a new order on the iPhone
 * both stand. A removal always wins, for good: a device that still holds the
 * photo can never bring it back.
 *
 * Merging gives the same list whichever way round the devices meet
 * (commutative, associative, idempotent).
 */
public struct PhotoRecord258: Codable, Equatable, Sendable {
    /* Which workout. */
    public struct Place: Codable, Equatable, Sendable {
        public var key: String, sport: String, day: String, title: String, sheet: String, kind: String
        public var named: Bool
        public var at: Int64
        public init(key: String, sport: String, day: String, title: String, sheet: String, kind: String, named: Bool, at: Int64) {
            self.key = key; self.sport = sport; self.day = day; self.title = title; self.sheet = sheet; self.kind = kind
            self.named = named; self.at = at
        }
    }
    /* The picture as it is now, and the untouched one kept beside it once he has cropped or turned it. */
    public struct Picture: Codable, Equatable, Sendable {
        public var file: String
        public var original: String?
        public var type: String
        public var width: Int, height: Int, bytes: Int
        public var at: Int64
        public init(file: String, original: String?, type: String, width: Int, height: Int, bytes: Int, at: Int64) {
            self.file = file; self.original = original; self.type = type
            self.width = width; self.height = height; self.bytes = bytes; self.at = at
        }
    }
    public struct Order: Codable, Equatable, Sendable {
        public var number: Int?
        public var at: Int64
        public init(number: Int?, at: Int64) { self.number = number; self.at = at }
    }

    public var place: Place
    public var picture: Picture
    public var order: Order
    /* When it was added, and when it was taken (when the picture says so): whole milliseconds since 1970. */
    public var added: Int64
    public var taken: Int64?
    public var removed: Bool
    /* Pictures it once had, no longer needed: the only ones that may be cleared away. */
    public var past: [String]

    public init(place: Place, picture: Picture, order: Order, added: Int64, taken: Int64? = nil, removed: Bool = false, past: [String] = []) {
        self.place = place; self.picture = picture; self.order = order
        self.added = added; self.taken = taken; self.removed = removed; self.past = past
    }

    /* The pictures this photo needs. */
    public var files: [String] { removed ? [] : [picture.file] + (picture.original.map { [$0] } ?? []) }
    private var everyFile: [String] { [picture.file] + (picture.original.map { [$0] } ?? []) + past }

    static func text<T: Encodable>(_ v: T) -> String {
        let e = JSONEncoder(); e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return (try? e.encode(v)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }
    private static func newer<T: Encodable & Equatable>(_ a: T, _ b: T, _ at: (T) -> Int64) -> T {
        if a == b { return a }   // nearly always: nothing to weigh
        if at(a) != at(b) { return at(a) > at(b) ? a : b }
        return text(a) >= text(b) ? a : b
    }

    public static func merge(_ a: PhotoRecord258, _ b: PhotoRecord258) -> PhotoRecord258 {
        var out = PhotoRecord258(place: newer(a.place, b.place, { $0.at }), picture: newer(a.picture, b.picture, { $0.at }),
                                 order: newer(a.order, b.order, { $0.at }), added: min(a.added, b.added),
                                 taken: [a.taken, b.taken].compactMap { $0 }.min(), removed: a.removed || b.removed)
        let now = [out.picture.file, out.picture.original].compactMap { $0 }
        out.past = Set(a.everyFile + b.everyFile).subtracting(now).sorted()
        return out
    }
}

public struct PhotoDoc258: Codable, Equatable, Sendable {
    public static let currentFormat = 1
    public static let fileName = "photos.json"
    public var format = PhotoDoc258.currentFormat
    public var photos: [String: PhotoRecord258] = [:]
    public init() {}

    public var live: [String: PhotoRecord258] { photos.filter { !$0.value.removed } }
    /* Every picture some photo still needs. */
    public var needed: Set<String> { Set(photos.values.flatMap(\.files)) }
    /* The pictures no photo needs any more. Never "whatever is not in the list": another device's list may still be on its way. */
    public var spare: Set<String> {
        var gone = Set<String>()
        for r in photos.values {
            gone.formUnion(r.past)
            if r.removed { gone.insert(r.picture.file); if let o = r.picture.original { gone.insert(o) } }
        }
        return gone.subtracting(needed).subtracting([""])
    }

    public mutating func remove(_ ids: [String]) { for id in ids { photos[id]?.removed = true } }

    public static func merge(_ a: PhotoDoc258, _ b: PhotoDoc258) -> PhotoDoc258 {
        var out = PhotoDoc258()
        out.format = max(a.format, b.format)
        out.photos = a.photos.merging(b.photos) { PhotoRecord258.merge($0, $1) }
        return out
    }

    /*
     * The very same picture on the very same workout under two names (added by hand on two devices before they
     * shared): the one added first stays. Only when both show the same bytes, so two shots of a burst both stay.
     */
    public func withoutDoubles() -> PhotoDoc258 {
        var out = self
        let groups = Dictionary(grouping: live) { $0.value.place.key + "\n" + $0.value.place.day + "\n" + $0.value.place.sport + "\n" + $0.value.picture.file }
        for (_, same) in groups where same.count > 1 {
            let keep = same.min { ($0.value.added, $0.key) < ($1.value.added, $1.key) }!.key
            out.remove(same.map(\.key).filter { $0 != keep })
        }
        return out
    }

    /* One meeting. An empty `cloud` is "nothing there yet", never "everything gone". */
    public static func join(local: PhotoDoc258, cloud: [PhotoDoc258], cloudFileThere: Bool) -> (doc: PhotoDoc258, changesCloud: Bool) {
        let joined = cloud.reduce(local) { merge($0, $1) }.withoutDoubles()
        return (joined, !cloudFileThere || cloud.first != joined || cloud.count > 1)
    }

    public func encoded() throws -> Data {
        let e = JSONEncoder(); e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try e.encode(self)
    }
    public static func decoded(_ data: Data) throws -> PhotoDoc258 { try JSONDecoder().decode(PhotoDoc258.self, from: data) }

    /* A stamp that never goes backwards, even with the clock set back. */
    public static func stamp(after old: Int64?, now: Date = Date()) -> Int64 {
        max(Int64((now.timeIntervalSince1970 * 1000).rounded()), (old ?? 0) + 1)
    }
}

/* 2.58: when a workout was, so the photos taken during it can be offered. */
public enum PhotoWindow258 {
    /* A shot at the finish line is of the workout too. */
    public static let margin: TimeInterval = 15 * 60
    public static func around(start: Date, seconds: Double) -> ClosedRange<Date> {
        let long = seconds.isFinite ? min(max(seconds, 0), 24 * 3600) : 0
        return start.addingTimeInterval(-margin)...start.addingTimeInterval(long + margin)
    }
    /* Already on the workout: taken at the same moment. A time read from the picture itself knows only its whole second; two shots of a burst are two photos. */
    public static func isThere(_ taken: Date, among: [Date]) -> Bool {
        among.contains { t in
            let s = t.timeIntervalSince1970
            return abs(t.timeIntervalSince(taken)) < 0.002 || (s == s.rounded() && taken.timeIntervalSince1970.rounded(.down) == s)
        }
    }
}

/* 2.58: the five marks under This week. 2.63: a sport has its colour once it was done. */
public enum WeekSports258 {
    /*
     * 2.63 (his ask): all five marks always stand on the week's button; a sport has its colour once it was done this
     * week, in the plan or as an extra. `done` = sport ids of the week's done sessions and extras; a brick is bike and run,
     * a race all three, yoga is mobility.
     */
    public static func performed(_ done: [String]) -> Set<String> {
        Set(done.flatMap { id -> [String] in
            switch id {
            case "brick": return ["bike", "run"]
            case "race": return ["swim", "bike", "run"]
            case "yoga": return ["mobility"]
            default: return [id]
            }
        })
    }
}

/* 2.58: all photos, by month, the newest first; within a month the newest day first, and a workout's own photos in his order. */
public enum PhotoMonths258 {
    public static func grouped<T>(_ items: [T], day: (T) -> String) -> [(month: String, items: [T])] {
        let sorted = items.enumerated().sorted { a, b in
            let x = day(a.element), y = day(b.element)
            return x != y ? x > y : a.offset < b.offset
        }.map(\.element)
        var out: [(month: String, items: [T])] = []
        for i in sorted {
            let m = String(day(i).prefix(7))
            if out.last?.month == m { out[out.count - 1].items.append(i) } else { out.append((m, [i])) }
        }
        return out
    }
}
