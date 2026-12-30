import Foundation

/*
 * 2.83 (his yes 30 Dec 2026): a done session has two notes in one box, "Note" (the plan's own Notes column, the same
 * as in the log form) and "Ache or pain" (the shelf's niggle).
 */
public enum SessionNote {
    /* The note as it stands now: what still waits to be written goes before what the plan holds. */
    public static func text(_ w: Workout) -> String {
        if let p = w.pending, !p.missed {
            if let n = p.notes, !n.isEmpty { return n }
            if p.cleared?.contains("notes") == true { return "" }
        }
        return w.results["notes"]?.text ?? ""
    }

    /*
     * The entry that writes only the note. What still waits for this session travels with it, as with "How hard
     * was it?". Nil when he changed nothing. An emptied note is really emptied. When another device changed the note
     * while his page was open, both are kept.
     */
    public static func entry(_ w: Workout, _ typed: String, opened: String) -> LogEntry? {
        func trim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
        let was = trim(opened), now = trim(text(w))
        var new = trim(typed)
        guard new != was, new != now else { return nil }
        if now != was, !now.isEmpty {
            // His page began with the older words: only what he added goes under the newer ones.
            let rest = new.dropFirst(was.count)
            let added = trim(new.hasPrefix(was) && (was.isEmpty || rest.first?.isWhitespace != false) ? String(rest) : new)
            guard !added.isEmpty else { return nil }
            new = now + "\n" + added
        }
        var e = LogEntry()
        if let p = w.pending, !p.missed { e = p }
        var cleared = (e.cleared ?? []).filter { $0 != "notes" }
        if new.isEmpty { cleared.append("notes") }
        e.notes = new.isEmpty ? nil : new
        e.cleared = cleared.isEmpty ? nil : cleared
        return e
    }
}

/* Words typed and not yet saved: kept on this device until Save or Cancel, so a closed app loses nothing. */
public struct SessionNoteDraft: Codable, Equatable {
    public var opened: String
    public var text: String
    public init(opened: String, text: String) { self.opened = opened; self.text = text }

    private static func key(_ workout: String) -> String { "session-note-draft/" + workout }
    public static func load(_ workout: String, _ d: UserDefaults = .standard) -> SessionNoteDraft? {
        d.data(forKey: key(workout)).flatMap { try? JSONDecoder().decode(SessionNoteDraft.self, from: $0) }
    }
    public static func keep(_ draft: SessionNoteDraft, _ workout: String, _ d: UserDefaults = .standard) {
        guard draft.text != draft.opened else { return forget(workout, d) }
        d.set(try? JSONEncoder().encode(draft), forKey: key(workout))
    }
    public static func forget(_ workout: String, _ d: UserDefaults = .standard) { d.removeObject(forKey: key(workout)) }
}

/* A lap's figures, short (his ask): "1 km", "0.13 km", "5:04", "1:02:03". */
public enum LapWords {
    public static func distance(_ metres: Double) -> String {
        guard metres.isFinite else { return "—" }
        return jsNumberString((metres / 10).rounded() / 100) + "\u{00A0}km"
    }

    public static func time(_ seconds: Double) -> String {
        guard seconds.isFinite else { return "—" }
        let t = max(0, SafeNumbers264.whole(seconds))
        let h = t / 3600, m = t % 3600 / 60, s = String(format: "%02d", t % 60)
        return h > 0 ? "\(h):" + String(format: "%02d", m) + ":" + s : "\(m):" + s
    }
}
