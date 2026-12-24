import SwiftUI
import UIKit
import WorkoutCore

/*
 * 2.53 (E5), his words: "a specifically designed page for race results including
 * T1 and T2 and comments. Photos etc."
 *
 * One Race result page a race (the plan's race and every tune-up race, once its
 * day has come): the race's own red head with the big total time, the five parts
 * swim \u{00B7} T1 \u{00B7} bike \u{00B7} T2 \u{00B7} run as one bar and a row each, his place overall and in
 * his age group, the conditions, his comments and his photos. "Enter your result"
 * opens the page where he picks the times with wheels; Cancel and Save.
 *
 * The result lives on the shelf (`race/<day>/result253`), so every device shows
 * the same. A result saved by a newer version of the app is shown as far as it
 * reads and never written over. The photos use the photo parts as they are on a
 * session (`PhotoStrip`): they stay on the device they were added on, and the
 * strip says so. The rules and the words are in Core (`RaceResult253`).
 */
enum RaceResults253 {
    /* What the shelf holds for a race. */
    enum Kept: Equatable {
        case nothing
        case value(RaceResult253)
        /* Saved by a newer version: read as far as it goes, never changed here. */
        case newer(RaceResult253)
        /* There, but not readable here: left alone. */
        case unreadable

        var result: RaceResult253? {
            switch self {
            case .value(let r), .newer(let r): return r
            default: return nil
            }
        }
        var locked: Bool {
            switch self {
            case .newer, .unreadable: return true
            default: return false
            }
        }
    }

    @MainActor static func kept(_ day: String, shelf: ShelfStore) -> Kept {
        let key = RaceResult253.shelfKey(day)
        #if DEBUG
        // For a picture: an invented result is shown, never saved (AMSWS_RACE_RESULT=1 | edit | newer).
        if !shelf.has(key), let env = ProcessInfo.processInfo.environment["AMSWS_RACE_RESULT"] {
            if env == "1" || env == "edit" { return .value(inventedResult) }
            if env == "newer" { return .newer(inventedResult) }
        }
        #endif
        if let r = shelf.value(RaceResult253.self, for: key) { return r.isNewer ? .newer(r) : .value(r) }
        return shelf.has(key) ? .unreadable : .nothing
    }

    /* The races that can have a result: the plan's race and the tune-up races whose day has come, newest first. */
    @MainActor static func targets(_ store: Store) -> [RaceWeekTarget] {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_RACE_RESULT"] != nil { return [invented(today: store.today)] }
        #endif
        return RaceWeekTarget.past(store)
    }

    /* The row on Progress and the card on the Race page: the total when there is one. */
    @MainActor static func rowWords(_ race: RaceWeekTarget, shelf: ShelfStore) -> String {
        let date = Dates.short(race.day)
        switch kept(race.day, shelf: shelf) {
        case .value(let r), .newer(let r):
            if let t = r.shownTotal { return date + " \u{00B7} " + RaceResult253.words(t.seconds) }
            return date + " \u{00B7} " + (r.isEmpty ? "enter your result" : "no total time yet")
        case .unreadable: return date + " \u{00B7} saved by a newer version of the app"
        case .nothing: return date + " \u{00B7} enter your result"
        }
    }

    /* What the photos of a race result hang on. For the plan's own race this is the race session's day and sport, so its photos show here too. */
    static func owner(_ race: RaceWeekTarget) -> PhotoOwner {
        PhotoOwner(key: "race-result:" + race.day, disciplineId: "race", dayKey: race.day, title: race.title, sheet: "")
    }

    /* Every race result's photo owner: for Settings \u{203A} Photos, so a tune-up race's pictures are not counted as belonging to nothing (lead: lane `record` owns that count). */
    @MainActor static func owners(_ store: Store) -> [PhotoOwner] { RaceWeekTarget.past(store).map(owner) }

    static func invented(today: String) -> RaceWeekTarget {
        RaceWeekTarget(id: "invented-result", day: PlanView.addDays(today, -1), title: "Half-distance triathlon", size: .half, start: nil, isTuneUp: false)
    }

    #if DEBUG
    /* Invented for a picture: swim 38:05, T1 4:30, bike 3:02:10, T2 2:45, run 1:53:35; the official total 40 s more. */
    static var inventedResult: RaceResult253 {
        RaceResult253(total: 5 * 3600 + 41 * 60 + 45, swim: 38 * 60 + 5, t1: 270, bike: 3 * 3600 + 130, t2: 165, run: 3600 + 53 * 60 + 35,
                      placeOverall: 412, fieldOverall: 1280, placeAgeGroup: 18, fieldAgeGroup: 64, ageGroup: "M55\u{2013}59",
                      sky: "sun", wind: "breezy", airC: 24, waterC: 19,
                      comments: "Calm swim, found feet early.\nHeadwind on the way back; held the pulse.\nRun felt strong to 15 km.")
    }
    #endif
}

/* The colour of each part of the race in the bar and beside its row. */
private func legColour(_ leg: RaceLeg) -> Color {
    switch leg {
    case .swim: return Theme.sport("swim")
    case .bike: return Theme.sport("bike")
    case .run: return Theme.sport("run")
    case .t1, .t2: return Theme.secondary.opacity(0.55)
    }
}

/* The card on the Race page (under the countdown) for a race that is over. */
struct RaceResultCard253: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared
    let target: RaceWeekTarget
    @State private var open = false

    var body: some View {
        Button { open = true } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Race result").font(.headline).foregroundStyle(.white)
                    Text(target.title).font(.subheadline).foregroundStyle(.white.opacity(0.9))
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Text(RaceResults253.rowWords(target, shelf: shelf)).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.9))
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(RaceLook.fill))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("race-result-card-" + target.day)
        .sheet(isPresented: $open) { NavigationStack { RaceResultPage253(target: target) }.environmentObject(store) }
    }
}

// MARK: - the page

struct RaceResultPage253: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var shelf = ShelfStore.shared
    @ObservedObject private var photos = PhotoStore.shared
    @Environment(\.dismiss) private var dismiss
    let target: RaceWeekTarget
    @State private var editing = false

    var body: some View {
        let kept = RaceResults253.kept(target.day, shelf: shelf)
        let r = kept.result ?? RaceResult253()
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                head(r)
                if case .newer = kept {
                    note("This result was saved by a newer version of the app. Update the app on this \(Device.word) to change it.", id: "race-result-newer")
                }
                if kept == .unreadable {
                    note("This result was saved by a newer version of the app and cannot be shown here. Update the app on this \(Device.word). Nothing was changed.", id: "race-result-unreadable")
                }
                if r.isEmpty, !kept.locked {
                    Text("No result yet. Enter your times, your place and how the day was.")
                        .font(.body).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("race-result-empty")
                }
                if !r.bar.isEmpty { splits(r) }
                places(r)
                if let c = r.conditionsLine { block("Conditions", c, id: "race-result-conditions") }
                if !r.comments.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    block("Comments", r.comments, id: "race-result-comments")
                }
                if photos.count(for: RaceResults253.owner(target)) > 0 {
                    PhotoStrip(owner: RaceResults253.owner(target))
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
                }
                if !kept.locked {
                    Button { editing = true } label: {
                        Text(r.isEmpty ? "Enter your result" : "Change the result")
                            .font(.headline).foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.plan.deepHead))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("race-result-edit")
                    Text("Times, place, conditions, comments and photos. The same on all your devices; photos stay on the device they were added on.")
                        .font(.caption).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 12).padding(.bottom, 16).padding(.top, 6)
            .frame(maxWidth: 760).frame(maxWidth: .infinity)
        }
        .background(RaceLook.ground.ignoresSafeArea())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("race-result-page")
        .navigationTitle("Race result")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("race-result-done")
            }
        }
        .tint(Theme.plan)
        .sheet(isPresented: $editing) { RaceResultEdit253(target: target).environmentObject(store) }
        #if DEBUG
        .task {
            let env = ProcessInfo.processInfo.environment["AMSWS_RACE_RESULT"]
            if env == "edit" || env == "edit-empty" { editing = true }
        }
        #endif
    }

    private func head(_ r: RaceResult253) -> some View {
        var date = Dates.short(target.day)
        if let d = parseDayKey(target.day) { date += " " + String(utc.component(.year, from: d)) }
        return VStack(alignment: .leading, spacing: 3) {
            Text("RACE RESULT").font(.caption.weight(.bold)).tracking(0.8).foregroundStyle(.white.opacity(0.85))
            Text(target.title).font(.title2.weight(.bold)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
            Text(date).font(.subheadline).foregroundStyle(.white.opacity(0.9))
            if let t = r.shownTotal {
                Text(RaceResult253.words(t.seconds))
                    .font(.largeTitle.weight(.bold).monospacedDigit()).foregroundStyle(.white)
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .padding(.top, 4)
                    .accessibilityIdentifier("race-result-total")
                Text(t.kind == .entered ? "Your total time" : "Total time").font(.subheadline).foregroundStyle(.white.opacity(0.9))
            }
            if let n = r.totalNote {
                Text(n).font(.footnote).foregroundStyle(.white.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("race-result-total-note")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(RaceLook.fill))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("race-result-head")
    }

    private func heading(_ text: String) -> some View {
        Text(text.uppercased()).font(.caption.weight(.bold)).tracking(0.6).foregroundStyle(RaceLook.ink)
            .accessibilityAddTraits(.isHeader)
    }

    /* The five parts as one bar, then a row each (a part he did not enter says so in grey). */
    private func splits(_ r: RaceResult253) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            heading("The five parts")
            GeometryReader { geo in
                let gaps = CGFloat(max(0, r.bar.count - 1)) * 2
                HStack(spacing: 2) {
                    ForEach(r.bar, id: \.leg) { part in
                        RoundedRectangle(cornerRadius: 3, style: .continuous).fill(legColour(part.leg))
                            .frame(width: max(3, (geo.size.width - gaps) * CGFloat(part.share)))
                    }
                }
            }
            .frame(height: 18)
            .accessibilityHidden(true)
            VStack(spacing: 5) {
                ForEach(RaceLeg.allCases, id: \.self) { leg in
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous).fill(legColour(leg)).frame(width: 14, height: 10)
                        Text(leg.word).font(.body.weight(.semibold)).foregroundStyle(Theme.text)
                        Spacer(minLength: 8)
                        if let s = r.seconds(leg) {
                            Text(RaceResult253.words(s)).font(.body.weight(.bold).monospacedDigit()).foregroundStyle(Theme.text)
                        } else {
                            Text("not entered").font(.subheadline).foregroundStyle(Theme.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("race-result-leg-" + leg.rawValue)
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("race-result-splits")
    }

    @ViewBuilder private func places(_ r: RaceResult253) -> some View {
        let overall = RaceResult253.placeWords(r.placeOverall, of: r.fieldOverall)
        let group = RaceResult253.placeWords(r.placeAgeGroup, of: r.fieldAgeGroup)
        let groupName = r.ageGroup.trimmingCharacters(in: .whitespaces)
        if overall != nil || group != nil {
            HStack(alignment: .top, spacing: 8) {
                if let overall { tile("Place overall", overall, id: "race-result-place-overall") }
                if let group { tile(groupName.isEmpty ? "Place in age group" : "Place in " + groupName, group, id: "race-result-place-group") }
            }
        }
    }

    private func tile(_ name: String, _ value: String, id: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            heading(name)
            Text(value).font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(Theme.text)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(RaceLook.tile))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }

    private func block(_ name: String, _ text: String, id: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            heading(name)
            Text(text).font(.body).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }

    private func note(_ text: String, id: String) -> some View {
        Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(RaceLook.tile))
            .accessibilityIdentifier(id)
    }
}

// MARK: - entering it

/* Which time's wheels are open. */
private enum TimeRow: Hashable {
    case total
    case leg(RaceLeg)

    var word: String {
        switch self {
        case .total: return "Total time"
        case .leg(let l): return l.isChangeOver ? l.word + " (if you have it)" : l.word
        }
    }
    var id: String {
        switch self {
        case .total: return "total"
        case .leg(let l): return l.rawValue
        }
    }
    static let all: [TimeRow] = [.total] + RaceLeg.allCases.map(TimeRow.leg)
}

struct RaceResultEdit253: View {
    @ObservedObject private var shelf = ShelfStore.shared
    @Environment(\.dismiss) private var dismiss
    let target: RaceWeekTarget

    /* The result as it was when the page opened, and as he has it now. */
    @State private var opened = RaceResult253()
    @State private var draft = RaceResult253()
    @State private var loaded = false
    @State private var fromWatch = false
    @State private var openRow: TimeRow?
    /* The place boxes, as typed (figures only). */
    @State private var place = ["", "", "", ""]
    @State private var openedPlace = ["", "", "", ""]
    @State private var notSaved: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if fromWatch {
                        Text("Filled in from your watch. Change what is not right.")
                            .font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                            .accessibilityIdentifier("race-result-from-watch")
                    }
                    if let notSaved {
                        Text(notSaved).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.danger)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("race-result-not-saved")
                    }
                    times
                    places
                    conditions
                    comments
                    PhotoStrip(owner: RaceResults253.owner(target), canAdd: true)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
                }
                .padding(14).frame(maxWidth: 640).frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(RaceLook.ground.ignoresSafeArea())
            .navigationTitle("Your result")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("race-result-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.fontWeight(.semibold).accessibilityIdentifier("race-result-save")
                }
            }
        }
        .tint(Theme.plan)
        .interactiveDismissDisabled(draft != opened || place != openedPlace)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("race-result-edit-page")
        .onAppear(perform: load)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        let kept = RaceResults253.kept(target.day, shelf: shelf).result ?? RaceResult253()
        opened = kept
        draft = kept
        // The watch's own times as a first filling, when Garmin held the race and nothing is entered yet.
        if kept.isEmpty, let report = shelf.value(RaceReport.self, for: RaceWeekKeys.report(target.day)),
           let filled = RaceResult253.from(report: report) {
            draft = filled
            fromWatch = true
        }
        place = [draft.placeOverall, draft.fieldOverall, draft.placeAgeGroup, draft.fieldAgeGroup].map { $0.map(String.init) ?? "" }
        openedPlace = place
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_RACE_RESULT_WHEEL"] != nil { openRow = .leg(.bike) }
        #endif
    }

    private func save() {
        var edited = draft
        func figure(_ i: Int) -> Int? { Int(place[i]).flatMap { $0 > 0 ? $0 : nil } }
        edited.placeOverall = figure(0); edited.fieldOverall = figure(1)
        edited.placeAgeGroup = figure(2); edited.fieldAgeGroup = figure(3)
        edited.ageGroup = edited.ageGroup.trimmingCharacters(in: .whitespaces)
        let key = RaceResult253.shelfKey(target.day)
        let now = RaceResults253.kept(target.day, shelf: shelf)
        guard !now.locked else {
            notSaved = "Not saved: a newer version of the app has saved this result meanwhile. Update the app on this \(Device.word) to change it."
            return
        }
        guard let merged = RaceResult253.merged(opened: opened, edited: edited, current: now.result) else {
            notSaved = "Not saved: a newer version of the app has saved this result meanwhile. Update the app on this \(Device.word) to change it."
            return
        }
        if merged == now.result || (now.result == nil && merged.isEmpty) { dismiss(); return }
        if shelf.set(merged, for: key) { dismiss() }
        else { notSaved = "Not saved: this \(Device.word) could not keep the change. Try again in a moment." }
    }

    private func heading(_ text: String) -> some View {
        Text(text.uppercased()).font(.caption.weight(.bold)).tracking(0.6).foregroundStyle(RaceLook.ink)
            .accessibilityAddTraits(.isHeader)
    }

    private func section<C: View>(_ name: String, id: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            heading(name)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(id)
    }

    // MARK: times, picked with wheels

    private func seconds(_ row: TimeRow) -> Int? {
        switch row {
        case .total: return draft.total
        case .leg(let l): return draft.seconds(l)
        }
    }

    private func set(_ row: TimeRow, _ value: Int?) {
        let v = value.flatMap { $0 > 0 ? $0 : nil }
        switch row {
        case .total: draft.total = v
        case .leg(let l): draft.set(l, v)
        }
    }

    private var times: some View {
        section("Times", id: "race-result-times") {
            Text(Device.isMac ? "Click a time and turn the wheels." : "Tap a time and turn the wheels.")
                .font(.caption).foregroundStyle(Theme.secondary)
            ForEach(TimeRow.all, id: \.self) { row in
                VStack(alignment: .leading, spacing: 4) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) { openRow = openRow == row ? nil : row }
                    } label: {
                        HStack(spacing: 8) {
                            if case .leg(let l) = row {
                                RoundedRectangle(cornerRadius: 3, style: .continuous).fill(legColour(l)).frame(width: 14, height: 10)
                            }
                            Text(row.word).font(.body.weight(row == .total ? .bold : .semibold)).foregroundStyle(Theme.text)
                            Spacer(minLength: 8)
                            if let s = seconds(row) {
                                Text(RaceResult253.words(s)).font(.body.weight(.bold).monospacedDigit()).foregroundStyle(Theme.text)
                            } else {
                                Text("Not entered").font(.body).foregroundStyle(Theme.secondary)
                            }
                            Image(systemName: openRow == row ? "chevron.up" : "chevron.down")
                                .font(.footnote.weight(.semibold)).foregroundStyle(Theme.plan).accessibilityHidden(true)
                        }
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("race-result-time-" + row.id)
                    if openRow == row {
                        DurationWheels253(seconds: Binding(get: { seconds(row) ?? 0 }, set: { set(row, $0) }),
                                          hours: row != .leg(.t1) && row != .leg(.t2))
                            .frame(height: 150)
                            .accessibilityIdentifier("race-result-wheels-" + row.id)
                        if seconds(row) != nil {
                            Button("Clear this time") { set(row, nil) }
                                .font(.subheadline.weight(.semibold))
                                .buttonStyle(.bordered).controlSize(.small).tint(Theme.plan)
                                .accessibilityIdentifier("race-result-clear-" + row.id)
                        }
                    }
                    if row == .total, let n = draft.totalNote {
                        Text(n).font(.footnote).foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("race-result-edit-total-note")
                    }
                }
                if row != TimeRow.all.last { Divider() }
            }
        }
    }

    // MARK: place

    private func numberBox(_ prompt: String, _ index: Int, id: String) -> some View {
        TextField(prompt, text: Binding(get: { place[index] }, set: { place[index] = String($0.filter(\.isNumber).prefix(5)) }))
            .keyboardType(.numberPad)
            .textFieldStyle(.plain)
            .font(.body.monospacedDigit())
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 10).frame(minHeight: 40)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.surface2))
            .accessibilityIdentifier(id)
    }

    private var places: some View {
        section("Your place", id: "race-result-places") {
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 8) {
                GridRow {
                    Text("Overall").font(.body.weight(.semibold)).foregroundStyle(Theme.text)
                    numberBox("Place", 0, id: "race-result-place-overall-box")
                    Text("of").font(.body).foregroundStyle(Theme.secondary)
                    numberBox("Finishers", 1, id: "race-result-field-overall-box")
                }
                GridRow {
                    Text("Age group").font(.body.weight(.semibold)).foregroundStyle(Theme.text)
                    numberBox("Place", 2, id: "race-result-place-group-box")
                    Text("of").font(.body).foregroundStyle(Theme.secondary)
                    numberBox("Finishers", 3, id: "race-result-field-group-box")
                }
            }
            HStack(spacing: 8) {
                Text("Your age group").font(.body.weight(.semibold)).foregroundStyle(Theme.text)
                TextField("M55\u{2013}59", text: $draft.ageGroup)
                    .textFieldStyle(.plain).autocorrectionDisabled().textInputAutocapitalization(.characters)
                    .padding(.horizontal, 10).frame(minHeight: 40)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.surface2))
                    .accessibilityIdentifier("race-result-age-group-box")
            }
        }
    }

    // MARK: conditions

    private func choices(_ name: String, _ options: [(id: String, word: String)], _ value: Binding<String>, id: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(name).font(.body.weight(.semibold)).foregroundStyle(Theme.text)
            HStack(spacing: 6) {
                ForEach(options, id: \.id) { o in
                    let on = value.wrappedValue == o.id
                    Button { value.wrappedValue = on ? "" : o.id } label: {
                        Text(o.word).font(.subheadline.weight(.semibold))
                            .foregroundStyle(on ? Color.white : Theme.plan)
                            .lineLimit(1).minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background(Capsule().fill(on ? Theme.plan.deepHead : Color.clear))
                            .overlay(Capsule().strokeBorder(on ? Color.clear : Theme.plan.opacity(0.7), lineWidth: 1.2))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(id + "-" + o.id)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }

    private func degrees(_ name: String, _ value: Binding<Int?>, range: ClosedRange<Int>, id: String) -> some View {
        HStack(spacing: 8) {
            Text(name).font(.body.weight(.semibold)).foregroundStyle(Theme.text)
            Spacer(minLength: 8)
            Picker(name, selection: Binding(get: { value.wrappedValue ?? Int.min }, set: { value.wrappedValue = $0 == Int.min ? nil : $0 })) {
                Text("Not entered").tag(Int.min)
                ForEach(Array(range), id: \.self) { Text("\($0)\u{00A0}\u{00B0}C").tag($0) }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier(id)
        }
    }

    private var conditions: some View {
        section("Conditions", id: "race-result-conditions-edit") {
            choices("Weather", RaceResult253.skies, $draft.sky, id: "race-result-sky")
            choices("Wind", RaceResult253.winds, $draft.wind, id: "race-result-wind")
            degrees("Air", $draft.airC, range: -5...45, id: "race-result-air")
            degrees("Water", $draft.waterC, range: 5...32, id: "race-result-water")
        }
    }

    // MARK: comments

    private var comments: some View {
        section("Comments", id: "race-result-comments-edit") {
            // A note box: Return makes a new line, never saves.
            TextEditor(text: $draft.comments)
                .font(.body)
                .frame(minHeight: 120)
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.surface2))
                .accessibilityIdentifier("race-result-comments-box")
            Text("How it went, what to keep, what to change next time.")
                .font(.caption).foregroundStyle(Theme.secondary)
        }
    }
}

// MARK: - the wheels

/*
 * A time picked with wheels: hours (when the part can take them), minutes and
 * seconds, as one native picker with three columns (three pickers side by side
 * take each other's touches).
 */
struct DurationWheels253: UIViewRepresentable {
    @Binding var seconds: Int
    var hours = true

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UIPickerView {
        let picker = UIPickerView()
        picker.dataSource = context.coordinator
        picker.delegate = context.coordinator
        picker.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        context.coordinator.show(seconds, in: picker, animated: false)
        return picker
    }

    func updateUIView(_ picker: UIPickerView, context: Context) {
        let columnsChanged = context.coordinator.parent.hours != hours
        context.coordinator.parent = self
        if columnsChanged { picker.reloadAllComponents() }
        if context.coordinator.value(of: picker) != seconds { context.coordinator.show(seconds, in: picker, animated: false) }
    }

    final class Coordinator: NSObject, UIPickerViewDataSource, UIPickerViewDelegate {
        var parent: DurationWheels253
        init(_ parent: DurationWheels253) { self.parent = parent }

        private var columns: [(count: Int, unit: String, size: Int)] {
            parent.hours ? [(24, "h", 3600), (60, "min", 60), (60, "s", 1)] : [(60, "min", 60), (60, "s", 1)]
        }

        func numberOfComponents(in pickerView: UIPickerView) -> Int { columns.count }
        func pickerView(_ pickerView: UIPickerView, numberOfRowsInComponent component: Int) -> Int { columns[component].count }
        func pickerView(_ pickerView: UIPickerView, titleForRow row: Int, forComponent component: Int) -> String? {
            "\(row) \(columns[component].unit)"
        }
        func pickerView(_ pickerView: UIPickerView, didSelectRow row: Int, inComponent component: Int) {
            parent.seconds = value(of: pickerView)
        }

        func value(of picker: UIPickerView) -> Int {
            columns.enumerated().reduce(0) { $0 + picker.selectedRow(inComponent: $1.offset) * $1.element.size }
        }

        func show(_ seconds: Int, in picker: UIPickerView, animated: Bool) {
            var rest = max(0, seconds)
            for (i, c) in columns.enumerated() {
                let row = min(c.count - 1, rest / c.size)
                rest -= row * c.size
                picker.selectRow(row, inComponent: i, animated: animated)
            }
        }
    }
}

// MARK: - pictures (DEBUG only)

#if DEBUG
/*
 * AMSWS_RACE_RESULT=1 (the page with an invented result), =empty (no result yet), =edit (the page for entering it, filled),
 * =edit-empty (the same, empty), =newer (a result a newer version saved: shown, not changeable); with
 * AMSWS_RACE_RESULT_WHEEL=1 the bike's wheels are open. The invented result is shown only, never saved.
 */
struct RaceResultDebugScreens253: View {
    @EnvironmentObject var store: Store
    var body: some View {
        if ProcessInfo.processInfo.environment["AMSWS_RACE_RESULT"] != nil {
            NavigationStack { RaceResultPage253(target: RaceResults253.invented(today: store.today)) }.environmentObject(store)
        }
    }
}
#endif
