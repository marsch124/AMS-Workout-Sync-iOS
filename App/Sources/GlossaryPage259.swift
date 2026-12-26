import SwiftUI
import WorkoutCore

/*
 * 2.59 (his pick, 26 Dec 2026): Tri Glossary lives in this app now. One page: a search field, a row of
 * categories (each its own colour, with its number of terms), and the terms A to Z with their plain
 * explanation right in the list. Hold a term (Mac: right-click) to copy it. Nothing is changed here, so the page has no Cancel or Save.
 * DEBUG: AMSWS_GLOSSARY=1 opens it; AMSWS_GLOSSARY=<words> opens it with those words searched.
 */
struct GlossaryPage: View {
    @State private var search: String = {
        #if DEBUG
        if let w = ProcessInfo.processInfo.environment["AMSWS_GLOSSARY"], w != "1" { return w }
        #endif
        return ""
    }()
    @State private var category: String?
    @FocusState private var searching: Bool

    var body: some View {
        let shown = Glossary.find(search, category: category)
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: 0) {
            Color.clear.frame(height: 0).id("glossary-top")
            LazyVStack(alignment: .leading, spacing: 8, pinnedViews: [.sectionHeaders]) {
                Section {
                    Text(Glossary.countWords(shown: shown.count, of: Glossary.terms.count))
                        .font(.footnote).foregroundStyle(Theme.secondary)
                        .accessibilityIdentifier("glossary-count")
                    if shown.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(category == nil ? "Try another word." : "Nothing in \(category!). Try all categories.")
                                .font(.callout).foregroundStyle(Theme.text)
                            if category != nil {
                                Button("Search all categories") { category = nil }
                                    .settingsButton(tint: Theme.plan, filled: true)
                                    .accessibilityIdentifier("glossary-all-again")
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
                    }
                    ForEach(shown) { t in GlossaryRow(term: t) }
                } header: {
                    VStack(alignment: .leading, spacing: 8) {
                        field
                        chips
                    }
                    .padding(.vertical, 6)
                    .background(Theme.bg)
                }
            }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
            .readableWidth(680)
        }
        .scrollDismissesKeyboard(.immediately)
        // A new search or category starts at the top, where the best hits and the count are.
        .onChange(of: search) { _, _ in proxy.scrollTo("glossary-top", anchor: .top) }
        .onChange(of: category) { _, _ in proxy.scrollTo("glossary-top", anchor: .top) }
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("Glossary")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("glossary-page")
    }

    private var field: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Theme.secondary)
            TextField("Search \(Glossary.terms.count) terms", text: $search)
                .textFieldStyle(.plain)
                .focused($searching)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .accessibilityIdentifier("glossary-search")
            if !search.isEmpty {
                Button("Clear") { search = "" }.settingsButton(tint: Theme.plan)
                    .accessibilityIdentifier("glossary-clear")
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(Theme.plan.opacity(searching ? 0.9 : 0.35), lineWidth: searching ? 2 : 1))
    }

    /* All, then the thirteen categories: a filled chip is the one shown. */
    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                chip("All", Glossary.terms.count, Theme.plan, on: category == nil) { category = nil }
                    .accessibilityIdentifier("glossary-chip-All")
                ForEach(Glossary.categories, id: \.self) { c in
                    chip(c, Glossary.count(in: c), GlossaryLook.colour(c), on: category == c) {
                        category = category == c ? nil : c
                    }
                    .accessibilityIdentifier("glossary-chip-\(c)")
                }
            }
        }
        .accessibilityIdentifier("glossary-chips")
    }

    private func chip(_ name: String, _ count: Int, _ colour: Color, on: Bool, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            HStack(spacing: 5) {
                Text(name).font(.subheadline.weight(.semibold))
                Text("\(count)").font(.footnote.monospacedDigit()).opacity(0.8)
            }
            .foregroundStyle(on ? GlossaryLook.onFill : colour)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Capsule().fill(on ? colour : colour.opacity(0.14)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(name), \(count) terms")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/* One term: its name in its category's colour, what it stands for, the explanation, the category. */
struct GlossaryRow: View {
    let term: GlossaryTerm
    @Environment(\.dynamicTypeSize) private var sizeCategory

    var body: some View {
        let colour = GlossaryLook.colour(term.category)
        VStack(alignment: .leading, spacing: 3) {
            let name = Text(term.term).font(.body.weight(.bold)).foregroundStyle(colour)
            let tag = Text(term.category).font(.caption.weight(.semibold)).foregroundStyle(colour)
                .padding(.horizontal, 7).padding(.vertical, 2)
                .background(Capsule().fill(colour.opacity(0.14)))
            // Side by side; at the largest text sizes the tag goes under the name.
            if sizeCategory.isAccessibilitySize {
                name; tag
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) { name; Spacer(minLength: 4); tag.fixedSize() }
            }
            if let full = term.full {
                Text(full).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
            }
            Text(term.def).font(.subheadline).foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            if let example = term.example {
                Text(example).font(.subheadline).italic().foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contextMenu {
            Button { UIPasteboard.general.string = term.copyText } label: { Label("Copy", systemImage: "doc.on.doc") }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("glossary-term-\(term.term)")
    }
}

/* A colour per category, readable by day and by night. No teal; red and coral stay for alarms. */
enum GlossaryLook {
    static let onFill = Color.dynamic(light: 0xffffff, dark: 0x0e141b)

    static func colour(_ category: String) -> Color {
        switch category {
        case "General": return Color.dynamic(light: 0x4A5968, dark: 0x94A3B8)
        case "Racing": return Color.dynamic(light: 0x8A5600, dark: 0xFBBF24)
        case "Swim": return Color.dynamic(light: 0x1B55C2, dark: 0x6FA0FF)
        case "Bike": return Color.dynamic(light: 0x666600, dark: 0xFFD60A)
        case "Run": return Color.dynamic(light: 0x2F6B17, dark: 0x85CE6C)
        case "Training": return Color.dynamic(light: 0x4338CA, dark: 0x9BA2FB)
        case "Physiology": return Color.dynamic(light: 0xB01A63, dark: 0xF472B6)
        case "Gear": return Color.dynamic(light: 0x7A4E33, dark: 0xC79A7A)
        case "Nutrition": return Color.dynamic(light: 0x426000, dark: 0xB5E04A)
        case "Strength": return Color.dynamic(light: 0x8F3C04, dark: 0xFF9A3D)
        case "Workout": return Color.dynamic(light: 0x6A2BD6, dark: 0xC084FC)
        case "Ultra": return Color.dynamic(light: 0x8E379B, dark: 0xE29AF0)
        case "Longevity": return Color.dynamic(light: 0x226647, dark: 0x6EDBA8)
        default: return Theme.secondary
        }
    }
}
