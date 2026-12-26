import Photos
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import WorkoutCore

/*
 * 2.58 (his picks, 25 December 2026):
 *   - SmallPhoto258       a small picture, read once and off the main thread
 *   - .takesPhotos(for:)  a photo dropped straight onto a workout's card
 *   - WorkoutShots258     in Log details: the photos taken during that workout, one tap each to add
 *   - PhotosPage258       every training photo, month by month; a tap opens its workout
 */

// MARK: - small pictures

struct SmallPhoto258: View {
    @ObservedObject private var photos = PhotoStore.shared
    let id: String
    /* The long edge it is drawn at, in pixels. */
    var edge: CGFloat = 480
    @State private var image: UIImage?
    @State private var shown = ""

    private static let kept: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>(); c.countLimit = 400; c.totalCostLimit = 60_000_000; return c
    }()

    /* A new picture under the same name (cropped, turned, put back, come from another device) has another key. */
    private var key: String {
        let p = photos.index.first { $0.id == id }
        return "\(id)|\(Int(edge))|\(p?.pictureAt ?? 0)|\(p?.bytes ?? 0)|\(p?.width ?? 0)"
    }

    var body: some View {
        let key = key
        let ready = shown == key ? image : Self.kept.object(forKey: key as NSString)
        Group {
            if let ready { Image(uiImage: ready).resizable().scaledToFill() } else { Theme.surface2 }
        }
        .task(id: key) {
            if let k = Self.kept.object(forKey: key as NSString) { image = k; shown = key; return }
            let url = photos.url(id), edge = edge
            let made = await Task.detached(priority: .userInitiated) { () -> UIImage? in
                guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                      let small = CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                                                                 kCGImageSourceCreateThumbnailWithTransform: true,
                                                                                 kCGImageSourceThumbnailMaxPixelSize: edge] as CFDictionary) else { return nil }
                return UIImage(cgImage: small)
            }.value
            guard !Task.isCancelled else { return }
            if let made { Self.kept.setObject(made, forKey: key as NSString, cost: Int(made.size.width * made.size.height * 4)) }
            image = made; shown = key
        }
    }
}

// MARK: - a photo dropped straight onto a workout

@MainActor
final class PhotoAdder258: ObservableObject {
    static let shared = PhotoAdder258()
    /* The workout photos are being added to, and what is said on its card for a moment. */
    @Published private(set) var busy: String?
    @Published private(set) var said: (key: String, words: String)?
    private var clearing: Task<Void, Never>?

    func take(_ providers: [NSItemProvider], for owner: PhotoOwner) -> Bool {
        guard !providers.isEmpty else {
            PhotoCloud258.shared.noteDrop(UUID(), Date(), ["the drop held nothing"])
            say(PhotoStrip.notCome(1), owner.key)
            return false
        }
        guard busy == nil else { say("Still adding the last ones. Drop these again in a moment.", owner.key); return false }
        // The reading starts here, inside the drop: later the other app may no longer hand them over.
        let coming = providers.prefix(PhotoStrip.mostAtOnce).map(PhotoDrop.start)
        let more = providers.count - coming.count, isPhoto = providers.map(PhotoDrop.isPhoto)
        busy = owner.key
        let photos = PhotoStore.shared, round = photos.draftRound
        Task {
            var added = 0, there = 0, notCome = 0
            for (n, one) in coming.enumerated() {
                var data: Data?
                for await d in one { data = d; break }
                if data == nil, isPhoto[n] { notCome += 1 }
                let before = Set(photos.index.map(\.id))
                if let data, let one = await photos.addInBackground(data, to: owner, round: round) {
                    if before.contains(one.id) { there += 1 } else { added += 1 }
                }
            }
            busy = nil
            var lines: [String] = []
            if added > 0 { lines.append("\(added) photo\(added == 1 ? "" : "s") added") }
            if there > 0 { lines.append(there == 1 && added == 0 ? "Already there" : "\(there) already there") }
            if notCome > 0 { lines.append(PhotoStrip.notCome(notCome)) }
            let leftOut = coming.count - added - there - notCome
            if leftOut > 0 { lines.append(String(PhotoStrip.leftOutLine(leftOut).dropLast())) }
            if more > 0 { lines.append("Only \(PhotoStrip.mostAtOnce) at a time: \(more) not added.") }
            say(lines.joined(separator: ". "), owner.key)
        }
        return true
    }

    private func say(_ words: String, _ key: String) {
        said = (key, words)
        clearing?.cancel()
        clearing = Task {
            try? await Task.sleep(nanoseconds: words.count > 55 ? 12_000_000_000 : words.count > 20 ? 6_000_000_000 : 2_500_000_000)
            if !Task.isCancelled { said = nil }
        }
    }
}

/* A card takes photos; on the week board and in the month, where workouts are dragged between days, it hands a workout on to its day. */
private struct CardDrop258: DropDelegate {
    static let photoTypes: [UTType] = [.image, .fileURL]
    static let sessionTypes: [UTType] = [.utf8PlainText, .plainText]
    let owner: PhotoOwner
    let session: ((String) -> Bool)?
    @Binding var over: Over?
    enum Over { case photo, session }

    private func kind(_ info: DropInfo) -> Over? {
        if info.hasItemsConforming(to: Self.photoTypes) { return .photo }
        return session != nil && info.hasItemsConforming(to: Self.sessionTypes) ? .session : nil
    }
    func validateDrop(info: DropInfo) -> Bool { kind(info) != nil }
    func dropEntered(info: DropInfo) { over = kind(info) }
    func dropExited(info: DropInfo) { over = nil }
    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: kind(info) == .session ? .move : .copy) }
    func performDrop(info: DropInfo) -> Bool {
        over = nil
        switch kind(info) {
        case .photo?:
            let providers = info.itemProviders(for: Self.photoTypes)
            return MainActor.assumeIsolated { PhotoAdder258.shared.take(providers, for: owner) }
        case .session?:
            guard let session, let one = info.itemProviders(for: Self.sessionTypes).first else { return false }
            _ = one.loadObject(ofClass: NSString.self) { text, _ in
                guard let key = text as? String else { return }
                Task { @MainActor in _ = session(key) }
            }
            return true
        case nil: return false
        }
    }
}

private struct TakesPhotos258: ViewModifier {
    @ObservedObject private var adder = PhotoAdder258.shared
    let owner: PhotoOwner?
    let corner: CGFloat
    var session: ((String) -> Bool)?
    @State private var over: CardDrop258.Over?

    private var words: String? {
        guard let owner else { return nil }
        if over == .photo { return "Let go to add" }
        if adder.busy == owner.key { return "Adding\u{2026}" }
        return adder.said?.key == owner.key ? adder.said?.words : nil
    }

    func body(content: Content) -> some View {
        if let owner {
            content
                .overlay {
                    if let over {
                        RoundedRectangle(cornerRadius: corner, style: .continuous)
                            .strokeBorder(over == .photo ? Theme.today : Theme.plan, lineWidth: over == .photo ? 3 : 2).allowsHitTesting(false)
                    }
                }
                .overlay {
                    if let words {
                        Text(words).font(.footnote.weight(.semibold)).foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.mainButton))
                            .allowsHitTesting(false)
                            .accessibilityIdentifier("photo-card-words")
                    }
                }
                .onDrop(of: CardDrop258.photoTypes + (session == nil ? [] : CardDrop258.sessionTypes),
                        delegate: CardDrop258(owner: owner, session: session, over: $over))
        } else {
            content
        }
    }
}

extension View {
    /* Photos dropped on this card go to its workout. A rest day takes none. `session`: a workout let go here goes on to its day. */
    func takesPhotos(for w: Workout, corner: CGFloat = 14, session: ((String) -> Bool)? = nil) -> some View {
        modifier(TakesPhotos258(owner: w.discipline.id == "rest" ? nil : PhotoOwner(w), corner: corner, session: session))
    }
    func takesPhotos(for x: ExtraSummary, corner: CGFloat = 14, session: ((String) -> Bool)? = nil) -> some View {
        modifier(TakesPhotos258(owner: PhotoOwner(extra: x), corner: corner, session: session))
    }
}

#if DEBUG
/* AMSWS_DRAG_PHOTO=1: an invented picture to drag, over every tab, so a screen test can really drop one on a card. */
struct DragPhoto258: View {
    var body: some View {
        if ProcessInfo.processInfo.environment["AMSWS_DRAG_PHOTO"] != nil {
            Text("photo").font(.caption).foregroundStyle(.white).frame(width: 60, height: 60).background(Color.purple)
                .onDrag {
                    NSItemProvider(object: UIGraphicsImageRenderer(size: CGSize(width: 600, height: 400)).image { c in
                        UIColor.purple.setFill(); c.fill(CGRect(x: 0, y: 0, width: 600, height: 400))
                    })
                }
                .accessibilityIdentifier("debug-drag-photo")
        }
    }
}
#endif

// MARK: - the photos taken during a workout

/* What Log details knows of the workout: its day, and (asked only when needed) when it was. */
struct WorkoutMoment258 {
    let day: String
    let window: () async -> ClosedRange<Date>?
    /* Grows when more is known of the workout's time (Apple Health or Garmin has answered): then it looks again. */
    var known = 0
}

struct WorkoutShots258: View {
    @ObservedObject private var photos = PhotoStore.shared
    let owner: PhotoOwner
    let moment: WorkoutMoment258
    let busy: Bool
    /* The photo's bytes and its time: the strip adds it like any other. */
    let add: (_ load: @escaping () async -> Data?, _ taken: Date?) -> Void

    struct Shot: Identifiable {
        let id: String
        let date: Date
        let small: () async -> UIImage?
        let full: () async -> Data?
    }
    @State private var shots: [Shot] = []
    @State private var during = false
    @State private var asked = false
    @State private var looked = false
    @State private var refused = false
    @State private var looking = false
    @State private var round = 0
    /* "Only some photos": the app may not see them all, so an empty answer says why. */
    @State private var some = false

    private static var debug: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_WORKOUT_SHOTS"] != nil
        #else
        return false
        #endif
    }
    private var allowed: Bool {
        if Self.debug { return asked }
        let s = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        return s == .authorized || s == .limited
    }

    var body: some View {
        let there = photos.photos(for: owner).compactMap(\.taken)
        let open = shots.filter { !PhotoWindow258.isThere($0.date, among: there) }
        VStack(alignment: .leading, spacing: 6) {
            if !looked {
                Button { Task { await ask() } } label: {
                    Text(looking ? "Looking\u{2026}" : "Show photos from this workout").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered).controlSize(.small).tint(Theme.today).disabled(looking)
                .accessibilityIdentifier("shots-show")
                if refused { toSettings("The app may not see your photos. Allow it in the settings of this \(Device.word), under Photos.") }
            } else if !open.isEmpty {
                Text(during ? "Taken during this workout" : "Taken that day")
                    .font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                    .accessibilityIdentifier("shots-heading")
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 8) {
                        ForEach(Array(open.enumerated()), id: \.element.id) { n, shot in
                            Button { add(shot.full, shot.date) } label: { ShotTile258(shot: shot) }
                                .buttonStyle(.plain)
                                .disabled(busy)
                                .accessibilityLabel("Add the photo taken at " + shot.date.formatted(date: .omitted, time: .shortened))
                                .accessibilityIdentifier("shot-\(n + 1)")
                        }
                    }
                }
                .frame(height: 96)
            } else if asked, some, shots.isEmpty {
                toSettings("You let the app see only some photos, and none of them is from that day. Allow all in the settings of this \(Device.word), under Photos.")
            } else if asked {
                // Said only when he has just asked: otherwise nothing to show takes no room.
                Text(shots.isEmpty ? "No photos on this \(Device.word) from that day." : "All of them are added.")
                    .font(.footnote).foregroundStyle(Theme.secondary)
                    .accessibilityIdentifier("shots-none")
            }
        }
        .task(id: moment.known) { if allowed { await look() } }
    }

    @ViewBuilder private func toSettings(_ words: String) -> some View {
        Text(words).font(.footnote).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
        Button("Open settings") { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }
            .settingsButton(tint: Theme.today)
    }

    private func ask() async {
        asked = true
        if !Self.debug {
            let s = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
            guard s == .authorized || s == .limited else { refused = true; return }
        }
        refused = false
        await look()
    }

    private func look() async {
        #if DEBUG
        if Self.debug { shots = Self.invented(moment.day); during = true; looked = true; return }
        #endif
        round += 1
        let mine = round
        looking = true
        some = PHPhotoLibrary.authorizationStatus(for: .readWrite) == .limited
        let window = await moment.window()
        guard mine == round else { return }   // a newer look, which knows more, is under way
        looking = false
        var found = window.map(Self.assets) ?? []
        during = !found.isEmpty
        // The watch's time is not known, or nothing was taken then: the whole day is offered, and says so.
        if found.isEmpty, let day = Self.day(moment.day) { found = Self.assets(day) }
        shots = found
        looked = true
    }

    private static func day(_ key: String) -> ClosedRange<Date>? {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        guard let start = f.date(from: key), let end = Calendar.current.date(byAdding: .day, value: 1, to: start) else { return nil }
        return start...end.addingTimeInterval(-0.001)
    }

    private static func assets(_ range: ClosedRange<Date>) -> [Shot] {
        let o = PHFetchOptions()
        o.predicate = NSPredicate(format: "creationDate >= %@ AND creationDate <= %@", range.lowerBound as NSDate, range.upperBound as NSDate)
        o.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        o.fetchLimit = 200
        var out: [Shot] = []
        PHAsset.fetchAssets(with: .image, options: o).enumerateObjects { asset, _, _ in
            guard !asset.mediaSubtypes.contains(.photoScreenshot), let date = asset.creationDate else { return }
            out.append(Shot(id: asset.localIdentifier, date: date, small: { await small(asset) }, full: { await full(asset) }))
        }
        return out
    }

    private static func small(_ asset: PHAsset) async -> UIImage? {
        let o = PHImageRequestOptions()
        o.isNetworkAccessAllowed = true; o.deliveryMode = .highQualityFormat; o.resizeMode = .fast
        return await withCheckedContinuation { c in
            PHImageManager.default().requestImage(for: asset, targetSize: CGSize(width: 240, height: 240), contentMode: .aspectFill, options: o) { image, _ in
                c.resume(returning: image)
            }
        }
    }

    private static func full(_ asset: PHAsset) async -> Data? {
        let o = PHImageRequestOptions()
        o.isNetworkAccessAllowed = true; o.deliveryMode = .highQualityFormat; o.version = .current
        return await withCheckedContinuation { c in
            PHImageManager.default().requestImageDataAndOrientation(for: asset, options: o) { data, _, _, _ in c.resume(returning: data) }
        }
    }

    #if DEBUG
    private static func invented(_ day: String) -> [Shot] {
        let start = Self.day(day)?.lowerBound ?? Date()
        return [UIColor.systemOrange, .systemPurple, .systemGreen].enumerated().map { n, colour in
            let image = UIGraphicsImageRenderer(size: CGSize(width: 800, height: 600)).image { c in
                colour.setFill(); c.fill(CGRect(x: 0, y: 0, width: 800, height: 600))
            }
            return Shot(id: "shot\(n)", date: start.addingTimeInterval(Double(7 * 3600 + n * 780)), small: { image }, full: { image.jpegData(compressionQuality: 0.9) })
        }
    }
    #endif
}

private struct ShotTile258: View {
    let shot: WorkoutShots258.Shot
    @State private var image: UIImage?
    var body: some View {
        VStack(spacing: 2) {
            Group {
                if let image { Image(uiImage: image).resizable().scaledToFill() } else { Theme.surface2 }
            }
            .frame(width: 76, height: 76)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(alignment: .bottomTrailing) {
                Glyph(name: "icon-plus", size: 16).foregroundStyle(.white)
                    .padding(3).background(Circle().fill(Theme.mainButton)).padding(4)
            }
            Text(shot.date.formatted(date: .omitted, time: .shortened)).font(.caption2.monospacedDigit()).foregroundStyle(Theme.secondary)
        }
        .contentShape(Rectangle())
        .task { if image == nil { image = await shot.small() } }
    }
}

// MARK: - all photos, month by month

struct PhotosPage258: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var photos = PhotoStore.shared
    @ObservedObject private var cloud = PhotoCloud258.shared
    @State private var path = NavigationPath()
    @State private var openExtra: ExtraSummary?
    @State private var alone: PhotoMeta?

    private struct Home { var sport: String; var name: String; var open: Open }
    private enum Open { case session(String), extra(ExtraSummary), race(RaceWeekTarget), none }
    private struct RaceStop: Hashable { let day: String }

    /* Each photo's workout, found by the same rule as on the workout's own page. */
    private func homes(_ list: [PhotoMeta]) -> [String: Home] {
        let byDay = Dictionary(grouping: store.displayed, by: \.dayKey)
        let byKey = Dictionary(store.displayed.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        let extras = Dictionary(store.allExtras.map { (PhotoOwner(extra: $0).key, $0) }, uniquingKeysWith: { a, _ in a })
        let races = Dictionary(RaceWeekTarget.past(store).map { (RaceResults253.owner($0).key, $0) }, uniquingKeysWith: { a, _ in a })
        var out: [String: Home] = [:]
        for p in list {
            if let x = extras[p.workoutKey] { out[p.id] = Home(sport: Extras.activity(x.activity).colorId, name: x.what.isEmpty ? x.label : x.what, open: .extra(x)); continue }
            if let r = races[p.workoutKey] { out[p.id] = Home(sport: "race", name: r.title, open: .race(r)); continue }
            let near = (byKey[p.workoutKey].map { [$0] } ?? []) + (byDay[p.dayKey] ?? [])
            if let w = near.first(where: { photos.belongsTo(p, PhotoOwner($0)) }) {
                out[p.id] = Home(sport: w.discipline.id, name: w.title.bikeWords, open: .session(w.key))
            }
        }
        return out
    }

    /* The day a photo stands under: its workout's day now (it may have moved), else the day it was added to. */
    private func day(_ p: PhotoMeta, _ h: Home?) -> String {
        if case .session(let key)? = h?.open, let w = store.workout(key) { return w.dayKey }
        return p.dayKey
    }

    var body: some View {
        let list = photos.ordered(photos.index.filter { $0.workoutKey != PhotoOwner.draft.key })
        let homes = homes(list)
        let months = PhotoMonths258.grouped(list) { day($0, homes[$0.id]) }
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    if months.isEmpty {
                        Text(cloud.down > 0 ? "Your photos are on their way from iCloud." : "No photos yet. Add one on a workout\u{2019}s page, or drop it on a workout.")
                            .font(.subheadline).foregroundStyle(Theme.secondary)
                            .padding(.top, 20)
                            .accessibilityIdentifier("photos-page-empty")
                    } else if cloud.down > 0 {
                        Text("\(cloud.down) more on \(cloud.down == 1 ? "its" : "their") way from iCloud.").font(.footnote).foregroundStyle(Theme.secondary)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 104, maximum: 180), spacing: 8)], alignment: .leading, spacing: 10) {
                        ForEach(months, id: \.month) { m in
                            Section {
                                ForEach(m.items) { p in tile(p, homes[p.id]) }
                            } header: {
                                HStack(spacing: 6) {
                                    Text(m.month.isEmpty ? "No date" : MonthGrid.title(m.month)).font(.headline).foregroundStyle(Theme.progress)
                                    Text("\u{00B7} \(m.items.count)").font(.subheadline.monospacedDigit()).foregroundStyle(Theme.secondary)
                                    Spacer(minLength: 0)
                                }
                                .padding(.top, 8)
                                .accessibilityElement(children: .combine)
                                .accessibilityAddTraits(.isHeader)
                                .accessibilityIdentifier("photos-month-" + m.month)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
                .readableWidth(1100)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Photos")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("photos-page-done")
                }
            }
            .navigationDestination(for: String.self) { key in SessionView(key: key) }
            .navigationDestination(for: RaceStop.self) { stop in
                if let race = RaceWeekTarget.past(store).first(where: { $0.day == stop.day }) { RaceResultPage253(target: race) }
            }
            .sheet(item: $openExtra) { x in ExtraDetailView(extra: x).environmentObject(store) }
            .fullScreenCover(item: $alone) { p in PhotoViewer(photo: p, all: [p]) }
        }
        .accessibilityIdentifier("photos-page")
    }

    private func tile(_ p: PhotoMeta, _ h: Home?) -> some View {
        Button {
            switch h?.open ?? .none {
            case .session(let key): path.append(key)
            case .extra(let x): openExtra = x
            case .race(let r): path.append(RaceStop(day: r.day))
            case .none: alone = p
            }
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Color.clear.aspectRatio(1, contentMode: .fit)
                    .overlay { SmallPhoto258(id: p.id) }
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                HStack(spacing: 5) {
                    Circle().fill(h.map { $0.sport == "race" ? RaceLook.fill : Theme.sport($0.sport) } ?? Theme.secondary).frame(width: 8, height: 8)
                    Text(Self.short(day(p, h))).font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(Theme.text)
                    Text(h?.name ?? "No workout").font(.caption).foregroundStyle(Theme.secondary).lineLimit(1)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Photo, " + Self.short(day(p, h)) + ", " + (h?.name ?? "no workout"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("photos-tile")
    }

    /* "Sat 12": the month stands above. */
    private static func short(_ key: String) -> String {
        guard let d = parseDayKey(key) else { return "" }
        return shortDay.string(from: d)
    }
    private static let shortDay = Dates.formatter("EEE d")
}
