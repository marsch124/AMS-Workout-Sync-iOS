import Foundation
import SwiftUI
import UIKit
import WorkoutCore

/*
 * Photographs attached to a session, or to an extra. The web app's rules,
 * kept whole:
 *
 *   - They never go into the workbook (invariant 7). A picture lives on the
 *     phone beside the plan, and the app says so. Here that is Application
 *     Support, which the iPhone's own backup includes — the web app's storage
 *     was not, which is one of the reasons for this app.
 *   - Attribution follows the move-log rule: a session's identity is sheet +
 *     row, so the sport a photo was taken against has to still agree, or the
 *     photo is not shown against that session. It is not lost: orphans are
 *     counted in Settings and go into the export.
 *   - An extra is identified by day + activity + length, exactly as the
 *     writer recognises one (Extras.keyFor), so no sport guard there.
 *   - 1600 on the long edge, JPEG at 0.72: a phone photograph at roughly
 *     250 KB, still sharper than the screen it is looked at on.
 *
 * 2.53: he can put a session's photos in order (a number on each, kept in the
 * list) and crop or turn one (the untouched picture is kept beside it until he
 * removes the photo or goes back to the original). The photos are still on one
 * device only, so the order is kept where the photos are.
 */
struct PhotoMeta: Codable, Identifiable, Equatable {
    let id: String
    let workoutKey: String
    let disciplineId: String
    let dayKey: String
    let title: String
    let sheet: String
    let kind: String            // session | extra
    let addedAt: Date
    var bytes: Int
    let type: String
    var width: Int
    var height: Int
    /*
     * 2.53. Both may be missing: a list written before 2.53 has neither, and
     * 2.52 reading a newer list simply does not see them.
     *   order     the place he gave it by dragging (0 = first); none = not placed, shown after the placed ones, oldest first
     *   adjusted  true once he has cropped or turned it; the untouched picture is then kept beside it (<id>.orig.jpg)
     */
    var order: Int? = nil
    var adjusted: Bool? = nil
    /* 2.57: added while the plan lives in the app, where a session keeps its name for good (no Excel rows that shift). Older photos have none. */
    var named: Bool? = nil
}

/* What a photograph can hang on: a session or an extra. */
struct PhotoOwner {
    let key: String
    let disciplineId: String
    let dayKey: String
    let title: String
    let sheet: String

    init(_ w: Workout) {
        key = w.key; disciplineId = w.discipline.id; dayKey = w.dayKey; title = w.title; sheet = w.sheet
    }

    init(extra x: ExtraSummary) {
        key = Extras.keyFor(date: x.dayKey, label: x.label, minutes: x.minutes)
        disciplineId = x.activity; dayKey = x.dayKey; title = x.what.isEmpty ? x.label : x.what; sheet = ""
    }
}

@MainActor
final class PhotoStore: ObservableObject {
    static let shared = PhotoStore()
    nonisolated static let maxEdge: CGFloat = 1600
    nonisolated static let quality: CGFloat = 0.72

    @Published private(set) var index: [PhotoMeta] = []

    private var folder: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("photos")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
    private var indexURL: URL { folder.appendingPathComponent("index.json") }
    /* 2.48: the list was there at the start but could not be read. It is put aside before anything is written (KeptFile). */
    @Published private(set) var unread = false

    init() {
        if let data = try? Data(contentsOf: indexURL), let saved = try? JSONDecoder().decode([PhotoMeta].self, from: data) {
            index = saved.sorted { $0.addedAt < $1.addedAt }
        } else if FileManager.default.fileExists(atPath: indexURL.path) {
            unread = true
        }
        #if DEBUG
        // A picture or screen test of the photo pages starts with none, so its own four are made each time.
        if ProcessInfo.processInfo.environment["AMSWS_RESET"] != nil, Self.debugWantsNone { removeAll() }
        if let key = ProcessInfo.processInfo.environment["AMSWS_FAKE_PHOTOS"], index.isEmpty {
            let owner = PhotoOwner(key: key, disciplineId: ProcessInfo.processInfo.environment["AMSWS_FAKE_SPORT"] ?? "run",
                                   dayKey: "2026-09-12", title: "Long run", sheet: "Weekly Schedules")
            // 2.53: four, each told apart by its dots, when the order or the adjust page is to be shown.
            debugSeed(owner, count: Self.debugWantsFour ? 4 : 2)
        }
        #endif
    }

    #if DEBUG
    /* AMSWS_PHOTO_ORDER / AMSWS_PHOTO_ADJUST: the Photo order page, or the Adjust page, opened straight away (PhotoStrip). */
    static var debugWantsOrder: Bool { ProcessInfo.processInfo.environment["AMSWS_PHOTO_ORDER"] != nil }
    static var debugWantsAdjust: Bool { ProcessInfo.processInfo.environment["AMSWS_PHOTO_ADJUST"] != nil }
    static var debugWantsFour: Bool { debugWantsOrder || debugWantsAdjust }
    /* The Adjust page is opened once in a run, by the first strip that shows; "pending" hands it on to the viewer. */
    static var debugAdjustOpened = false
    static var debugOrderOpened = false
    static var debugDropped = false
    static var debugWantsNone: Bool { debugWantsFour || ProcessInfo.processInfo.environment["AMSWS_PHOTO_DROP"] != nil }
    static var debugAdjustPending = false

    /* Invented pictures: a plain ground and a white disc; with four, one to four dots in a corner tell them apart and show a turn. */
    func debugSeed(_ owner: PhotoOwner, count: Int) {
        let hues: [CGFloat] = [0.55, 0.1, 0.75, 0.33]
        for n in 0..<min(count, hues.count) {
            let img = UIGraphicsImageRenderer(size: CGSize(width: 1200, height: 900)).image { ctx in
                UIColor(hue: hues[n], saturation: 0.5, brightness: 0.8, alpha: 1).setFill()
                ctx.fill(CGRect(x: 0, y: 0, width: 1200, height: 900))
                UIColor.white.setFill()
                ctx.cgContext.fillEllipse(in: CGRect(x: 400, y: 250, width: 400, height: 400))
                if count > 2 {
                    for dot in 0...n { ctx.cgContext.fillEllipse(in: CGRect(x: 70 + dot * 130, y: 70, width: 90, height: 90)) }
                }
            }
            if let data = img.jpegData(compressionQuality: 0.9) { add(data, to: owner) }
        }
    }
    #endif

    /* False when the list could not be written; what is in memory is then ahead of what is kept. */
    @discardableResult
    private func saveIndex() -> Bool {
        // 2.48: never an empty list over one that could not be read — that one is kept under a dated name first.
        if unread {
            guard KeptFile.putAside(indexURL, readsNow: { (try? JSONDecoder().decode([PhotoMeta].self, from: $0)) != nil }) else { return false }
            unread = false
        }
        do {
            try JSONEncoder().encode(index).write(to: indexURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    /*
     * A photograph belongs to a session by the row it was taken against —
     * and a row number is not a name. Insert a line in Excel and every row
     * below it shifts, so Weekly Schedules!7 becomes !8 and the pictures
     * taken against it quietly stop being shown anywhere (13 October 2026:
     * "Can not see any photo thumbnails in the Today view").
     *
     * So the row is tried first, and failing that the day and the sport,
     * which a shifting row does not change. Two sessions of one sport on one
     * day would then share their pictures; that is a far smaller harm than
     * pictures that cannot be found at all, and the row match keeps them
     * apart in every other case.
     */
    /* 2.57: "name|sport" of every session in the plan, kept by Store. */
    var inPlan: Set<String> = []
    var namesAreForGood = false

    func belongsTo(_ photo: PhotoMeta, _ owner: PhotoOwner) -> Bool {
        PhotoMatch.belongs(photoKey: photo.workoutKey, photoDay: photo.dayKey, photoSport: photo.disciplineId,
                           ownerKey: owner.key, ownerDay: owner.dayKey, ownerSport: owner.disciplineId,
                           nameHolds: photo.named == true && inPlan.contains(photo.workoutKey + "|" + photo.disciplineId))
    }

    /* 2.53: in his order — the ones he placed first, then the rest as added (PhotoRules253.inOrder). The first is the one the cards show. */
    func ordered(_ list: [PhotoMeta]) -> [PhotoMeta] {
        PhotoRules253.inOrder(list, number: { $0.order }, added: { $0.addedAt })
    }
    func photos(for owner: PhotoOwner) -> [PhotoMeta] { ordered(index.filter { belongsTo($0, owner) }) }
    func count(for owner: PhotoOwner) -> Int { index.reduce(0) { $0 + (belongsTo($1, owner) ? 1 : 0) } }
    /* 2.53: what is really kept — an adjusted photo's untouched original counts too. */
    var totalBytes: Int { index.reduce(0) { $0 + $1.bytes + ($1.adjusted == true ? originalBytes($1.id) : 0) } }

    /*
     * 2.53: the order he dragged them into, written once. Every photo named
     * gets its place as a number; the others are left as they are. False when
     * the list could not be written — nothing is changed then.
     */
    @discardableResult
    func setOrder(_ ids: [String]) -> Bool {
        let place = Dictionary(ids.enumerated().map { ($0.element, $0.offset) }, uniquingKeysWith: { first, _ in first })
        let before = index
        let after = before.map { photo -> PhotoMeta in
            guard let n = place[photo.id], photo.order != n else { return photo }
            var placed = photo
            placed.order = n
            return placed
        }
        guard after != before else { return true }
        index = after
        if saveIndex() { return true }
        index = before
        return false
    }

    func orphans(owners: [PhotoOwner]) -> [PhotoMeta] {
        index.filter { photo in !owners.contains { belongsTo(photo, $0) } }
    }

    func url(_ id: String) -> URL { folder.appendingPathComponent(id + ".jpg") }

    /* 2.53: the untouched picture of a photo he has cropped or turned, kept beside it so nothing is ever lost. */
    func originalURL(_ id: String) -> URL { folder.appendingPathComponent(id + ".orig.jpg") }
    func hasOriginal(_ id: String) -> Bool { FileManager.default.fileExists(atPath: originalURL(id).path) }
    private func originalBytes(_ id: String) -> Int {
        ((try? FileManager.default.attributesOfItem(atPath: originalURL(id).path))?[.size] as? NSNumber)?.intValue ?? 0
    }

    /*
     * 2.53: an adjusted picture in place of the one kept. In this order, so a
     * stop at any point loses nothing: the untouched picture is copied aside
     * first (once — a second adjust keeps the first original), then the new
     * one is written in one piece, and only then the list. False = nothing
     * was changed.
     */
    @discardableResult
    func replace(id: String, with data: Data, width: Int, height: Int) -> Bool {
        guard let at = index.firstIndex(where: { $0.id == id }), !data.isEmpty else { return false }
        let fm = FileManager.default
        var keptNow = false
        if !fm.fileExists(atPath: originalURL(id).path) {
            do { try fm.copyItem(at: url(id), to: originalURL(id)); keptNow = true } catch { return false }
        }
        do { try data.write(to: url(id), options: .atomic) } catch {
            if keptNow { try? fm.removeItem(at: originalURL(id)) }
            return false
        }
        var changed = index[at]
        changed.bytes = data.count
        changed.width = width
        changed.height = height
        changed.adjusted = true
        index[at] = changed
        saveIndex()
        return true
    }

    /* 2.53: the untouched picture put back; its copy aside is then no longer needed. False = nothing was changed. */
    @discardableResult
    func restoreOriginal(_ id: String) -> Bool {
        guard let at = index.firstIndex(where: { $0.id == id }),
              let data = try? Data(contentsOf: originalURL(id)), !data.isEmpty else { return false }
        do { try data.write(to: url(id), options: .atomic) } catch { return false }
        try? FileManager.default.removeItem(at: originalURL(id))
        var changed = index[at]
        changed.bytes = data.count
        if let size = UIImage(data: data)?.size {
            changed.width = Int(size.width)
            changed.height = Int(size.height)
        }
        changed.adjusted = nil
        index[at] = changed
        saveIndex()
        return true
    }
    func data(_ id: String) -> Data? { try? Data(contentsOf: url(id)) }
    func image(_ id: String) -> UIImage? { data(id).flatMap(UIImage.init(data:)) }

    /* Shrunk, or kept as it came if shrinking would not make it smaller. */
    nonisolated static func shrink(_ original: Data) -> (data: Data, width: Int, height: Int) {
        guard let image = UIImage(data: original) else { return (original, 0, 0) }
        let size = image.size
        let scale = min(1, maxEdge / max(size.width, size.height))
        let out = CGSize(width: max(1, (size.width * scale).rounded()), height: max(1, (size.height * scale).rounded()))
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        // Drawing through UIImage honours the EXIF orientation, so a portrait
        // photograph does not arrive on its side.
        let drawn = UIGraphicsImageRenderer(size: out, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: out)) }
        guard let jpeg = drawn.jpegData(compressionQuality: quality), jpeg.count < original.count else {
            return (original, Int(size.width), Int(size.height))
        }
        return (jpeg, Int(out.width), Int(out.height))
    }

    @discardableResult
    func add(_ original: Data, to owner: PhotoOwner) -> PhotoMeta? { keep(Self.shrink(original), to: owner) }

    /* 2.57: the same, with the reading and shrinking off the main thread, so a page never freezes on big photos. nil = not a picture, or not kept. */
    func addInBackground(_ original: Data, to owner: PhotoOwner, round: Int) async -> PhotoMeta? {
        // `round`: draftRound when the whole batch began; a form left or saved since then takes no more of it.
        let made = await Task.detached(priority: .userInitiated) { () -> (data: Data, width: Int, height: Int)? in
            guard UIImage(data: original) != nil else { return nil }
            return PhotoStore.shrink(original)
        }.value
        guard let made, owner.key != PhotoOwner.draft.key || round == draftRound else { return nil }
        return keep(made, to: owner)
    }

    private func keep(_ shrunk: (data: Data, width: Int, height: Int), to owner: PhotoOwner) -> PhotoMeta? {
        let id = "p" + String(Int(Date().timeIntervalSince1970 * 1000), radix: 36) + String(Int.random(in: 0..<1_679_616), radix: 36)
        do { try shrunk.data.write(to: url(id), options: .atomic) } catch { return nil }
        let meta = PhotoMeta(id: id, workoutKey: owner.key, disciplineId: owner.disciplineId, dayKey: owner.dayKey,
                             title: owner.title, sheet: owner.sheet, kind: owner.key.hasPrefix("extra:") ? "extra" : "session",
                             addedAt: Date(), bytes: shrunk.data.count, type: "image/jpeg", width: shrunk.width, height: shrunk.height,
                             named: namesAreForGood ? true : nil)
        index.append(meta)
        // 2.57: a photo the list could not take is not said to be kept.
        guard saveIndex() else {
            index.removeAll { $0.id == id }
            try? FileManager.default.removeItem(at: url(id))
            return nil
        }
        return meta
    }

    /*
     * A photograph follows its extra when the extra is corrected.
     *
     * An extra is named by its day, its activity and its length — the way the
     * writer recognises one — so changing any of those three gives it a new
     * name, and pictures left under the old one would belong to nothing. They
     * are not lost when that happens (orphans are counted and exported), but
     * "shown nowhere" is not good enough for a picture of the walk you took.
     */
    /* 2.57: a new extra's form was saved (its photos go to the extra) or left (they go). A photo still being read for that form is then not kept. */
    private(set) var draftRound = 0
    func draftSaved(as saved: PhotoOwner) {
        draftRound += 1
        reassign(from: .draft, to: saved)
    }
    func draftLeft() {
        draftRound += 1
        for photo in photos(for: .draft) { remove(photo.id) }
    }

    func reassign(from: PhotoOwner, to: PhotoOwner) {
        guard !from.key.isEmpty, !to.key.isEmpty, from.key != to.key else { return }
        var moved = false
        index = index.map { photo in
            guard belongsTo(photo, from) else { return photo }
            moved = true
            return PhotoMeta(id: photo.id, workoutKey: to.key, disciplineId: to.disciplineId, dayKey: to.dayKey,
                             title: to.title, sheet: to.sheet, kind: photo.kind, addedAt: photo.addedAt,
                             bytes: photo.bytes, type: photo.type, width: photo.width, height: photo.height,
                             order: photo.order, adjusted: photo.adjusted, named: photo.named)
        }
        if moved { saveIndex() }
    }

    func remove(_ id: String) {
        try? FileManager.default.removeItem(at: url(id))
        try? FileManager.default.removeItem(at: originalURL(id))   // 2.53: its kept original goes with it
        index.removeAll { $0.id == id }
        saveIndex()
    }

    func removeAll() {
        for photo in index {
            try? FileManager.default.removeItem(at: url(photo.id))
            try? FileManager.default.removeItem(at: originalURL(photo.id))
        }
        index = []
        saveIndex()
    }

    /* A name a person can read in a folder six months later — the web app's fileNameFor. */
    static func fileName(_ photo: PhotoMeta, seen: inout Set<String>) -> String {
        var safe = photo.title.folding(options: .diacriticInsensitive, locale: nil)
        safe = safe.replacingOccurrences(of: "[^A-Za-z0-9 +-]+", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        safe = String(safe.prefix(40)).replacingOccurrences(of: " ", with: "-")
        let sport = photo.disciplineId.isEmpty ? "session" : photo.disciplineId
        let ext = photo.type == "image/png" ? "png" : (photo.type == "image/heic" ? "heic" : "jpg")
        var name = [photo.dayKey.isEmpty ? "undated" : photo.dayKey, sport, safe].filter { !$0.isEmpty }.joined(separator: "_") + "." + ext
        let base = String(name.dropLast(ext.count + 1))
        var n = 2
        while seen.contains(name) { name = base + "-\(n)." + ext; n += 1 }
        seen.insert(name)
        return name
    }

    /* Every photo, orphans included, as a stored zip for the share sheet. 2.53: an adjusted photo goes out as it is now. */
    func exportZip() -> Data {
        var seen = Set<String>()
        var files: [(name: String, data: Data)] = []
        for photo in index {
            guard let data = data(photo.id) else { continue }
            files.append((Self.fileName(photo, seen: &seen), data))
        }
        return ZipBuilder.build(files)
    }

    /*
     * The web app's own export, brought in. Its files are named
     * YYYY-MM-DD_sport_Title.jpg, so each is matched to a session on that day
     * with that sport — by wording first — or to an extra by day. Anything
     * that finds no home is kept as an orphan rather than dropped: it is in
     * the count and in the next export.
     */
    func importZip(_ zip: Data, plan: [Workout], extras: [ExtraSummary]) throws -> (imported: Int, unplaced: Int) {
        let archive = try ZipArchive(data: zip)
        var imported = 0
        var unplaced = 0
        for entry in archive.entries where entry.name.lowercased().hasSuffix(".jpg") || entry.name.lowercased().hasSuffix(".jpeg") || entry.name.lowercased().hasSuffix(".png") {
            guard let data = try? archive.bytes(entry.name), !data.isEmpty else { continue }
            let file = (entry.name as NSString).lastPathComponent
            let stem = (file as NSString).deletingPathExtension
            let parts = stem.components(separatedBy: "_")
            let day = parts.count > 0 ? parts[0] : ""
            let sport = parts.count > 1 ? parts[1] : ""
            let titleWords = parts.count > 2 ? parts[2...].joined(separator: " ").replacingOccurrences(of: "-", with: " ").lowercased() : ""
            let sameDay = plan.filter { $0.dayKey == day && $0.discipline.id == sport }
            let owner: PhotoOwner?
            if let byTitle = sameDay.first(where: { !titleWords.isEmpty && $0.title.lowercased().hasPrefix(String(titleWords.prefix(12))) }) {
                owner = PhotoOwner(byTitle)
            } else if let one = sameDay.first {
                owner = PhotoOwner(one)
            } else if let extra = extras.first(where: { $0.dayKey == day && ($0.activity == sport || sport == "session") }) {
                owner = PhotoOwner(extra: extra)
            } else {
                owner = nil
            }
            if let owner {
                if add(data, to: owner) != nil { imported += 1 }
            } else {
                // Kept with what the name says, shown nowhere, counted everywhere.
                let orphan = PhotoOwner(key: "", disciplineId: sport, dayKey: day, title: titleWords, sheet: "")
                if add(data, to: orphan) != nil { imported += 1; unplaced += 1 }
            }
        }
        return (imported, unplaced)
    }
}

extension PhotoOwner {
    /* 2.57: a new extra that is not saved yet. "extra:" makes the match exact; Save hands its photos to the real one.
       One name for good: if the app is ended before Save, the photos are there again in the next new extra's form. */
    static let draft = PhotoOwner(key: "extra:draft", disciplineId: "", dayKey: "", title: "New extra workout", sheet: "")

    init(key: String, disciplineId: String, dayKey: String, title: String, sheet: String) {
        self.key = key; self.disciplineId = disciplineId; self.dayKey = dayKey; self.title = title; self.sheet = sheet
    }
}
