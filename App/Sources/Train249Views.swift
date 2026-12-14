import SwiftUI
import WorkoutCore

/*
 * 2.49, three small pieces of the screen (their words and rules are in Core, Train249.swift):
 * what "easy" means on a session of an easy-only step, the "still sore?" question on Today,
 * and the grey line when the test behind his zones is old.
 */

/* On a session's page, under its title, while he is on an easy-only step of the way back. */
struct EasyMeansLines: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var keeper = SuggestionKeeper.shared
    let workout: Workout

    var body: some View {
        let now = IllnessNow.status(keeper)
        let lines = EasyMeans.lines(sport: workout.discipline.id, easyOnly: now?.0.easyOnly == true,
                                    done: workout.logged, missed: workout.missed, day: workout.dayKey, today: store.today,
                                    stepEnds: now?.1.first { $0.state == .current }?.to)
        if lines.count == 2 {
            VStack(alignment: .leading, spacing: 2) {
                Text(lines[0]).font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                Text(lines[1]).font(.footnote).foregroundStyle(Theme.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("session-easy-means")
        }
    }
}

/* On Today, above the day's card: one small question with Yes and No, then one or two lines in its place. */
struct HurtFollowUpArea: View {
    @ObservedObject private var keeper = SuggestionKeeper.shared

    var body: some View {
        switch keeper.hurtFollowUp {
        case .ask(let place)?:
            VStack(alignment: .leading, spacing: 8) {
                Text(HurtFollowUp.question(place: place))
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    answer("Yes", true)
                    answer("No", false)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("hurt-follow-up")
        case .answered(let lines)?:
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                    Text(line)
                        .font(i == 0 ? .footnote.weight(.semibold) : .footnote)
                        .foregroundStyle(i == 0 ? Theme.text : Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 2)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("hurt-follow-up-reply")
        case nil:
            // Nothing to ask: no room taken either (the page spaces its rows 14 apart).
            Color.clear.frame(height: 0).padding(.top, -14).accessibilityHidden(true)
        }
    }

    /* The two answers side by side, the same size, outlined: neither is the "right" one. */
    private func answer(_ title: String, _ yes: Bool) -> some View {
        Button { keeper.stillSore(yes) } label: {
            Text(title)
                .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.today)
                .frame(maxWidth: .infinity, minHeight: 36)
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.today, lineWidth: 1.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(yes ? "hurt-follow-up-yes" : "hurt-follow-up-no")
    }
}

/* One grey line on the Zones page (every sport) and in a session's zone sheet (that session's sport). */
struct ZonesOldNote: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var keeper = SuggestionKeeper.shared
    var sport: String? = nil

    private var lines: [String] {
        var tests = store.tests
        #if DEBUG
        // AMSWS_ZONES_OLD=1: an invented test 15 weeks back, so the line can be seen.
        if ProcessInfo.processInfo.environment["AMSWS_ZONES_OLD"] != nil {
            let day = PlanView.addDays(store.today, -105)
            tests = [TestResult(name: "Test 1", dates: TestEntry.datesText(first: day, last: day) ?? "", lthr: 150, ftp: 200, css: 110)]
        }
        #endif
        let illnesses = keeper.readable ? [keeper.keep.health] + keeper.keep.pastIllness : []
        if let sport {
            return ZonesAge.note(sport: sport, tests: tests, illnesses: illnesses, today: store.today).map { [$0] } ?? []
        }
        return ZonesAge.pageNotes(tests: tests, illnesses: illnesses, today: store.today)
    }

    var body: some View {
        ForEach(lines, id: \.self) { line in
            Text(line)
                .font(.footnote).foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("zones-old-note")
        }
    }
}
