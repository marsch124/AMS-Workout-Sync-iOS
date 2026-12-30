import SwiftUI
import PhotosUI
import UIKit
import WorkoutCore

/*
 * A shoe's or bike's own page (2.29, his pick 3): the big photo, its data,
 * six numbers and its kilometres per month. The list keeps a slim card per
 * item; a tap opens this.
 */

/* The photo, a key of its own on the shelf so a change of name never rewrites it; it travels with the shelf through iCloud. */
struct GearPhoto: Codable, Equatable {
    var jpeg: Data

    static func key(_ id: String) -> String { "gearphoto/" + id }

    /* The shelf takes 64 KB as text, and a photo grows by a third on the way there. */
    static let mostBytes = 44_000

    /* 900 on the long edge; smaller and lighter until it fits (2.64: before, most photos were too heavy and were refused). */
    static func make(_ data: Data) -> GearPhoto? {
        guard let image = UIImage(data: data) else { return nil }
        for edge in [900, 720, 560, 420, 300] as [CGFloat] {
            for quality in [0.7, 0.5, 0.35] as [CGFloat] {
                if let made = drawn(image, edge: edge, quality: quality), made.count <= mostBytes { return GearPhoto(jpeg: made) }
            }
        }
        return nil
    }

    private static func drawn(_ image: UIImage, edge: CGFloat, quality: CGFloat) -> Data? {
        guard image.size.width > 0, image.size.height > 0 else { return nil }
        let scale = min(1, edge / max(image.size.width, image.size.height))
        let size = CGSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat.default(); format.scale = 1
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        return small.jpegData(compressionQuality: quality)
    }
}

/* The photo, or the kind's mark on the page's grey-blue when there is none. */
struct GearPhotoView: View {
    @ObservedObject private var shelf = ShelfStore.shared
    let item: GearItem
    var round = false
    var height: CGFloat = 48

    var body: some View {
        let photo = shelf.value(GearPhoto.self, for: GearPhoto.key(item.id)).flatMap { UIImage(data: $0.jpeg) }
        ZStack {
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill()
            } else {
                LinearGradient(colors: [GearLook.tile, GearLook.fill.opacity(0.35)], startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: item.kind == .bike ? "bicycle" : item.kind == .shoes ? "figure.run" : "bag")
                    .font(.system(size: height * 0.38, weight: .regular)).foregroundStyle(GearLook.ink)
            }
        }
        .frame(width: round ? height : nil, height: height)
        .frame(maxWidth: round ? nil : .infinity)
        .clipShape(RoundedRectangle(cornerRadius: round ? height / 2 : 12, style: .continuous))
        .accessibilityHidden(true)
    }
}

struct GearDetailPage: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared
    let id: String
    @State private var editing: GearItem?

    private var all: [GearItem] { shelf.keys(prefix: "gear/").compactMap { shelf.value(GearItem.self, for: $0) } }
    private func km(_ v: Double) -> String { PlanNumbers.figure(v) }
    private func km1(_ v: Double) -> String { String(format: "%.1f", v) }

    var body: some View {
        let items = all
        let sessions = store.gearCounted
        ScrollView {
            if let item = items.first(where: { $0.id == id }) {
                page(item, items, sessions)
            } else {
                Text("This one was removed.").font(.subheadline).foregroundStyle(Theme.secondary).padding()
            }
        }
        .background(GearLook.ground.ignoresSafeArea())
        .navigationTitle(items.first(where: { $0.id == id })?.name ?? "Shoes and bikes")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { GearEditView(item: $0, all: items, sessions: sessions, today: store.today) }
        .tint(GearLook.fill)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gear-detail")
    }

    private func page(_ item: GearItem, _ items: [GearItem], _ sessions: [GearSession]) -> some View {
        let s = GearStats.make(item, sessions, today: store.today)
        let word = item.kind == .shoes ? "run" : "session"
        return VStack(alignment: .leading, spacing: 10) {
            GearPhotoView(item: item, height: 200)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.kind.word.uppercased()).font(.caption.weight(.bold)).tracking(0.6).foregroundStyle(GearLook.ink)
                Text(item.name).font(.title2.weight(.bold)).foregroundStyle(Theme.text)
                Text(item.retired ? "Retired" + (item.periods.last?.until.map { " " + Dates.short($0) } ?? "")
                     : item.inUse ? "In use since " + (item.since.map(Dates.short) ?? "") : "Not in use now")
                    .font(.footnote).foregroundStyle(Theme.secondary)
                if item.role != .any { Text("Used for " + item.role.word.lowercased()).font(.footnote).foregroundStyle(Theme.secondary) }
            }
            if item.retired {
                // 2.31, his pick 5: the whole life in one line.
                VStack(alignment: .leading, spacing: 2) {
                    Text("ITS LIFE").font(.caption.weight(.bold)).tracking(0.6).foregroundStyle(.white.opacity(0.85))
                    Text(s.lifeLine(item.kind)).font(.headline.monospacedDigit()).foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GearLook.fill))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("gear-life")
            }
            ForEach(GearNiggle.links(store.niggleSpots, items: [item]), id: \.place) { l in
                Text("\(l.place), ache or pain: first noted " + (l.days == 0 ? "the day it came into use." : l.days == 1 ? "1 day after it came into use." : "\(l.days) days after it came into use."))
                    .font(.footnote).foregroundStyle(Theme.secondary)
            }
            dataList(item, s)
            heading("Statistics")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                tile(km(s.totalKm) + " km", "total")
                tile("\(s.sessions)", word + "s")
                tile(s.perSession.map { km1($0) + " km" } ?? "–", "per " + word)
                tile(s.longest.map { km1($0) + " km" } ?? "–", "longest")
                tile(s.perWeek.map { km($0) + " km" } ?? "–", "per week")
                tile(s.lastDay.map { GearStats.ago($0, today: store.today) } ?? "–", "last " + word)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("gear-stats")
            if item.kind.sport != nil {
                heading("Km per month")
                months(s.months)
            }
            if let limit = item.limitKm { limitBar(s.totalKm, limit) }
            HStack(spacing: 16) {
                if item.kind != .other, !item.retired {
                    if item.inUse {
                        button("Put aside", "gear-detail-aside") { change(GearSet.putAside(item.id, on: store.today, in: items), items) }
                    } else {
                        button("Use from today", "gear-detail-use") { change(GearSet.using(item.id, from: store.today, in: items), items) }
                    }
                }
                button("Change", "gear-detail-edit") { editing = item }
            }
            .padding(.top, 2)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: 640).frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func dataList(_ item: GearItem, _ s: GearStats) -> some View {
        let bought = [item.boughtOn.map(Dates.short), item.price.map { km($0) + " kr" }].compactMap { $0 }.joined(separator: " \u{00B7} ")
        let rows: [(String, String)] = [
            ("Model", item.model), ("Bought", bought), ("Size", item.size),
            ("Cost per km", s.costPerKm.map { String(format: "%.2f kr", $0) } ?? ""), ("Note", item.note)
        ].filter { !$0.1.isEmpty }
        if rows.isEmpty {
            Text("Add a photo, the model, when you bought it and the price on Change.")
                .font(.footnote).foregroundStyle(Theme.secondary)
        } else {
            heading("Data")
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                ForEach(rows, id: \.0) { k, v in
                    GridRow {
                        Text(k).font(.subheadline).foregroundStyle(Theme.secondary)
                        Text(v).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                    }
                }
            }
        }
    }

    private func heading(_ t: String) -> some View {
        Text(t.uppercased()).font(.caption.weight(.bold)).tracking(0.6).foregroundStyle(GearLook.ink).padding(.top, 4)
    }

    private func tile(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.headline.monospacedDigit()).foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(.caption).foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8).padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(GearLook.tile))
    }

    private func months(_ m: [(String, Double)]) -> some View {
        let top = max(m.map(\.1).max() ?? 0, 1)
        return HStack(alignment: .bottom, spacing: 8) {
            ForEach(m, id: \.0) { key, v in
                VStack(spacing: 3) {
                    Text(v > 0 ? km(v) : "").font(.caption2.monospacedDigit()).foregroundStyle(Theme.text)
                    RoundedRectangle(cornerRadius: 3, style: .continuous).fill(GearLook.fill)
                        .frame(height: max(v > 0 ? 3 : 1, 60 * v / top))
                    Text(Self.monthName(key)).font(.caption2).foregroundStyle(Theme.secondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 96, alignment: .bottom)
    }

    static func monthName(_ ym: String) -> String {
        let n = Int(ym.suffix(2)) ?? 1
        return ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][max(0, min(11, n - 1))]
    }

    private func limitBar(_ now: Double, _ limit: Double) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().stroke(GearLook.ink.opacity(0.7), lineWidth: 1.2)
                    Capsule().fill(GearLook.fill).frame(width: max(8, geo.size.width * min(1, now / limit)))
                }
            }
            .frame(height: 8)
            Text(now > limit ? "Past the \(km(limit)) km you set." : "\(km(now)) of \(km(limit)) km")
                .font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
        }
        .padding(.top, 4)
    }

    private func button(_ t: String, _ id: String, _ action: @escaping () -> Void) -> some View {
        Button(t, action: action).font(.subheadline.weight(.semibold)).buttonStyle(.plain)
            .foregroundStyle(GearLook.ink).frame(minHeight: 32).accessibilityIdentifier(id)
    }

    private func change(_ new: [GearItem], _ old: [GearItem]) {
        let before = Dictionary(uniqueKeysWithValues: old.map { ($0.id, $0) })
        for i in new where before[i.id] != i { shelf.set(i, for: "gear/" + i.id) }
    }
}

/* The photo on Change: take one, pick one, or take it off. */
struct GearPhotoField: View {
    @Binding var photo: GearPhoto?
    @State private var picked: PhotosPickerItem?
    @State private var choosing = false
    @State private var camera = false

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                if let p = photo, let image = UIImage(data: p.jpeg) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    GearLook.tile
                    Image(systemName: "photo").foregroundStyle(GearLook.ink)
                }
            }
            .frame(width: 64, height: 64)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            Menu {
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button { camera = true } label: { Label("Take one now", systemImage: "camera") }
                }
                Button { choosing = true } label: { Label("From my photos", systemImage: "photo.on.rectangle") }
                if photo != nil {
                    Button(role: .destructive) { photo = nil } label: { Label("Remove photo", systemImage: "xmark") }
                }
            } label: {
                Text(photo == nil ? "Add photo" : "Change photo").font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.bordered).controlSize(.small)
            .accessibilityIdentifier("gear-photo")
        }
        .photosPicker(isPresented: $choosing, selection: $picked, matching: .images)
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let p = GearPhoto.make(data) {
                    await MainActor.run { photo = p }
                }
                await MainActor.run { picked = nil }
            }
        }
        .fullScreenCover(isPresented: $camera) {
            CameraPicker { data in if let data, let p = GearPhoto.make(data) { photo = p } }.ignoresSafeArea()
        }
    }
}
