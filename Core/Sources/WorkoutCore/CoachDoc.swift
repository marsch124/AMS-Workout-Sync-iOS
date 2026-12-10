import Foundation

/*
 * 2.42: the Coach chat as it travels through iCloud (coach.json, beside
 * diary.json), so the iPhone, the iPad and the Mac show the same chat.
 *
 * Joined like the diary: nothing is lost, the same either way round.
 *   - messages: every message of both sides, by its id; the same id twice →
 *     the copy whose card is further along wins: open < cancelled < applied
 *     < undone (a card only ever moves forward, so a late Cancel from a device
 *     that had not seen the Apply never hides a change the plan really has);
 *     the same state → the later mark (`changedAt`, else `at`), then the longer text;
 *     every time is kept in whole milliseconds, as the file keeps it;
 *     sorted by time, the newest `kept` kept;
 *   - clearedBefore: "New chat" never deletes; it hides everything before
 *     this moment on every device (the later date wins);
 *   - seenCheckins: the Sunday check-ins he has read (the dot), a union;
 *   - checkinOff: the Settings switch, the newer setting wins.
 * An older app (2.41 and before) never reads coach.json.
 */
extension CoachMessage {
    var wholeMilliseconds: CoachMessage {
        var m = CoachMessage(id: id, role: role, text: text, at: CoachDoc.whole(at), local: local, card: card,
                             kind: kind, week: week, about: about, aboutLabel: aboutLabel)
        m.changedAt = changedAt.map(CoachDoc.whole)
        return m
    }
}

public struct CoachDoc: Codable, Equatable, Sendable {
    public static let currentFormat = 1
    public static let kept = 60
    public static let fileName = "coach.json"

    public var format: Int = CoachDoc.currentFormat
    public var messages: [CoachMessage]
    public var clearedBefore: Date?
    public var seenCheckins: [String]
    public var checkinOff: Bool
    public var checkinOffAt: Date?

    public init(messages: [CoachMessage] = [], clearedBefore: Date? = nil, seenCheckins: [String] = [],
                checkinOff: Bool = false, checkinOffAt: Date? = nil) {
        self.messages = messages; self.clearedBefore = clearedBefore; self.seenCheckins = seenCheckins
        self.checkinOff = checkinOff; self.checkinOffAt = checkinOffAt
    }

    enum CodingKeys: String, CodingKey { case format, messages, clearedBefore, seenCheckins, checkinOff, checkinOffAt }

    /* Read forgivingly: a missing field is empty; a message that cannot be read is passed over, never the whole file. */
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        format = (try? c.decode(Int.self, forKey: .format)) ?? 1
        let raw: [Lenient] = ((try? c.decodeIfPresent([Lenient].self, forKey: .messages)) ?? nil) ?? []
        messages = raw.compactMap(\.value)
        clearedBefore = (try? c.decodeIfPresent(Date.self, forKey: .clearedBefore)) ?? nil
        seenCheckins = ((try? c.decodeIfPresent([String].self, forKey: .seenCheckins)) ?? nil) ?? []
        checkinOff = ((try? c.decodeIfPresent(Bool.self, forKey: .checkinOff)) ?? nil) ?? false
        checkinOffAt = (try? c.decodeIfPresent(Date.self, forKey: .checkinOffAt)) ?? nil
    }

    private struct Lenient: Decodable {
        let value: CoachMessage?
        init(from decoder: Decoder) throws { value = try? CoachMessage(from: decoder) }
    }

    public var isFromNewerApp: Bool { format > CoachDoc.currentFormat }

    // MARK: on disk

    public func encoded() throws -> Data {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .millisecondsSince1970
        e.outputFormatting = [.sortedKeys]
        return try e.encode(self)
    }

    public static func decoded(_ data: Data) throws -> CoachDoc {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .millisecondsSince1970
        return try d.decode(CoachDoc.self, from: data)
    }

    // MARK: what is shown

    /* The chat on screen: everything after the last "New chat". */
    public var visible: [CoachMessage] {
        guard let clearedBefore else { return messages }
        return messages.filter { $0.at >= clearedBefore }
    }

    /* The Sunday check-in of a week, if any device has written it. */
    public func checkin(week: String) -> CoachMessage? { messages.first { $0.id == CoachCheckin.id(week: week) } }

    /* The dot: the newest check-in on screen that he has not opened yet. */
    public var unreadCheckin: String? {
        guard let m = visible.last(where: \.isCheckin), let w = m.week, !seenCheckins.contains(w) else { return nil }
        return w
    }

    // MARK: changing it

    /* A new message, or a new copy of one already there (its card changed). */
    public mutating func put(_ new: CoachMessage) {
        let m = new.wholeMilliseconds
        if let i = messages.firstIndex(where: { $0.id == m.id }) { messages[i] = m } else { messages.append(m) }
        messages = Self.ordered(messages)
    }

    /* "New chat": hidden here and everywhere, kept in the file (so it can never come back from another device). */
    public mutating func clear(now: Date = Date()) {
        clearedBefore = max(clearedBefore ?? .distantPast, CoachDoc.whole(now))
    }

    public mutating func markSeen(_ week: String) {
        if !seenCheckins.contains(week) { seenCheckins.append(week); seenCheckins.sort() }
    }

    public mutating func setCheckin(on: Bool, now: Date = Date()) {
        checkinOff = !on
        checkinOffAt = CoachDoc.whole(max(now, (checkinOffAt ?? .distantPast).addingTimeInterval(0.001)))
    }

    static func ordered(_ list: [CoachMessage]) -> [CoachMessage] {
        Array(list.sorted { $0.at != $1.at ? $0.at < $1.at : $0.id.uuidString < $1.id.uuidString }.suffix(kept))
    }

    // MARK: two chats met in one

    static func stateRank(_ m: CoachMessage) -> Int {
        switch m.card?.state {
        case .undone?: return 3
        case .applied?: return 2
        case .cancelled?: return 1
        default: return 0
        }
    }

    /* Which of two copies of one message is kept. */
    static func winner(_ a: CoachMessage, _ b: CoachMessage) -> CoachMessage {
        if a == b { return a }
        let ra = stateRank(a), rb = stateRank(b)
        if ra != rb { return ra > rb ? a : b }
        if a.mark != b.mark { return a.mark > b.mark ? a : b }
        if a.text.count != b.text.count { return a.text.count > b.text.count ? a : b }
        return a.text >= b.text ? a : b
    }

    public static func merged(_ a: CoachDoc, _ b: CoachDoc) -> CoachDoc {
        var out = CoachDoc()
        out.format = max(a.format, b.format)
        var byID: [UUID: CoachMessage] = [:]
        for m in (a.messages + b.messages).map(\.wholeMilliseconds) {
            byID[m.id] = byID[m.id].map { winner($0, m) } ?? m
        }
        out.messages = ordered(Array(byID.values))
        out.clearedBefore = [a.clearedBefore, b.clearedBefore].compactMap { $0 }.max().map(whole)
        out.seenCheckins = Array(Set(a.seenCheckins).union(b.seenCheckins)).sorted()
        let ta = a.checkinOffAt ?? .distantPast, tb = b.checkinOffAt ?? .distantPast
        if ta != tb {
            out.checkinOff = ta > tb ? a.checkinOff : b.checkinOff
        } else {
            out.checkinOff = a.checkinOff || b.checkinOff
        }
        out.checkinOffAt = [a.checkinOffAt, b.checkinOffAt].compactMap { $0 }.max().map(whole)
        return out
    }

    public static func merged(_ docs: [CoachDoc]) -> CoachDoc {
        guard var out = docs.first else { return CoachDoc() }
        for d in docs.dropFirst() { out = merged(out, d) }
        return docs.count == 1 ? merged(out, out) : out
    }

    /*
     * One meeting: this device's chat with the iCloud file and its conflict
     * copies. An empty `cloud` is "nothing there yet", never "everything gone".
     */
    public static func join(local: CoachDoc, cloud: [CoachDoc], cloudFileThere: Bool)
        -> (doc: CoachDoc, changesLocal: Bool, changesCloud: Bool, newerApp: Bool) {
        if (cloud + [local]).contains(where: \.isFromNewerApp) { return (local, false, false, true) }
        let mine = merged([local])
        let joined = merged([mine] + cloud)
        let theirs = cloudFileThere ? cloud.first.map { merged([$0]) } : nil
        return (joined, joined != mine, theirs == nil || joined != theirs || cloud.count > 1, false)
    }

    /* A time as the file keeps it: whole milliseconds, so a copy read back equals the one written. */
    static func whole(_ d: Date) -> Date { Date(timeIntervalSince1970: (d.timeIntervalSince1970 * 1000).rounded() / 1000) }

    /* 2.42's first start on a device: the chat it kept on its own (UserDefaults) goes into the shared one. */
    public static func takingOver(_ old: [CoachMessage], into doc: CoachDoc) -> CoachDoc {
        merged(doc, CoachDoc(messages: old))
    }
}
