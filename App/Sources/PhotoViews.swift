import SwiftUI
import PhotosUI
import UIKit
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
    /* Adding belongs to the pen: at rest a screen shows the pictures it has
       and nothing to press (his ask, 2026-09-30). */
    var canAdd = false
    /* Told when one is added, so a form knows the screen was not idle. */
    var onAdded: (() -> Void)?
    @State private var picked: [PhotosPickerItem] = []
    @State private var showCamera = false
    @State private var choosing = false
    @State private var viewing: PhotoMeta?
    @State private var ordering = false
    /* One plain line when a photo could not be read or kept. */
    @State private var problem: String?

    /* 2.53: as many as he may choose in one go (6 before). */
    static let mostAtOnce = 12

    private var mine: [PhotoMeta] { photos.photos(for: owner) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !mine.isEmpty || canAdd {
                SectionHeading(text: mine.isEmpty ? "Photos" : "Photos · \(mine.count)")
            }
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
                let two = mine.count >= 2
                HStack(spacing: 8) {
                    // One button, not two: the camera is a choice inside it rather
                    // than a button of its own (his ask, 2026-09-30).
                    Menu {
                        if UIImagePickerController.isSourceTypeAvailable(.camera) {
                            Button { showCamera = true } label: {
                                Label { Text("Take a photo") } icon: { Glyph(name: "icon-camera", size: 18) }
                            }
                        }
                        Button { choosing = true } label: {
                            Label { Text("Choose from my photos") } icon: { Glyph(name: "icon-plus", size: 18) }
                        }
                    } label: {
                        Label { Text("Add photo") } icon: { Glyph(name: "icon-plus", size: 18) }
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: two ? .infinity : nil)
                    }
                    .buttonStyle(.bordered).controlSize(.small).tint(Theme.today)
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
                if let problem {
                    Text(problem)
                        .font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("photo-add-problem")
                }
                Text("Kept as soon as you add one, on this \(Device.word) only. Save them all in Settings › Photos.")
                    .font(.caption).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onChange(of: picked) { _, items in
            guard !items.isEmpty else { return }
            problem = nil
            Task {
                // One after the other, so they are kept in the order he chose them.
                var leftOut = 0
                for item in items {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       UIImage(data: data) != nil, photos.add(data, to: owner) != nil {
                        onAdded?()
                    } else {
                        leftOut += 1
                    }
                }
                if leftOut > 0 { problem = Self.leftOutLine(leftOut) }
                picked = []
            }
        }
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

    /* "1 photo could not be read and was left out." */
    static func leftOutLine(_ n: Int) -> String {
        n == 1 ? "1 photo could not be read and was left out." : "\(n) photos could not be read and were left out."
    }

    #if DEBUG
    /*
     * For a picture, with invented photos (four are made for this strip when it has too few):
     *   AMSWS_PHOTO_ORDER=1   a strip that can add opens the Photo order page
     *   AMSWS_PHOTO_ADJUST=1  the first strip that shows opens its first photo, and the viewer opens Adjust photo
     * A moment is waited first, so a page that is itself still opening is not in the way.
     */
    private func debugOpen() {
        let order = PhotoStore.debugWantsOrder && canAdd
        let adjust = PhotoStore.debugWantsAdjust && !PhotoStore.debugAdjustOpened
        guard order || adjust else { return }
        if mine.count < 2 { photos.debugSeed(owner, count: 4) }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 800_000_000)
            if order, mine.count >= 2 {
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

/* 2.53: both thumbnails follow the store, so a photo that was cropped or turned shows its new picture at once. */
struct Thumb: View {
    @ObservedObject private var photos = PhotoStore.shared
    let id: String
    var body: some View {
        Group {
            if let image = photos.image(id) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Theme.surface2
            }
        }
        .frame(height: 96)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/* Pen-sized, for the corner of a row: a glance at what the day looked like. */
struct MicroThumb: View {
    @ObservedObject private var photos = PhotoStore.shared
    let id: String
    var body: some View {
        Group {
            if let image = photos.image(id) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Theme.surface2
            }
        }
        .frame(width: 30, height: 30)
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
            .confirmationDialog("Remove this photo? It is the only copy.", isPresented: $confirmDelete, titleVisibility: .visible) {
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
    let count: Int
    var body: some View {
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
                    PhotoStrip(owner: PhotoOwner(extra: extra))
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
    @State private var importing = false
    @State private var exportURL: URL?
    @State private var confirmDeleteAll = false
    @State private var note: String?

    private var owners: [PhotoOwner] { store.displayed.map(PhotoOwner.init) + store.allExtras.map { PhotoOwner(extra: $0) } }

    var body: some View {
        let orphans = photos.orphans(owners: owners).count
        let mb = Double(photos.totalBytes) / 1_048_576
        SettingsRow(title: "\(photos.index.count) photo\(photos.index.count == 1 ? "" : "s") · \(String(format: "%.1f", mb)) MB",
                    sub: (Device.isPhone ? HereWords253.here("On this phone only, and in the iPhone's own backup.") : "On this device only.") + " Not in iCloud, not in Dropbox."
                        + (orphans > 0 ? " \(orphans) belong to a session that has since changed — still here, still exported." : ""))
            .accessibilityIdentifier("photos-count")
        HStack(spacing: 8) {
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
            .sheet(item: $exportURL) { url in ShareSheet(items: [url]) }
            .confirmationDialog("Remove every photo? They are the only copies.", isPresented: $confirmDeleteAll, titleVisibility: .visible) {
                Button("Remove all \(photos.index.count)", role: .destructive) { photos.removeAll() }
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
