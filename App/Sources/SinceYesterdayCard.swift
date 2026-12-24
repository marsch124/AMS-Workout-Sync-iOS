import SwiftUI
import WorkoutCore

/*
 * 2.49 "Since yesterday". On the first opening of Today each day (on this
 * device) one small card lists what the app did by itself since he last
 * looked; "Close" puts it away for the day. The lines and their rules are
 * Core's (SinceYesterday), read from each source's own record. This file
 * remembers when he last looked, which plan changes arrived from another
 * device, and draws the card.
 */
@MainActor
final class SinceYesterdayKeeper: ObservableObject {
    static let shared = SinceYesterdayKeeper()

    /* The day the card is for, and the last moment he looked at Today before that day. */
    @Published private(set) var day: String?
    @Published private(set) var since: Date?
    @Published private(set) var closedDay: String?
    /* Plan changes that came from another device, with the moment they arrived here. */
    @Published private(set) var arrivals: [String: Date] = [:]
    private var lastLook: Date?

    private let d = UserDefaults.standard
    private enum Key {
        static let day = "since.day", from = "since.from", look = "since.lastLook", closed = "since.closed", arrived = "since.arrived"
    }

    private init() {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_RESET"] != nil {
            for k in [Key.day, Key.from, Key.look, Key.closed, Key.arrived] { d.removeObject(forKey: k) }
        }
        #endif
        day = d.string(forKey: Key.day)
        closedDay = d.string(forKey: Key.closed)
        if d.object(forKey: Key.from) != nil { since = Date(timeIntervalSince1970: d.double(forKey: Key.from)) }
        if d.object(forKey: Key.look) != nil { lastLook = Date(timeIntervalSince1970: d.double(forKey: Key.look)) }
        if let saved = d.dictionary(forKey: Key.arrived) as? [String: Double] {
            arrivals = saved.mapValues { Date(timeIntervalSince1970: $0) }
        }
    }

    /* Today is on screen. The first time each day fixes "since": the last look before today. */
    func looked(today: String, now: Date = Date()) {
        if day != today {
            day = today
            since = lastLook
            d.set(today, forKey: Key.day)
            if let lastLook { d.set(lastLook.timeIntervalSince1970, forKey: Key.from) } else { d.removeObject(forKey: Key.from) }
        }
        lastLook = now
        d.set(now.timeIntervalSince1970, forKey: Key.look)
    }

    func close(today: String) {
        closedDay = today
        d.set(today, forKey: Key.closed)
    }

    /* Changes that just came in with the plan from another device (Store.takeFromCloud). Kept for a week. */
    func arrived(_ ids: [String], now: Date = Date()) {
        guard !ids.isEmpty else { return }
        var next = arrivals.filter { now.timeIntervalSince($0.value) < 7 * 86_400 }
        for id in ids where next[id] == nil { next[id] = now }
        arrivals = next
        d.set(next.mapValues(\.timeIntervalSince1970), forKey: Key.arrived)
    }
}

struct SinceYesterdayCard: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var keeper = SinceYesterdayKeeper.shared
    @ObservedObject private var suggestions = SuggestionKeeper.shared
    @ObservedObject private var coach = CoachModel.shared
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.noteShown250) private var noteShown

    private var debug: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_SINCE"] != nil
        #else
        return false
        #endif
    }

    /* Each source's own record, as it stands now. */
    private var inputs: SinceYesterday.Inputs {
        var input = SinceYesterday.Inputs()
        if let book = store.book, let mapping = store.mapping {
            input.ticks = book.sessions.compactMap { w in
                guard w.logged, !w.missed, let from = NeighbourRules.tickedFrom(w), let at = book.stamps["log:" + w.key] else { return nil }
                let seconds = Stats.actualSeconds(w, mapping) ?? Plan.plannedSeconds(w, mapping)
                return SinceYesterday.Tick(key: w.key, name: TodayActions.name(day: w.dayKey, sport: w.discipline.label),
                                           minutes: seconds.map { Int(($0 / 60).rounded()) }, from: from, at: at)
            }
            input.changes = book.changes
            input.arrived = keeper.arrivals
        }
        if suggestions.readable {
            input.cards = suggestions.keep.entries
            input.health = suggestions.keep.health
            input.settings = suggestions.keep.settings
        }
        input.checkins = coach.chat.filter(\.isCheckin).map(\.at)
        return input
    }

    private func lines(today: String) -> (title: String, lines: [SinceYesterday.Line])? {
        #if DEBUG
        if debug, keeper.closedDay != today {
            // Invented, for pictures: eight lines, so "and 2 more" shows.
            let t = Date()
            let texts = ["Marked from Garmin: Tue run, 45m.", "Marked from Workout Companion: Tue strength, 30m.",
                         "A suggestion closed without your answer, so your plan stayed as it was: Thu run: 40 \u{2192} 30 min, easy.",
                         "The way back: \u{201C}Two easy days\u{201D} ended and \u{201C}Half and all easy\u{201D} began on Wed 16 Sep.",
                         "Your plan was changed on another device: Fri swim: 45 min \u{2192} 30 min.",
                         "The Coach wrote your Sunday check-in; it is in Coach.",
                         "Marked from Magic Morning: Mon mobility, 15m.", "Marked from Garmin: Mon bike, 1h."]
            return ("Since yesterday", texts.enumerated().map { SinceYesterday.Line(id: "sample-\($0.offset)", text: $0.element, at: t.addingTimeInterval(-Double($0.offset))) })
        }
        #endif
        guard keeper.day == today, keeper.closedDay != today, let since = keeper.since else { return nil }
        let sinceDay = PlanView.todayKey(since)
        let all = SinceYesterday.lines(inputs, since: since, sinceDay: sinceDay, today: today)
        return all.isEmpty ? nil : (SinceYesterday.title(sinceDay: sinceDay, today: today), all)
    }

    var body: some View {
        let today = store.today
        Group {
            if let found = lines(today: today) {
                let shown = SinceYesterday.shown(found.lines)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(found.title.uppercased())
                                .font(.caption.weight(.bold)).tracking(0.8).foregroundStyle(Theme.plan)
                            Text(SinceYesterday.subtitle).font(.caption).foregroundStyle(Theme.secondary)
                        }
                        Spacer(minLength: 0)
                        Button("Close") { withAnimation(.easeInOut(duration: 0.15)) { keeper.close(today: today) } }
                            .settingsButton(tint: Theme.plan)
                            .accessibilityIdentifier("since-yesterday-close")
                    }
                    ForEach(Array(shown.lines.enumerated()), id: \.element.id) { i, line in
                        Text(line.text)
                            .font(.footnote).foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("since-line-\(i)")
                    }
                    if let more = shown.more {
                        Text(more).font(.footnote).foregroundStyle(Theme.secondary)
                            .accessibilityIdentifier("since-more")
                    }
                    NextLine(text: HereWords253.here("Next: this list goes when you tap Close, or by itself at midnight."), id: "since-next")
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("since-yesterday")
            } else {
                // Nothing to list: no card, and no room taken (the page spaces its rows 14 apart).
                Color.clear.frame(height: 0).padding(.top, -14).accessibilityHidden(true)
            }
        }
        // 2.50: only a card he could see counts as looked at (folded behind "more notes" it does not).
        .task(id: "\(today)-\(noteShown)") { if noteShown { keeper.looked(today: today) } }
        .onChange(of: scenePhase) { _, phase in if noteShown { keeper.looked(today: store.today) } }   // also on leaving: what he watched happen is not news tomorrow
    }
}
