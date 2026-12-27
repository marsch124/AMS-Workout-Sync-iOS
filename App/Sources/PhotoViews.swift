import SwiftUI
import PhotosUI
import UIKit
import UniformTypeIdentifiers
import WorkoutCore

/*
 * The strip on a session, an extra or a race result: thumbnails, then — where
 * it can add — Add photo (the camera or several of his own at once) and, from
 * two photos on, Change order. 2.53: his order is kept, the first photo is the
 * one the cards show, and a photo that could not be read is said, not dropped
 * in silence.
 */
struct PhotoStrip: View {
    @ObservedObject private var photos = PhotoStore.shared
    let owner: PhotoOwner
    /* 2.57: a session's and an extra's own page can add too (his ask, 25 December 2026: "Where are they??").
       From 1.1 (50) to 2.56 only the forms behind the pen could. False: the pictures and nothing to press. */
    var canAdd = false
    /* Told when one is added, so a form knows the screen was not idle. */
    var onAdded: (() -> Void)?
    /* Told when the camera, the picker, the viewer or the order page is over the page (Space must not mark the session done then). */
    var onCovered: ((Bool) -> Void)?
    /* Told while chosen or dropped photos are being read: a form then waits with Save. */
    var onLoading: ((Bool) -> Void)?
    /* 2.58: Log details hands over when the workout was, and the photos taken then are offered. */
    var moment: WorkoutMoment258?
    static let waitLine = "Your photos are still being added. Press Save again in a moment."
    @State private var picked: [PhotosPickerItem] = []
    @State private var showCamera = false
    @State private var choosing = false
    @State private var viewing: PhotoMeta?
    @State private var ordering = false
    /* One plain line when a photo could not be read or kept. */
    @State private var problem: String?
    /* Reading the chosen photos: a big one may first have to come from iCloud. */
    @State private var adding = false
    /* Something is held over the landing spot. */
    @State private var over = false
    private var covered: Bool { showCamera || choosing || ordering || viewing != nil }

    /* 2.53: as many as he may choose in one go (6 before). */
    static let mostAtOnce = 12

    private var mine: [PhotoMeta] { photos.photos(for: owner) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !mine.isEmpty || canAdd {
                SectionHeading(text: mine.isEmpty ? "Photos" : "Photos · \(mine.count)")
            }
            if canAdd {
                VStack(alignment: .leading, spacing: 6) { content }   // 2.67 (his ask): less room above, between and below
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(over ? Theme.today.opacity(0.22) : Theme.surface))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Theme.today, style: StrokeStyle(lineWidth: over ? 3 : 1.5, dash: over ? [] : [7, 5])))
                    .contentShape(Rectangle())
                    .onDrop(of: [.image, .fileURL, .movie, .url], isTargeted: $over) { drop($0) }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("photo-landing")
            } else {
                content
            }
        }
        .onChange(of: picked) { _, items in
            guard !items.isEmpty else { return }
            picked = []
            keep(items.count) { try? await items[$0].loadTransferable(type: Data.self) }
        }
        .onChange(of: adding) { _, now in onLoading?(now) }
        .onChange(of: covered) { _, now in onCovered?(now) }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { data in
                guard let data else { return }   // he closed the camera without a photo
                if photos.add(data, to: owner) != nil {
                    problem = nil
                    onAdded?()
                } else {
                    problem = "The photo could not be saved. Take it again."
                }
            }
            .ignoresSafeArea()
        }
        .fullScreenCover(item: $viewing) { photo in
            PhotoViewer(photo: photo, all: mine)
        }
        .sheet(isPresented: $ordering) {
            PhotoOrderPage(owner: owner)
        }
        #if DEBUG
        .onAppear { debugOpen() }
        #endif
    }

    /* What is inside the landing spot (2.57), or bare where nothing can be added. */
    @ViewBuilder private var content: some View {
        if !mine.isEmpty {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(Array(mine.enumerated()), id: \.element.id) { n, photo in
                    Button { viewing = photo } label: {
                        Thumb(id: photo.id)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Photo \(n + 1) of \(mine.count)")
                    .accessibilityIdentifier("photo-thumb-\(n + 1)")
                }
            }
        }
        if canAdd {
            HStack(spacing: 10) {
                Glyph(name: "icon-camera", size: 26).foregroundStyle(Theme.today)
                Text(over ? "Let go to add" : "Drag photos here from the Photos app")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("photo-drop-words")
            // Removing sits behind a tap on the photo, so the screen says so.
            if !mine.isEmpty {
                Text(HereWords253.here("Tap a photo to see it big, adjust it or remove it."))
                    .font(.caption).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("photo-tap-hint")
            }
            let two = mine.count >= 2
            HStack(spacing: 8) {
                // One button, not two: the camera is a choice inside it rather
                // than a button of its own (his ask, 2026-09-30).
                Menu {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button { showCamera = true } label: {
                            MenuWords(words: "Take a photo", glyph: "icon-camera")
                        }
                    }
                    Button { choosing = true } label: {
                        MenuWords(words: "Choose from my photos", glyph: "icon-plus")
                    }
                } label: {
                    Label { Text(adding ? "Adding\u{2026}" : "Add photo") } icon: { Glyph(name: "icon-plus", size: 18) }
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: two ? .infinity : nil)
                }
                .buttonStyle(.bordered).controlSize(.small).tint(Theme.today)
                .disabled(adding)
                .accessibilityIdentifier("photo-add")
                .photosPicker(isPresented: $choosing, selection: $picked, maxSelectionCount: Self.mostAtOnce,
                              selectionBehavior: .ordered, matching: .images)
                // Side by side and equally wide, once there is an order to change.
                if two {
                    Button { ordering = true } label: {
                        Text("Change order")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered).controlSize(.small).tint(Theme.today)
                    .accessibilityIdentifier("photo-change-order")
                }
            }
            if let moment {
                WorkoutShots258(owner: owner, moment: moment, busy: adding) { load, taken in keep(1, taken: taken) { _ in await load() } }
            }
            if photos.unread {
                Text("The list of your photos could not be read just now. The photos are still on this \(Device.word). Close the app and open it again before you add new ones.")
                    .font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let problem {
                Text(problem)
                    .font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("photo-add-problem")
            }
        }
    }

    /* One after the other, so they are kept in the order he chose or dropped them. */
    private func keep(_ count: Int, tooMany: Int = 0, taken: Date? = nil, photos fromDrop: [Bool] = [], _ load: @escaping (Int) async -> Data?) {
        problem = nil
        adding = true
        let round = photos.draftRound
        Task { @MainActor in
            var leftOut = 0, notCome = 0
            for n in 0..<count {
                let data = await load(n)
                if let data, await photos.addInBackground(data, to: owner, round: round, taken: taken) != nil {
                    onAdded?()
                } else if data == nil, fromDrop.indices.contains(n), fromDrop[n] {
                    notCome += 1
                } else {
                    leftOut += 1
                }
            }
            var lines: [String] = []
            if leftOut > 0 { lines.append(Self.leftOutLine(leftOut)) }
            if notCome > 0 { lines.append(Self.notCome(notCome) + ". Or use Add photo.") }
            if tooMany > 0 { lines.append("Only \(Self.mostAtOnce) at a time: \(tooMany) not added. Drop those again.") }
            problem = lines.isEmpty ? nil : lines.joined(separator: " ")
            adding = false
        }
    }

    /* 2.57: photos dropped on the landing spot, from Photos, Files or the Finder. */
    private func drop(_ providers: [NSItemProvider]) -> Bool {
        guard !providers.isEmpty else {
            PhotoCloud258.shared.noteDrop(UUID(), Date(), ["the drop held nothing"])
            problem = Self.notCome(1) + ". Or use Add photo."
            return false
        }
        guard !adding else {
            problem = "Still adding the last ones. Drop these again in a moment."
            return false
        }
        // The reading starts here, inside the drop: later the other app may no longer hand them over.
        let coming = providers.prefix(Self.mostAtOnce).map(PhotoDrop.start)
        keep(coming.count, tooMany: providers.count - coming.count, photos: providers.map(PhotoDrop.isPhoto)) { n in
            for await data in coming[n] { return data }
            return nil
        }
        return true
    }

    /* 2.58.1: a photo the other app did not hand over: what to do. */
    static func notCome(_ n: Int) -> String {
        n == 1 ? "1 photo did not come. Open it in Photos, then drag it again" : "\(n) photos did not come. Open them in Photos, then drag them again"
    }

    /* "1 photo could not be read or saved and was left out." */
    static func leftOutLine(_ n: Int) -> String {
        n == 1 ? "1 photo could not be read or saved and was left out." : "\(n) photos could not be read or saved and were left out."
    }

    #if DEBUG
    /*
     * For a picture, with invented photos (four are made for this strip when it has too few):
     *   AMSWS_PHOTO_ORDER=1   a strip that can add opens the Photo order page
     *   AMSWS_PHOTO_ADJUST=1  the first strip that shows opens its first photo, and the viewer opens Adjust photo
     * A moment is waited first, so a page that is itself still opening is not in the way.
     */
    private func debugOpen() {
        // AMSWS_PHOTO_DROP=1: two invented pictures arrive as if dropped (the hand's own drag cannot be played by a switch).
        if ProcessInfo.processInfo.environment["AMSWS_PHOTO_DROP"] != nil, canAdd, !PhotoStore.debugDropped {
            PhotoStore.debugDropped = true
            let things = [UIColor.systemOrange, .systemPurple].map { colour -> NSItemProvider in
                let data = UIGraphicsImageRenderer(size: CGSize(width: 800, height: 600)).image { c in
                    colour.setFill(); c.fill(CGRect(x: 0, y: 0, width: 800, height: 600))
                }.jpegData(compressionQuality: 0.9)!
                let p = NSItemProvider()
                p.registerDataRepresentation(forTypeIdentifier: UTType.jpeg.identifier, visibility: .all) { $0(data, nil); return nil }
                return p
            }
            _ = drop(things)
        }
        let order = PhotoStore.debugWantsOrder && canAdd && !PhotoStore.debugOrderOpened
        let adjust = PhotoStore.debugWantsAdjust && !PhotoStore.debugAdjustOpened
        guard order || adjust else { return }
        if mine.count < 2 { photos.debugSeed(owner, count: 4) }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 800_000_000)
            if order, !PhotoStore.debugOrderOpened, mine.count >= 2 {
                PhotoStore.debugOrderOpened = true
                ordering = true
            } else if adjust, !PhotoStore.debugAdjustOpened, let first = mine.first {
                PhotoStore.debugAdjustOpened = true
                PhotoStore.debugAdjustPending = true
                viewing = first
            }
        }
    }
    #endif
}

/*
 * 2.57: the picture behind one dropped thing. A picture comes as a file set aside (twelve big ones never stand in
 * memory together), or as its bytes; a file from the Finder as its address. Anything else, or nothing
 * within two minutes, is nil: the strip then says it was left out.
 */
enum PhotoDrop {
    /* One dropped thing: the first picture wins, once. What was tried is noted (PhotoCloud258.noteDrop). */
    private final class Round: @unchecked Sendable {
        private let lock = NSLock()
        private var over = false, open: Int, told: [String] = []
        private let id = UUID(), began = Date()
        private let out: AsyncStream<Data?>.Continuation
        init(_ out: AsyncStream<Data?>.Continuation, files: Int) { self.out = out; open = files }

        var isOver: Bool { lock.lock(); defer { lock.unlock() }; return over }
        func tell(_ words: String) {
            lock.lock()
            told.append(String(format: "%.1f s ", Date().timeIntervalSince(began)) + words)
            let lines = told, id = id, began = began
            lock.unlock()
            Task { @MainActor in PhotoCloud258.shared.noteDrop(id, began, lines) }
        }
        /* True for the last of the files that failed: only then the slower ways begin. */
        func fileFailed() -> Bool { lock.lock(); defer { lock.unlock() }; open -= 1; return open <= 0 && !over }
        func end(_ data: Data?, _ how: String) {
            lock.lock()
            let first = !over
            over = true
            lock.unlock()
            guard first else { return }
            tell("\(how): \(data?.count ?? 0) bytes")
            out.yield(data); out.finish()
        }
    }

    /* Photos and other apps offer a photo as one or more kinds of picture. */
    static func isPhoto(_ provider: NSItemProvider) -> Bool { !kinds(provider).isEmpty }
    private static func kinds(_ provider: NSItemProvider) -> [String] {
        provider.registeredTypeIdentifiers.filter { UTType($0)?.conforms(to: .image) == true }
    }

    static func start(_ provider: NSItemProvider) -> AsyncStream<Data?> {
        let kinds = kinds(provider)
        return AsyncStream { out in
            let round = Round(out, files: kinds.count)
            round.tell("offered " + provider.registeredTypeIdentifiers.joined(separator: ", "))
            func address() {
                // A film is never read: it can be gigabytes, and it is not a photo.
                guard !provider.hasItemConformingToTypeIdentifier(UTType.movie.identifier) else { return round.end(nil, "film") }
                guard provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) else { return round.end(nil, "no way left") }
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    guard let url, url.isFileURL else { return round.end(nil, "no file") }
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    round.end(try? Data(contentsOf: url, options: .mappedIfSafe), "address")
                }
            }
            func bytes(_ n: Int) {
                guard n < kinds.count else { return address() }
                _ = provider.loadDataRepresentation(forTypeIdentifier: kinds[n]) { data, error in
                    if let data, isPicture(data) { return round.end(data, "bytes " + kinds[n]) }
                    round.tell("bytes " + kinds[n] + " failed" + code(error))
                    bytes(n + 1)
                }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 120) { round.end(nil, "two minutes over") }
            guard !kinds.isEmpty else { return address() }
            // 2.58.1: every kind that is offered is asked for here, inside the drop; later the other app may no longer hand it over.
            for kind in kinds {
                _ = provider.loadFileRepresentation(forTypeIdentifier: kind) { file, error in
                    guard !round.isOver else { return }
                    let aside = FileManager.default.temporaryDirectory.appendingPathComponent("drop-" + UUID().uuidString)
                    if let file, (try? FileManager.default.copyItem(at: file, to: aside)) != nil {
                        let data = try? Data(contentsOf: aside, options: .alwaysMapped)
                        try? FileManager.default.removeItem(at: aside)   // the mapped bytes stay readable
                        if let data, isPicture(data) { return round.end(data, "file " + kind) }
                    }
                    round.tell("file " + kind + " failed" + code(error))
                    if round.fileFailed() { bytes(0) }
                }
            }
        }
    }

    /* Something that opens as a picture. (A file cut off on the way can still pass.) */
    private static func isPicture(_ data: Data) -> Bool {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetCount(source) > 0 else { return false }
        return CGImageSourceGetStatusAtIndex(source, CGImageSourceGetPrimaryImageIndex(source)) == .statusComplete
    }

    /* The kind and number of a fault, and of the one behind it: never a name or a path. */
    private static func code(_ error: Error?) -> String {
        guard let e = error as NSError? else { return "" }
        let under = (e.userInfo[NSUnderlyingErrorKey] as? NSError).map { ", \($0.domain) \($0.code)" } ?? ""
        return " (\(e.domain) \(e.code)\(under))"
    }
}

/* 2.53: both thumbnails follow the store, so a photo that was cropped or turned shows its new picture at once. */
struct Thumb: View {
    let id: String
    var body: some View {
        // 2.58: the photo fills its square and never reaches into its neighbour's.
        Color.clear
            .frame(height: 96)
            .frame(maxWidth: .infinity)
            .overlay { SmallPhoto258(id: id) }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(Rectangle())
    }
}

/* Pen-sized, for the corner of a row: a glance at what the day looked like. */
struct MicroThumb: View {
    static let side: CGFloat = 30
    let id: String
    var body: some View {
        Group {
            SmallPhoto258(id: id, edge: 120)
        }
        .frame(width: Self.side, height: Self.side)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .accessibilityHidden(true)
    }
}

/*
 * Full size, swipe between a session's pictures; Send, Adjust or Remove.
 * 2.53: the list is the live one — `all` says which photos were open, the
 * store says which of them are still there, in his order and as they look now.
 */
struct PhotoViewer: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var photos = PhotoStore.shared
    let photo: PhotoMeta
    let all: [PhotoMeta]
    @State private var current: String = ""
    @State private var confirmDelete = false
    @State private var adjusting: PhotoMeta?

    private var live: [PhotoMeta] {
        let open = Set(all.map(\.id)).union([photo.id])
        return photos.ordered(photos.index.filter { open.contains($0.id) })
    }

    var body: some View {
        let shown = live
        NavigationStack {
            TabView(selection: $current) {
                ForEach(shown) { p in
                    Group {
                        if let image = photos.image(p.id) {
                            Image(uiImage: image).resizable().scaledToFit()
                        } else {
                            Text("This picture could not be read.").foregroundStyle(.white)
                        }
                    }
                    // A new picture under the same name (cropped, turned, put back) is drawn afresh.
                    .id("\(p.id)-\(p.bytes)-\(p.width)x\(p.height)")
                    .tag(p.id)
                }
            }
            .tabViewStyle(.page)
            .background(Color.black.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .keyboardShortcut(.cancelAction)   // Escape on the Mac
                        .accessibilityIdentifier("photo-viewer-close")
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    let image = photos.image(current)
                    if let image {
                        ShareLink(item: Image(uiImage: image), preview: SharePreview("Session photo", image: Image(uiImage: image))) {
                            HStack(spacing: 4) { Glyph(name: "icon-share", size: 20); Text("Send").font(.caption.weight(.semibold)) }
                        }
                    }
                    Button("Adjust") { adjusting = shown.first { $0.id == current } }
                        .disabled(image == nil)
                        .accessibilityIdentifier("photo-adjust")
                    Button(role: .destructive) { confirmDelete = true } label: { Text("Remove") }
                        .accessibilityIdentifier("photo-remove")
                }
            }
            .confirmationDialog("Remove this photo? " + PhotoCloud258.shared.removeWords, isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Remove", role: .destructive) {
                    // The one that stood after it is shown next (or the last one), not always the first.
                    let at = shown.firstIndex { $0.id == current } ?? 0
                    photos.remove(current)
                    let left = live
                    if left.isEmpty {
                        dismiss()
                    } else {
                        current = left[min(at, left.count - 1)].id
                    }
                }
                Button("Keep it", role: .cancel) {}
            }
            .onAppear {
                // Only the first time: coming back from Adjust must not jump to the photo it was opened on.
                if current.isEmpty { current = photo.id }
                #if DEBUG
                if PhotoStore.debugAdjustPending {
                    PhotoStore.debugAdjustPending = false
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 800_000_000)
                        adjusting = photo
                    }
                }
                #endif
            }
            .fullScreenCover(item: $adjusting) { p in
                PhotoAdjustPage(photo: p)
            }
        }
        .preferredColorScheme(.dark)
    }
}

struct CameraPicker: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    let onImage: (Data?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            let image = info[.originalImage] as? UIImage
            parent.onImage(image?.jpegData(compressionQuality: 0.95))
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.onImage(nil)
            parent.dismiss()
        }
    }
}

/* A small camera and a count on a card, when a session or extra has pictures. */
struct PhotoCountPill: View {
    @ObservedObject private var photos = PhotoStore.shared
    let owner: PhotoOwner
    var body: some View {
        let count = photos.count(for: owner)
        if count > 0 {
            HStack(spacing: 4) {
                Glyph(name: "icon-camera", size: 14)
                Text("\(count)")
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.secondary)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(Capsule().fill(Theme.surface2))
        }
    }
}

/* An extra opened on its own: what it was, and its photographs. */
struct ExtraDetailView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let extra: ExtraSummary
    @State private var adjusting = false
    @State private var corrected = false
    /* The number just tapped under "How hard was it?": this screen holds the old reading of the extra. */
    @State private var effortGiven: Int?

    private var asksHowHard: Bool {
        store.canLog && effortGiven == nil && extra.effort.trimmingCharacters(in: .whitespaces).isEmpty
            && extra.activity != "breathing" && extra.activity != "meditation"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    /*
                     * The pen lives inside the card now, a round one in the
                     * bottom corner under the tick — it used to float beneath
                     * the card, which looked like an afterthought (2026-09-30).
                     */
                    ExtraCard(extra: extra, adjust: store.canLog ? { adjusting = true } : nil)
                    if asksHowHard {
                        HowHardCard { n in
                            store.setEffort(extra: extra, n)
                            effortGiven = n
                        }
                    } else if let effortGiven {
                        Text("Effort \(effortGiven) / 10 saved")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.today)
                            .accessibilityIdentifier("extra-effort-saved")
                    }
                    PhotoStrip(owner: PhotoOwner(extra: extra), canAdd: true)
                }
                .padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Extra workout")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
            /*
             * Once it is corrected this screen is holding the old reading of
             * it, so it steps aside and the list behind shows the new one —
             * after the form has closed, rather than pulling it down mid-flight.
             */
            .sheet(isPresented: $adjusting, onDismiss: { if corrected { dismiss() } }) {
                ExtraFormView(day: extra.dayKey, editing: extra, onSaved: { corrected = true })
                    .environmentObject(store)
            }
        }
    }
}

/* Settings → Photos: how many, how big, save them out, bring the web app's in, delete. */
struct PhotoSettings: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var photos = PhotoStore.shared
    @ObservedObject private var cloud = PhotoCloud258.shared
    @State private var seeing = false
    @State private var importing = false
    @State private var exportURL: URL?
    @State private var confirmDeleteAll = false
    @State private var note: String?

    private var owners: [PhotoOwner] { store.displayed.map(PhotoOwner.init) + store.allExtras.map { PhotoOwner(extra: $0) } + RaceResults253.owners(store) + [.draft] }

    var body: some View {
        let orphans = photos.orphans(owners: owners).count
        let mb = Double(photos.totalBytes) / 1_048_576
        SettingsRow(title: "\(photos.index.count) photo\(photos.index.count == 1 ? "" : "s") · \(String(format: "%.1f", mb)) MB",
                    sub: cloud.words
                        + (orphans > 0 ? " \(orphans) belong to a session that has since changed — still here, still exported." : ""))
            .accessibilityIdentifier("photos-count")
        HStack(spacing: 8) {
            Button("See all") { seeing = true }
                .settingsButton(tint: Theme.today)
                .disabled(photos.index.isEmpty)
                .accessibilityIdentifier("photos-see-all")
            Button("Save all") {
                let url = FileManager.default.temporaryDirectory
                    .appendingPathComponent("workout-photos-\(PlanView.todayKey()).zip")
                try? photos.exportZip().write(to: url)
                exportURL = url
            }
            .settingsButton(tint: Theme.today)
            .disabled(photos.index.isEmpty)
            Button("Bring in a zip") { importing = true }
                .settingsButton(tint: Theme.today)
            if !photos.index.isEmpty {
                Button("Remove all") { confirmDeleteAll = true }
                    .settingsButton(tint: Theme.danger)
                    .accessibilityIdentifier("photos-delete-all")
            }
            Spacer(minLength: 0)
        }
        if let note { Text(note).font(.footnote).foregroundStyle(Theme.secondary) }
        Text("Save all writes every picture into one zip you can keep in Files. Bring in a zip takes one back, each picture to its session by the day and sport in its name.")
            .font(.caption).foregroundStyle(Theme.secondary)
            .fileImporter(isPresented: $importing, allowedContentTypes: [.zip], allowsMultipleSelection: false) { result in
                guard case .success(let urls) = result, let url = urls.first else { return }
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                do {
                    let data = try Data(contentsOf: url)
                    let r = try photos.importZip(data, plan: store.displayed, extras: store.allExtras)
                    note = "\(r.imported) photo\(r.imported == 1 ? "" : "s") brought in" + (r.unplaced > 0 ? ", \(r.unplaced) without a matching session (kept, counted, exported)." : ".")
                } catch {
                    note = "That zip could not be read: \(error.localizedDescription)"
                }
            }
            .sheet(isPresented: $seeing) { PhotosPage258().environmentObject(store) }
            .sheet(item: $exportURL) { url in ShareSheet(items: [url]) }
            .confirmationDialog(cloud.met ? "Remove every photo from all your devices?" : "Remove every photo? They are the only copies.", isPresented: $confirmDeleteAll, titleVisibility: .visible) {
                Button("Remove all \(photos.everywhere)", role: .destructive) { photos.removeAll() }
                Button("Keep them", role: .cancel) {}
            }
    }
}

extension URL: Identifiable { public var id: String { absoluteString } }

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
