import SwiftUI
import Combine
import WorkoutCore

/*
 * 2.53, lane "back" — what Today shows when he comes back after days away.
 *
 *   WelcomeBackCard253   "Welcome back. Last session: Wed 16 Dec. Today is day 1." (A2),
 *                        the question about the days away (A1), the lighter days made by
 *                        the app (A4) and the tests offered again (A5b).
 *   PassedLine253        "14 sessions passed while you were away. Nothing to do." (A3)
 *   BackPage253          "While you were away": what passed, and the lighter days before → after
 *                        with ONE Undo. Side by side on a wide window (A2b), one column on the iPhone.
 */

/* "Look at them": the Sessions page is asked to show its Missed list (PlanTab and the two roots listen). */
@MainActor
final class BackDoor253: ObservableObject {
    static let shared = BackDoor253()
    @Published private(set) var missedAsk = 0
    /* Kept until the Sessions page takes it: on the iPad and the Mac that page is not there yet when he asks. */
    private var waiting = false
    func openMissed() { waiting = true; missedAsk += 1 }
    /* True once per ask. */
    func takeMissed() -> Bool { defer { waiting = false }; return waiting }
}

private struct BreakDraft253: Identifiable {
    let kind: BreakKind
    let from: String
    let to: String
    var id: String { kind.rawValue + from }
}

private struct EditedBreak253: Identifiable {
    let b: TrainingBreak
    var id: String { b.id }
}

/* Two or three buttons side by side, all the same width; the main one in full colour. */
private struct BackButton253: View {
    let title: String
    let id: String
    var filled = false
    var tint = Theme.today
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(filled ? Color.white : tint)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(filled ? tint : Color.clear))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(tint, lineWidth: 1.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

struct WelcomeBackCard253: View {
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @State private var showingPage = WelcomeBackCard253.startOpen
    @State private var entering: BreakDraft253?

    /* DEBUG only: AMSWS_BACK_PAGE=1 opens "While you were away"; AMSWS_BACK_ENTRY=1 the break sheet. */
    private static var startOpen: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_BACK_PAGE"] != nil
        #else
        return false
        #endif
    }

    var body: some View {
        let now = keeper.back
        VStack(alignment: .leading, spacing: 14) {
            if let r = now.returned { card(r, now) }
            if let offer = now.tests { tests(offer) }
        }
        .sheet(isPresented: $showingPage) { BackPage253() }
        .sheet(item: $entering) { d in BreakEntrySheet253(kind: d.kind, from: d.from, to: d.to) }
        #if DEBUG
        .onAppear {
            if ProcessInfo.processInfo.environment["AMSWS_BACK_ENTRY"] != nil, entering == nil {
                let t = keeper.today
                entering = BreakDraft253(kind: .ill, from: PlanView.addDays(t, -7), to: PlanView.addDays(t, -1))
            }
        }
        #endif
    }

    private func card(_ r: Return253, _ now: BackNow) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 10) {
                Glyph(name: "icon-plan", size: 24).foregroundStyle(Theme.today)
                Text(BackPlan253.welcome(r, today: keeper.today))
                    .font(.subheadline.weight(.bold)).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("back-welcome-line")
            }
            if now.lighter {
                Text("The app has made the coming days lighter. One Undo takes it back.")
                    .font(.footnote).foregroundStyle(Theme.text.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("back-lighter-line")
            } else if now.waiting {
                Text(BackPlan253.waitingForICloud)
                    .font(.footnote).foregroundStyle(Theme.text.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("back-waiting-line")
                BackButton253(title: "Make the days lighter now", id: "back-lighten-now", filled: true) { keeper.lightenNow() }
            }
            if let note = now.note ?? keeper.backNotice {
                Text(note).font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("back-note")
            }
            if let from = now.gapFrom, let to = now.gapTo {
                Text(Breaks253.question(from: from, to: to))
                    .font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
                    .accessibilityIdentifier("back-gap-question")
                HStack(spacing: 8) {
                    ForEach(BreakKind.allCases, id: \.self) { kind in
                        BackButton253(title: kind.word, id: "back-gap-\(kind.rawValue)") {
                            entering = BreakDraft253(kind: kind, from: from, to: to)
                        }
                    }
                    BackButton253(title: BackPlan253.notNow, id: "back-gap-skip", tint: Theme.secondary) { keeper.skipGapQuestion() }
                }
            }
            if now.lighter || now.passed > 0 {
                BackButton253(title: now.lighter ? BackPlan253.seeButton : BackPlan253.pageTitle, id: "back-open-page", filled: true) {
                    keeper.clearBackNotice()
                    showingPage = true
                }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.today.opacity(0.16)))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("back-welcome")
    }

    private func tests(_ offer: TestsAgain253) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(offer.question)
                .font(.subheadline.weight(.bold)).foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("back-tests-question")
            ForEach(offer.places, id: \.test) { p in
                Text("\(ReturnLadder.dayWords(p.day)): \(p.title), in place of \(p.insteadTitle)")
                    .font(.footnote).foregroundStyle(Theme.text.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 8) {
                BackButton253(title: BackPlan253.yes, id: "back-tests-yes", filled: true, tint: Theme.plan) { keeper.answerTests(true) }
                BackButton253(title: BackPlan253.notNow, id: "back-tests-no", tint: Theme.plan) { keeper.answerTests(false) }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("back-tests")
    }
}

/* One quiet line where the cards of earlier days used to be. */
struct PassedLine253: View {
    /* Sessions of the last days without a mark (when he was not away). */
    let unmarked: Int
    @ObservedObject private var keeper = SuggestionKeeper.shared

    var body: some View {
        let away = keeper.back.returned != nil
        if let words = BackPlan253.passedLine(count: away ? keeper.back.passed : unmarked, away: away) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(words).font(.footnote).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("passed-line")
                Button(BackPlan253.lookButton) { BackDoor253.shared.openMissed() }
                    .font(.footnote.weight(.semibold)).foregroundStyle(Theme.today)
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("passed-look")
            }
            .padding(.horizontal, 2)
        }
    }
}

/* "While you were away": what passed (gone, not owed) and the lighter days, before → after, with ONE Undo. */
struct BackPage253: View {
    @ObservedObject private var keeper = SuggestionKeeper.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var width
    @State private var asking = false
    @State private var editing: EditedBreak253?

    var body: some View {
        let now = keeper.back
        NavigationStack {
            ScrollView {
                Group {
                    if width == .regular {
                        HStack(alignment: .top, spacing: 16) {
                            passed(now).frame(maxWidth: .infinity, alignment: .topLeading)
                            lighter(now).frame(maxWidth: .infinity, alignment: .topLeading)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 16) { passed(now); lighter(now) }
                    }
                }
                .padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(BackPlan253.pageTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("back-page-done")
                }
            }
        }
        .sheet(item: $editing) { e in BreakEntrySheet253(old: e.b, from: e.b.from, to: e.b.to) }
        .accessibilityIdentifier("back-page")
    }

    @ViewBuilder
    private func passed(_ now: BackNow) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading(text: BackPlan253.passedHeading)
            VStack(alignment: .leading, spacing: 6) {
                if let r = now.returned {
                    Text("\(r.gapDays) days with nothing recorded, \(Breaks253.span(from: r.gapFrom, to: r.gapTo)).")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("back-page-gap")
                    if let label = BreaksNow.label(on: r.gapFrom) {
                        Text(label).font(.subheadline).foregroundStyle(Theme.text)
                    }
                    if let line = BackPlan253.passedLine(count: now.passed, away: true) {
                        Text(line).font(.subheadline).foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Text(BackPlan253.goneLine).font(.footnote).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("back-page-gone")
                // His breaks of the last weeks; one he entered himself can be changed or removed here.
                ForEach(BreaksNow.list.suffix(3), id: \.id) { b in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(b.label(today: keeper.today)).font(.subheadline).foregroundStyle(Theme.text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if !b.id.hasPrefix("ill|") {
                            Button("Change") { editing = EditedBreak253(b: b) }
                                .font(.footnote.weight(.semibold)).foregroundStyle(Theme.today)
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("back-break-change")
                        }
                    }
                    .accessibilityIdentifier("back-break-row")
                }
                if now.passed > 0 {
                    Button(BackPlan253.lookButton) { dismiss(); BackDoor253.shared.openMissed() }
                        .font(.footnote.weight(.semibold)).foregroundStyle(Theme.today)
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("back-page-look")
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        }
    }

    @ViewBuilder
    private func lighter(_ now: BackNow) -> some View {
        let days = Dictionary(grouping: now.rows, by: \.day).sorted { $0.key < $1.key }
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading(text: BackPlan253.lighterHeading)
            VStack(alignment: .leading, spacing: 10) {
                if now.rows.isEmpty {
                    Text(now.waiting ? BackPlan253.waitingForICloud : BackPlan253.nothingToLighten)
                        .font(.subheadline).foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("back-page-empty")
                }
                ForEach(days, id: \.key) { day, rows in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(ReturnLadder.dayWords(day)).font(.footnote.weight(.bold)).foregroundStyle(Theme.today)
                        ForEach(rows) { row in
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(row.title).font(.subheadline).foregroundStyle(Theme.text)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Text("\(row.before) \u{2192} \(row.after)")
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(row.undone ? Theme.secondary : Theme.text)
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("back-row-\(row.day)")
                        }
                    }
                }
                if let kept = BackPlan253.keptLine(now.kept) {
                    Text(kept).font(.footnote).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("back-page-kept")
                }
                if let note = keeper.backNotice {
                    Text(note).font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("back-page-note")
                }
                if now.lighter {
                    BackButton253(title: BackPlan253.undoWord, id: "back-undo", tint: Theme.plan) { asking = true }
                        .confirmationDialog("Take the lighter days back? Your plan reads as before.", isPresented: $asking, titleVisibility: .visible) {
                            Button("Take them back") { keeper.undoBack() }
                            Button("Cancel", role: .cancel) {}
                        }
                } else if now.due != nil, !now.waiting {
                    BackButton253(title: "Make the days lighter", id: "back-lighten-again", filled: true) { keeper.lightenNow() }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        }
    }
}
