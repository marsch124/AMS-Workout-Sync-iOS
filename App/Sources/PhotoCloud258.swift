import Foundation
import SwiftUI
import UIKit
import WorkoutCore

/*
 * 2.58 (his pick, 25 December 2026): his training photos on all his devices.
 *
 * In the app's iCloud folder:
 *   Sync/photos.json   the list (PhotoDoc258): which photo, which workout, what order, what was removed
 *   Photos/<name>.jpg  the pictures, each named by what is in it (SHA-256), so none is ever written over
 *
 * Each device keeps every photo in its own folder too. A meeting: join the
 * list with the other devices', send up the pictures iCloud lacks, write the
 * list, then fetch the pictures this device lacks. A picture goes up before
 * the list that names it. It runs beside the plan's meeting, never inside it:
 * photos can not delay or stop the plan. Only a device that holds the plan
 * takes part; one that runs an older version keeps its photos to itself until
 * it is updated, and then brings them along.
 *
 * Never lost: nothing is cleared away but pictures of photos he removed (or
 * replaced by a crop), and a photo missing from iCloud's list is never taken
 * for removed. Never doubled: a photo has one name on all devices, and the
 * very same picture on the same workout under two names becomes one.
 */
@MainActor
final class PhotoCloud258: ObservableObject {
    static let shared = PhotoCloud258()

    /* The photos of this device meet iCloud. */
    @Published private(set) var on = false
    /* Pictures still on their way: up from here, down to here. */
    @Published private(set) var up = 0
    @Published private(set) var down = 0
    @Published private(set) var needsUpdate = false
    /* iCloud has no room for them. */
    @Published private(set) var full = false
    /* The photos of this device have met iCloud, now or at an earlier start: a removal then goes to all devices, sooner or later. */
    private static let metKey = "amsws.photosMetICloud"
    @Published private(set) var met = UserDefaults.standard.bool(forKey: metKey)
    /* While something is open: 20 s, then ever longer, up to 5 minutes. Afresh when something changes. */
    private var pause: Double = 20

    private var container: URL?
    private var park: ((Data, String) -> Void)?
    private var running = false
    private var again = false
    private var later: Task<Void, Never>?
    private var due: Date?
    private var sent: Set<String> = []

    init() { PhotoStore.shared.onChange = { [weak self] in self?.pause = 20; self?.soon(1) } }

    /*
     * 2.58.1: how the last 20 dropped photos went. Kept on the device, and copied to Sync/photo-drops-<device>.txt in
     * his own iCloud folder (each device its own file, so none writes over another's): time, model, iOS, build, the
     * kinds of picture offered, seconds, sizes and fault numbers. No picture, no name, no workout.
     */
    private static let dropsKey = "amsws.photoDrops"
    private var dropEntries: [(id: UUID, text: String)] = []
    private var dropWriting: Task<Void, Never>?

    func noteDrop(_ id: UUID, _ began: Date, _ lines: [String]) {
        if dropEntries.isEmpty { dropEntries = (UserDefaults.standard.stringArray(forKey: Self.dropsKey) ?? []).map { (UUID(), $0) } }
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        let head = "\(ISO8601DateFormatter().string(from: began)) \(UIDevice.current.model) \(UIDevice.current.systemVersion) build \(build)"
        let text = ([head] + lines).joined(separator: "\n  ")
        if let at = dropEntries.firstIndex(where: { $0.id == id }) {
            // The notes of one drop come as separate little tasks: the longest is the newest.
            guard text.count > dropEntries[at].text.count else { return }
            dropEntries[at].text = text
        } else {
            dropEntries.append((id, text))
            dropEntries = Array(dropEntries.suffix(20))
        }
        UserDefaults.standard.set(dropEntries.map(\.text), forKey: Self.dropsKey)
        sendDrops()
    }

    private func sendDrops() {
        guard let container, dropWriting == nil, let all = UserDefaults.standard.stringArray(forKey: Self.dropsKey), !all.isEmpty else { return }
        let device = String((UIDevice.current.identifierForVendor?.uuidString ?? "device").prefix(8))
        let file = container.appendingPathComponent("Sync/photo-drops-\(device).txt")
        dropWriting = Task {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            let now = UserDefaults.standard.stringArray(forKey: Self.dropsKey) ?? all
            await Task.detached(priority: .utility) { _ = CloudFiles.write(Data(now.joined(separator: "\n\n").utf8), to: file) }.value
            dropWriting = nil
            if UserDefaults.standard.stringArray(forKey: Self.dropsKey) != now { sendDrops() }
        }
    }

    /* PlanCloud calls this at the end of each of its meetings, once the plan itself is in order. */
    func meet(in container: URL, park: @escaping (Data, String) -> Void) {
        if self.container != container { sent = [] }
        let first = self.container == nil
        self.container = container
        self.park = park
        if first { sendDrops() }   // what was dropped before iCloud was there
        go()
    }

    /* iCloud signed out, or another account: nothing here changes, nothing travels. */
    func stop() {
        container = nil
        later?.cancel(); due = nil
        on = false; up = 0; down = 0; full = false
    }

    func soon(_ seconds: Double) {
        guard container != nil else { return }
        // A meeting already planned for sooner stands.
        let when = Date().addingTimeInterval(seconds)
        if let due, due > Date(), due <= when { return }
        due = when
        later?.cancel()
        later = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.due = nil
            self?.go()
        }
    }

    /* The app goes to the background: a photo just added is handed to iCloud first. */
    func finish() async {
        guard container != nil else { return }
        later?.cancel(); due = nil
        go()
        var waited = 0
        while running && waited < 150 { try? await Task.sleep(nanoseconds: 100_000_000); waited += 1 }
    }

    private func go() {
        guard let container else { return }
        guard !running else { again = true; return }
        running = true
        Task {
            let open = up + down
            await meeting(container)
            if up + down < open { pause = 20 }   // it moves: soon again
            running = false
            if again { again = false; soon(0.3) }
            else if up > 0 || down > 0, UIApplication.shared.applicationState == .active { soon(pause); pause = min(pause * 2, 300) }
            else if up == 0, down == 0 { pause = 20 }
        }
    }

    private func meeting(_ container: URL) async {
        let photos = PhotoStore.shared
        guard !photos.unread else { return }
        await photos.nameOlderPhotos()
        let listURL = container.appendingPathComponent("Sync").appendingPathComponent(PhotoDoc258.fileName)
        let folder = container.appendingPathComponent("Photos", isDirectory: true)

        // 1. The list, joined.
        let read = await Task.detached(priority: .utility) { CloudFiles.read(listURL) }.value
        var cloud: [PhotoDoc258] = [], merged: [Data] = [], there = false
        switch read {
        case .waiting: soon(5); return
        case .absent: break
        case .found(let data, let conflicts, _):
            if ([data] + conflicts).compactMap(CloudFiles.formatNumber).contains(where: { $0 > PhotoDoc258.currentFormat }) { needsUpdate = true; return }
            if let doc = try? PhotoDoc258.decoded(data) { cloud.append(doc); there = true } else { park?(data, PhotoDoc258.fileName) }
            for bytes in conflicts { if let doc = try? PhotoDoc258.decoded(bytes) { cloud.append(doc); merged.append(bytes) } }
        }
        needsUpdate = false
        let join = PhotoDoc258.join(local: photos.forMeeting(), cloud: cloud, cloudFileThere: there)

        // 2. The pictures iCloud lacks, before the list that names them.
        let needed = join.doc.needed
        let here = photos.filesHere().filter { needed.contains($0.key) }
        let sentAll = await Task.detached(priority: .utility) { () -> Bool in
            let names = Set(CloudFiles.names(in: folder))
            var all = true
            for (name, url) in here where !names.contains(name + ".jpg") {
                // Only a picture that is what its name says.
                guard let data = try? Data(contentsOf: url), PhotoStore.name(of: data) == name else { continue }
                if CloudFiles.write(data, to: folder.appendingPathComponent(name + ".jpg")) == nil { all = false }
            }
            return all
        }.value

        // 3. The list, there and here.
        var written = true
        if join.changesCloud {
            let doc = join.doc, resolving = merged
            written = await Task.detached(priority: .utility) { () -> Bool in
                guard let data = try? doc.encoded() else { return false }
                return CloudFiles.write(data, to: listURL, resolving: resolving) != nil
            }.value
        }
        guard self.container == container else { return }
        photos.take(join.doc)
        on = true
        if !met { met = true; UserDefaults.standard.set(true, forKey: Self.metKey) }

        // 4. The pictures this device lacks, the newest workouts first.
        var open = 0, came: [PhotoStore.Arrival] = []
        // Eight at a time: one write of the list and one redraw for all of them.
        func keep() { open += came.count - photos.arrived(came); came = [] }
        for (id, picture) in photos.missing() {
            let got = await Task.detached(priority: .utility) { () -> (Data, Data?)? in
                func fetch(_ name: String) -> Data? {
                    guard case .found(let data, _, _) = CloudFiles.read(folder.appendingPathComponent(name + ".jpg")), PhotoStore.name(of: data) == name else { return nil }
                    return data
                }
                let main = fetch(picture.file)
                let original = picture.original.map(fetch)   // both are asked for, even when the first is still on its way
                guard let main else { return nil }
                if let original { guard let original else { return nil }; return (main, original) }
                return (main, nil)
            }.value
            guard self.container == container else { return }
            if let got {
                came.append(.init(id: id, picture: picture, data: got.0, original: got.1))
                if came.count == 8 { keep() }
            } else { open += 1 }
        }
        keep()
        if down != open { down = open }

        // 5. Pictures of removed photos go, once the list that says so is written.
        let spare = join.doc.spare.subtracting(photos.forMeeting().needed)
        let known = sent
        let state = await Task.detached(priority: .utility) { () -> (waiting: Int, sent: Set<String>, full: Bool) in
            let names = Set(CloudFiles.names(in: folder))
            if written {
                for name in spare where names.contains(name + ".jpg") { CloudFiles.remove(folder.appendingPathComponent(name + ".jpg")) }
            }
            // 6. What iCloud has really taken.
            var sent = known, waiting = 0, full = false
            for name in needed where names.contains(name + ".jpg") && !sent.contains(name) {
                var url = folder.appendingPathComponent(name + ".jpg")
                url.removeAllCachedResourceValues()
                let v = try? url.resourceValues(forKeys: [.isUbiquitousItemKey, .ubiquitousItemIsUploadedKey, .ubiquitousItemUploadingErrorKey])
                if v?.isUbiquitousItem == true, v?.ubiquitousItemIsUploaded == false {
                    waiting += 1
                    if v?.ubiquitousItemUploadingError?.code == NSUbiquitousFileNotUploadedDueToQuotaError { full = true }
                } else { sent.insert(name) }
            }
            return (waiting, sent, full)
        }.value
        sent = state.sent
        if up != state.waiting { up = state.waiting }
        if full != state.full { full = state.full }
        if !sentAll || !written { soon(30) }
    }

    /* Settings \u{203A} Photos, in one line. */
    var words: String {
        if needsUpdate { return "Update this app: your photos come from a newer version." }
        if full { return "Your iCloud is full: \(up) photo\(up == 1 ? "" : "s") cannot reach your other devices yet. They are safe on this \(Device.word)." }
        if !on, met { return "The same on all your devices, as soon as iCloud is reached." }
        guard on else { return "On this \(Device.word) only, until it meets your iCloud." }
        let open = up + down
        return "The same on all your devices, through iCloud." + (open > 0 ? " \(open) still on \(open == 1 ? "its" : "their") way." : "")
    }
    /* What a removal takes with it. */
    var removeWords: String { met ? "It goes from all your devices." : "It is the only copy." }
}
