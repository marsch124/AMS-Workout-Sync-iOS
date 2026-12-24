import SwiftUI
import UIKit
import WorkoutCore

/*
 * 2.53 — "Adjust photo": crop and turn, nothing else.
 *
 * Opened by "Adjust" in the photo viewer. The photo is fitted on a dark
 * ground with a crop frame over it: four corner handles (each 44 points to
 * grab) and the inside of the frame, which slides it. Turn left and Turn
 * right turn it a quarter each; turning puts the frame back round the whole
 * picture. Reset undoes what was done on this page.
 *
 * The frame is a share (0…1) of the turned picture and every step of it is a
 * tested rule (PhotoRules253): it cannot turn inside out, leave the picture
 * or get smaller than a tenth of it.
 *
 * Nothing is kept until Save. Save keeps the untouched picture beside the new
 * one first (PhotoStore.replace), so "Back to the original" can always put it
 * back; if the new one cannot be written the page stays open and says so.
 */

/* The drawing: the right way up, turned, cut out, small. Pixels in, pixels out (scale 1). */
@MainActor
enum PhotoPicture253 {
    private static func renderer(_ size: CGSize) -> UIGraphicsImageRenderer {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format)
    }

    /* Drawing through UIImage honours the EXIF orientation (as PhotoStore.shrink does), so the pixels are the picture as seen. */
    static func upright(_ image: UIImage) -> UIImage {
        let size = CGSize(width: max(1, (image.size.width * image.scale).rounded()),
                          height: max(1, (image.size.height * image.scale).rounded()))
        return renderer(size).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
    }

    /* An upright picture turned by quarter turns to the right (a negative number turns left). */
    static func turned(_ upright: UIImage, quarterTurns n: Int) -> UIImage {
        let turns = PhotoRules253.quarterTurns(n)
        guard turns != 0 else { return upright }
        let w = upright.size.width, h = upright.size.height
        let out = PhotoRules253.turnedSize(width: Int(w), height: Int(h), quarterTurns: turns)
        let size = CGSize(width: max(1, out.width), height: max(1, out.height))
        return renderer(size).image { ctx in
            // In this drawing space y runs down, so a positive angle turns to the right.
            ctx.cgContext.translateBy(x: size.width / 2, y: size.height / 2)
            ctx.cgContext.rotate(by: CGFloat(turns) * .pi / 2)
            upright.draw(in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
        }
    }

    /* What is inside the crop frame, as the JPEG the store keeps. Nil when it cannot be made. Takes a picture made by upright/turned. */
    static func cropped(_ picture: UIImage, _ crop: PhotoRules253.Box) -> (data: Data, width: Int, height: Int)? {
        guard let whole = picture.cgImage else { return nil }
        let p = PhotoRules253.pixelRect(crop: crop, width: whole.width, height: whole.height)
        guard p.width > 0, p.height > 0,
              let cut = whole.cropping(to: CGRect(x: p.x, y: p.y, width: p.width, height: p.height)),
              let jpeg = UIImage(cgImage: cut).jpegData(compressionQuality: PhotoStore.quality) else { return nil }
        return (jpeg, cut.width, cut.height)
    }

    /* A small copy for a row, its short edge this many pixels. */
    static func small(_ image: UIImage, shortEdge: CGFloat) -> UIImage {
        let w = image.size.width, h = image.size.height
        guard w > 0, h > 0 else { return image }
        let scale = min(1, shortEdge / min(w, h))
        let size = CGSize(width: max(1, (w * scale).rounded()), height: max(1, (h * scale).rounded()))
        return renderer(size).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
    }
}

@MainActor
struct PhotoAdjustPage: View {
    let photo: PhotoMeta
    @ObservedObject private var photos = PhotoStore.shared
    @Environment(\.dismiss) private var dismiss

    /* The picture the right way up, and as it is shown now (turned). */
    @State private var upright: UIImage?
    @State private var shown: UIImage?
    @State private var loaded = false
    /* Quarter turns to the right, 0…3. */
    @State private var turns = 0
    @State private var crop = PhotoRules253.Box.whole
    /* The frame as it was when a drag began: a drag is measured from there. */
    @State private var grabbed: PhotoRules253.Box?
    @State private var trouble: String?
    @State private var askOriginal = false

    private static let space = "photo-adjust-picture"
    /* Room round the picture, so a corner handle at its very edge can still be grabbed. */
    private static let edge: CGFloat = 24

    private var changed: Bool { turns != 0 || !PhotoRules253.isWhole(crop) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                if let shown {
                    GeometryReader { geo in picture(shown, in: geo.size) }
                    Text("Drag a corner to crop. Drag inside the frame to move it.")
                        .font(.footnote).foregroundStyle(Color.white.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        wideButton("Turn left", id: "photo-turn-left") { turn(-1) }
                        wideButton("Turn right", id: "photo-turn-right") { turn(1) }
                        wideButton("Reset", id: "photo-adjust-reset") { reset() }
                            .disabled(!changed)
                    }
                    if photos.hasOriginal(photo.id) {
                        wideButton("Back to the original", id: "photo-adjust-original") { askOriginal = true }
                            .confirmationDialog("Go back to the original photo? Your crop and turn are undone.",
                                                isPresented: $askOriginal, titleVisibility: .visible) {
                                Button("Back to the original") { backToOriginal() }
                                Button("Keep it", role: .cancel) {}
                            }
                    }
                } else if loaded {
                    Spacer(minLength: 0)
                    Text("This picture could not be read.").font(.body).foregroundStyle(Color.white)
                    Spacer(minLength: 0)
                }
                if let trouble {
                    Text(trouble)
                        .font(.footnote.weight(.semibold)).foregroundStyle(Color.white)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("photo-adjust-problem")
                }
            }
            .padding(.horizontal, 12).padding(.bottom, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("photo-adjust-page")
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("Adjust photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .keyboardShortcut(.cancelAction)   // Escape on the Mac
                        .accessibilityIdentifier("photo-adjust-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(shown == nil)
                        .accessibilityIdentifier("photo-adjust-save")
                }
            }
        }
        .tint(.white)   // the page is black by day and by night: white reads in both
        .preferredColorScheme(.dark)
        .onAppear { load() }
    }

    private func wideButton(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered).tint(.white)
        .accessibilityIdentifier(id)
    }

    // MARK: - the picture and its frame

    private func picture(_ image: UIImage, in size: CGSize) -> some View {
        let pad = Double(Self.edge)
        // Where the picture sits, and where the frame sits on it — all in the space named below.
        let box = PhotoRules253.fitted(width: Double(image.size.width), height: Double(image.size.height),
                                       inWidth: Double(size.width) - 2 * pad, inHeight: Double(size.height) - 2 * pad)
        let left = box.x + pad, top = box.y + pad
        let frame = CGRect(x: left, y: top, width: box.width, height: box.height)
        let cut = CGRect(x: left + crop.x * box.width, y: top + crop.y * box.height,
                         width: crop.width * box.width, height: crop.height * box.height)
        return ZStack {
            Image(uiImage: image).resizable()
                .frame(width: frame.width, height: frame.height)
                .position(x: frame.midX, y: frame.midY)
                .accessibilityHidden(true)
            // What Save would cut away, dimmed.
            Path { path in
                path.addRect(frame)
                path.addRect(cut)
            }
            .fill(Color.black.opacity(0.6), style: FillStyle(eoFill: true))
            .allowsHitTesting(false)
            Rectangle().strokeBorder(Color.white, lineWidth: 2)
                .frame(width: cut.width, height: cut.height)
                .position(x: cut.midX, y: cut.midY)
                .allowsHitTesting(false)
            // Inside the frame: slide it.
            Color.clear
                .frame(width: cut.width, height: cut.height)
                .contentShape(Rectangle())
                .gesture(slide(box))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Crop frame")
                .accessibilityIdentifier("photo-crop-frame")
                .position(x: cut.midX, y: cut.midY)
            // The four corners, each 44 points to grab.
            ForEach(PhotoRules253.Corner.allCases, id: \.self) { corner in
                Circle().fill(Color.white)
                    .frame(width: 20, height: 20)
                    .shadow(color: .black.opacity(0.5), radius: 2)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    .gesture(pull(corner, box))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Self.words(corner))
                    .accessibilityIdentifier(Self.identifier(corner))
                    .position(Self.point(corner, cut))
            }
        }
        .frame(width: size.width, height: size.height)
        .coordinateSpace(name: Self.space)
    }

    private static func point(_ corner: PhotoRules253.Corner, _ cut: CGRect) -> CGPoint {
        switch corner {
        case .topLeft: return CGPoint(x: cut.minX, y: cut.minY)
        case .topRight: return CGPoint(x: cut.maxX, y: cut.minY)
        case .bottomLeft: return CGPoint(x: cut.minX, y: cut.maxY)
        case .bottomRight: return CGPoint(x: cut.maxX, y: cut.maxY)
        }
    }

    private static func words(_ corner: PhotoRules253.Corner) -> String {
        switch corner {
        case .topLeft: return "Top left corner"
        case .topRight: return "Top right corner"
        case .bottomLeft: return "Bottom left corner"
        case .bottomRight: return "Bottom right corner"
        }
    }

    private static func identifier(_ corner: PhotoRules253.Corner) -> String {
        switch corner {
        case .topLeft: return "photo-crop-top-left"
        case .topRight: return "photo-crop-top-right"
        case .bottomLeft: return "photo-crop-bottom-left"
        case .bottomRight: return "photo-crop-bottom-right"
        }
    }

    /* A corner pulled: measured in the picture's own space (not the handle's, which moves with it). */
    private func pull(_ corner: PhotoRules253.Corner, _ box: PhotoRules253.Box) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
            .onChanged { v in
                guard box.width > 0, box.height > 0 else { return }
                let from = grabbed ?? crop
                grabbed = from
                crop = PhotoRules253.dragCorner(from, corner, dx: Double(v.translation.width) / box.width,
                                                dy: Double(v.translation.height) / box.height)
            }
            .onEnded { _ in grabbed = nil }
    }

    private func slide(_ box: PhotoRules253.Box) -> some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named(Self.space))
            .onChanged { v in
                guard box.width > 0, box.height > 0 else { return }
                let from = grabbed ?? crop
                grabbed = from
                crop = PhotoRules253.slid(from, dx: Double(v.translation.width) / box.width,
                                          dy: Double(v.translation.height) / box.height)
            }
            .onEnded { _ in grabbed = nil }
    }

    // MARK: - what the buttons do

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let image = photos.image(photo.id) else { return }
        let up = PhotoPicture253.upright(image)
        upright = up
        shown = up
    }

    /* A quarter turn; the frame goes back round the whole picture (simple, and nothing can end up outside it). */
    private func turn(_ by: Int) {
        guard let upright else { return }
        turns = PhotoRules253.quarterTurns(turns + by)
        shown = PhotoPicture253.turned(upright, quarterTurns: turns)
        crop = .whole
        grabbed = nil
        trouble = nil
    }

    private func reset() {
        turns = 0
        shown = upright
        crop = .whole
        grabbed = nil
        trouble = nil
    }

    private func save() {
        guard let shown else { return }
        // Nothing cropped, nothing turned: nothing to write, and no original to keep.
        guard changed else { dismiss(); return }
        guard let out = PhotoPicture253.cropped(shown, crop),
              photos.replace(id: photo.id, with: out.data, width: out.width, height: out.height) else {
            trouble = "The photo could not be saved. Nothing was changed."
            return
        }
        dismiss()
    }

    private func backToOriginal() {
        if photos.restoreOriginal(photo.id) {
            dismiss()
        } else {
            trouble = "The original could not be put back. Nothing was changed."
        }
    }
}
