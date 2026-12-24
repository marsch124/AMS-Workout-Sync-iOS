import SwiftUI
import UIKit
import WorkoutCore

/*
 * 2.53 — "Photo order": a session's photos, put in order by dragging.
 *
 * Opened by "Change order" on a photo strip that can add (two photos or
 * more). Each row is a number, the photo, and at the right its handle. The
 * drag is our own — a handle and a DragGesture, the way the race page's lists
 * are dragged (RaceEditViews) — because a list's own onMove does nothing on
 * the Mac. Only the handle drags, so the page still scrolls. While a handle
 * is dragged the row follows it and the row under it is tinted; letting go
 * puts the dragged photo in that row's place (PhotoRules253.moved, tested).
 *
 * Nothing is kept until Save; Save writes the order once (PhotoStore.setOrder).
 * The first photo is the one the cards show.
 */
private struct PhotoOrderFrames: PreferenceKey {
    static var defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

@MainActor
struct PhotoOrderPage: View {
    let owner: PhotoOwner
    @ObservedObject private var photos = PhotoStore.shared
    @Environment(\.dismiss) private var dismiss

    /* The order on this page; the store is not touched until Save. */
    @State private var ids: [String] = []
    /* Small pictures, made once: a row is drawn again at every step of a drag. */
    @State private var small: [String: UIImage] = [:]
    @State private var dragging: String?
    @State private var offset: CGFloat = 0
    @State private var target: String?
    @State private var frames: [String: CGRect] = [:]
    @State private var notSaved = false

    private static let space = "photo-order-rows"

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Drag a photo by its handle to change the order.")
                        .font(.subheadline).foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("The first photo is the one the cards show.")
                        .font(.footnote).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    rows
                    if notSaved {
                        Text("The order could not be saved. Nothing was changed.")
                            .font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("photo-order-problem")
                    }
                }
                .padding(14)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("photo-order-page")
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Photo order")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .keyboardShortcut(.cancelAction)   // Escape on the Mac
                        .accessibilityIdentifier("photo-order-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .accessibilityIdentifier("photo-order-save")
                }
            }
        }
        .tint(Theme.today)
        // Left by Cancel or Save only: a pull down must not throw a new order away.
        .interactiveDismissDisabled()
        .onAppear { load() }
    }

    private var rows: some View {
        VStack(spacing: 6) {
            ForEach(Array(ids.enumerated()), id: \.element) { n, id in
                row(n, id)
            }
        }
        .coordinateSpace(name: Self.space)
        .onPreferenceChange(PhotoOrderFrames.self) { frames = $0 }
    }

    private func row(_ n: Int, _ id: String) -> some View {
        HStack(spacing: 10) {
            Text("\(n + 1)")
                .font(.headline).monospacedDigit().foregroundStyle(Theme.text)
                .frame(minWidth: 24)
            Group {
                if let image = small[id] {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Theme.surface2
                }
            }
            .frame(width: 56, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .accessibilityHidden(true)
            Spacer(minLength: 0)
            // The three-line handle of the race page: the same mark, the same meaning (drag to move).
            DragHandle()
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
                .gesture(drag(id))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Move photo \(n + 1) of \(ids.count)")
                .accessibilityAction(named: Text("Move up")) { ids = PhotoRules253.moved(ids, from: n, to: n - 1) }
                .accessibilityAction(named: Text("Move down")) { ids = PhotoRules253.moved(ids, from: n, to: n + 1) }
                .accessibilityIdentifier("photo-order-handle-\(n + 1)")
        }
        .padding(.leading, 10).padding(.trailing, 4).padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(target == id && dragging != id ? Theme.today.opacity(0.35) : Theme.surface))
        .background(GeometryReader { g in
            Color.clear.preference(key: PhotoOrderFrames.self, value: [id: g.frame(in: .named(Self.space))])
        })
        .offset(y: dragging == id ? offset : 0)
        .zIndex(dragging == id ? 1 : 0)
        .shadow(color: dragging == id ? .black.opacity(0.2) : .clear, radius: 5)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("photo-order-row-\(n + 1)")
    }

    private func drag(_ id: String) -> some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .named(Self.space))
            .onChanged { v in
                dragging = id
                offset = v.translation.height
                target = ids.first { other in
                    other != id && (frames[other].map { v.location.y >= $0.minY && v.location.y <= $0.maxY } ?? false)
                }
            }
            .onEnded { _ in
                if let t = target, let from = ids.firstIndex(of: id), let to = ids.firstIndex(of: t) {
                    withAnimation(.easeInOut(duration: 0.15)) { ids = PhotoRules253.moved(ids, from: from, to: to) }
                }
                dragging = nil
                target = nil
                offset = 0
            }
    }

    private func load() {
        guard ids.isEmpty else { return }
        let mine = photos.photos(for: owner)
        ids = mine.map(\.id)
        for photo in mine {
            if let image = photos.image(photo.id) { small[photo.id] = PhotoPicture253.small(image, shortEdge: 168) }
        }
    }

    private func save() {
        if photos.setOrder(ids) { dismiss() } else { notSaved = true }
    }
}
