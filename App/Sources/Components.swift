import SwiftUI
import WorkoutCore

/*
 * Solid is recorded, hollow is still to do, hatched is marked missed — the web app's alphabet.
 * This is what the session IS (what can be done with it). How it is DRAWN is its look (2.53, Core
 * SessionLook, Look253.swift): a past session without a mark is drawn Missed, a day of a break grey.
 */
enum SessionState { case done, todo, missed }

extension Workout {
    var state: SessionState { missed ? .missed : (logged ? .done : .todo) }
    var waitingLabel: String? {
        if pending != nil { return missed ? "Missed · waiting to sync" : "Waiting to sync" }
        if pendingMove != nil { return "Moved · waiting to sync" }
        return nil
    }
}

struct Hatch: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        var x = -rect.height
        while x < rect.width {
            p.move(to: CGPoint(x: x, y: rect.maxY))
            p.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
            x += 4
        }
        return p
    }
}

/* One session as a bar or a block: its colour, filled according to what happened. */
struct StateFill: View {
    let sport: String
    let state: SessionState
    var corner: CGFloat = 3

    var body: some View {
        let colour = Theme.sport(sport)
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        switch state {
        case .done:
            shape.fill(colour)
        case .todo:
            // A plain block of the sport's colour, lighter than a done one —
            // the frame said nothing the colour was not already saying
            // (his ask, 2026-09-30).
            shape.fill(Theme.stillToDo(sport))   // the same tint as the Year squares, brighter at night
        case .missed:
            shape.fill(Color.clear)
                .overlay(Hatch().stroke(colour, lineWidth: 1.4).clipShape(shape))
                .opacity(0.8)
        }
    }
}

struct DoneTick: View {
    /* An extra's tick: the same sign in the paler green the week strip gives extras. */
    var washed = false
    var body: some View {
        ZStack {
            Circle().fill(washed ? Theme.today.opacity(0.6) : Theme.today)
            Glyph(name: "icon-check", size: 15).foregroundStyle(Color.white)
        }
        .frame(width: 26, height: 26)
        .accessibilityLabel("Done")
    }
}

struct SessionCard: View {
    @EnvironmentObject var store: Store
    let workout: Workout
    let mapping: Mapping
    var showDay = false
    /* Today's card: the grey "Why:" line under the title. */
    var showsWhy = false
    /* A list draws the pen over the card's bottom corner; the pills keep clear of it. */
    var cornerRoom: CGFloat = 0
    /* How tall the photos in the corner are, so the row of pills keeps that room and no line of words runs under them. */
    var cornerHeight: CGFloat = 0
    /* 2.55: Today's own card; it stands out (pale sport colour, frame, bigger title) while it is still to do. */
    var isToday = false
    /* 2.63: a day's own page: the time and zone, or what he did, on the top line as on Today. */
    var factsOnTop = false
    private var top: Bool { isToday || factsOnTop }
    private var doneToday: Bool { top && shown == .done && workout.discipline.id != "rest" }
    private var standsOut: Bool { isToday && shown == .toDo && workout.discipline.id != "rest" }

    /* 2.53: drawn by its look — a past day without a mark is Missed (grey, never red), a day of a break is grey. */
    private var shown: SessionLook { workout.look(store) }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            SportBadge(discipline: workout.discipline)
            VStack(alignment: .leading, spacing: 6) {
                topLine
                // 2.56: the sport is said once, in the line above; a title "Mobility: …" shows without it.
                // 2.73: a whole instruction as a name shows short here; its page has every word.
                Text(ShortName273.short(workout.title.bikeWords, sport: workout.discipline.label))
                    .font(standsOut ? .title3.weight(.bold) : .headline)
                    .foregroundStyle(Theme.text)
                    .multilineTextAlignment(.leading)
                    .lineLimit(standsOut ? 5 : 3)
                // 2.61 (his pick): once done, Today's card says what he did; what it was for and Last time are over.
                if showsWhy, !doneToday { SessionWhyLine(workout: workout, sport: workout.discipline.label) }
                FlowRow(spacing: 6) {
                    // 2.56 (his ask): the day, the time and how hard are plain facts in one line, not pills that
                    // look like buttons. A rest day's "—" says nothing.
                    // 2.60 (his list): on Today's own card they stand on the top line instead.
                    if !top, let facts = CardWords256.facts(day: showDay ? Dates.short(workout.dayKey) : nil,
                                                      seconds: Plan.plannedSeconds(workout, mapping),
                                                      intensity: workout.discipline.id == "rest" ? nil : workout.planned.intensity) {
                        Text(facts).font(.subheadline).foregroundStyle(Theme.secondary)
                            .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("session-facts")
                    }
                    if shown == .missed { Pill(text: "Missed", tint: Theme.missed) }
                    if shown == .onBreak { Pill(text: BreakDays253.word(), tint: Theme.missed) }
                    if let label = workout.waitingLabel { Pill(text: label, tint: Theme.secondary) }
                    AwayChip(workout: workout)
                    SourcePill(workout: workout)
                    if showsWhy { BreakInPill(workout: workout) }
                    if cornerRoom == 0 {
                        PhotoCountPill(owner: PhotoOwner(workout))
                    }
                }
                .padding(.trailing, cornerRoom)
                .frame(minHeight: cornerHeight > 0 ? cornerHeight : nil, alignment: .leading)
            }
            // Fills the card itself: a Spacer would keep the top line's figures 14 points off the edge.
            .frame(maxWidth: .infinity, alignment: .leading)
            if shown == .done { DoneTick() }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface)
                .overlay {
                    if standsOut { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.todayGround(workout.discipline.id)) }
                }
        )
        // Only a session that is done or missed says so with a frame; one
        // still ahead is plain (his picture, 2026-09-30).
        .overlay {
            if shown != .toDo {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(border, lineWidth: 2)
            } else if standsOut {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Theme.todayFrame(workout.discipline.id), lineWidth: 2.5)
            }
        }
    }

    /* 2.60 (his list): "TODAY · RUN" and, on the same line at the right, "35m · Z1–Z2"; under it when they do not fit. */
    @ViewBuilder private var topLine: some View {
        if top, let facts = doneToday ? doneFacts
            : CardWords256.facts(day: nil, seconds: Plan.plannedSeconds(workout, mapping),
                                 intensity: workout.discipline.id == "rest" ? nil : workout.planned.intensity) {
            let words = Text(facts).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    sportLine.lineLimit(1).fixedSize()
                    Spacer(minLength: 0)
                    words.lineLimit(1).fixedSize().accessibilityIdentifier("session-facts")
                }
                VStack(alignment: .leading, spacing: 2) {
                    sportLine
                    words.fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("session-facts")
                }
            }
        } else { sportLine }
    }

    /* 2.61: "36m · 6.1 km · 138 bpm", as the session's page has them; nothing when it was marked without figures. */
    private var doneFacts: String? {
        let distance = workout.results["actualDistance"].map { $0.text + " " + mapping.units.distance }
        return CardWords256.done(seconds: Stats.actualSeconds(workout, mapping), distance: distance, pulse: Stats.actualsOf(workout, mapping).hr)
    }

    private var sportLine: some View {
        Group {
            if standsOut { TodayWord273(sport: workout.discipline.label) } else { Text(workout.discipline.label.uppercased()) }
        }
            .font(.caption.weight(.bold)).tracking(0.6)
            .foregroundStyle(standsOut ? Theme.todayInk(workout.discipline.id) : Theme.sportInk(workout.discipline.id))
    }

    private var border: Color {
        switch shown {
        case .done: return Theme.today
        case .missed: return Theme.missed.opacity(0.7)
        case .onBreak: return Theme.onBreak
        case .toDo: return Theme.border
        }
    }
}

struct SectionHeading: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(.caption.weight(.bold)).tracking(0.8)
            .foregroundStyle(Theme.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
    }
}


/* Outside the plan: the activity's own colour inside a dotted outline.
   A line of dots ran down the middle of it until he asked for it to go
   (2 October 2026) — the outline alone says enough. */
struct DottedFill: View {
    let colorId: String
    var body: some View {
        let colour = Theme.sport(colorId)
        RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(colour.opacity(0.22))
            .overlay(RoundedRectangle(cornerRadius: 3, style: .continuous)
                .strokeBorder(style: StrokeStyle(lineWidth: 1.2, dash: [2, 2]))
                .foregroundStyle(colour))
    }
}

/*
 * A row of small things that takes the next line when it runs out of width.
 *
 * An HStack squeezed them instead: three pills on an extra still waiting to
 * sync turned "Counts as training" into three stacked words (2026-09-30).
 */
struct FlowRow: Layout {
    var spacing: CGFloat = 6

    /* 2.60: words wider than the whole row wrap inside it, instead of running on under the photos beside it. */
    private static func size(_ view: LayoutSubview, within limit: CGFloat) -> CGSize {
        let own = view.sizeThatFits(.unspecified)
        guard limit > 0, own.width > limit + 0.5 else { return own }
        return view.sizeThatFits(ProposedViewSize(width: limit, height: nil))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let limit = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = Self.size(view, within: limit)
            if x > 0, x + size.width > limit + 0.5 {
                widest = max(widest, x - spacing)
                x = 0; y += line + spacing; line = 0
            }
            x += size.width + spacing
            line = max(line, size.height)
        }
        widest = max(widest, x - spacing)
        return CGSize(width: min(widest, limit), height: y + line)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, line: CGFloat = 0
        for view in subviews {
            let size = Self.size(view, within: bounds.width)
            // Half a point of give: the row's own width comes back rounded to the
            // screen's grid, and without it the last pill of a row that just fits
            // dropped to a second line nobody had made room for.
            if x > bounds.minX, x + size.width > bounds.maxX + 0.5 {
                x = bounds.minX; y += line + spacing; line = 0
            }
            view.place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(size))
            x += size.width + spacing
            line = max(line, size.height)
        }
    }
}

/* A session's key, so a sheet can be raised from a list row. */
struct SessionKey: Identifiable, Equatable {
    let key: String
    var id: String { key }
}

/* The pen: a round grey button, the tick's twin, sitting under it. */
struct RoundPen: View {
    let action: () -> Void
    var name = "extra-adjust"
    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(Theme.surface2)
                Glyph(name: "icon-pen", size: 14).foregroundStyle(Theme.secondary)
            }
            .frame(width: 30, height: 30)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(name)
        .accessibilityLabel("Adjust logged data")
    }
}

struct ExtraCard: View {
    let extra: ExtraSummary
    /* Set on the extra's own screen: a round pen in the card's bottom corner,
       under the tick and in line with it (his ask, 2026-09-30). In a list the
       whole card is the tap target, so there is no pen there. */
    var adjust: (() -> Void)?
    /* As on a session card: a list draws the pen over the corner, so the pills keep clear. */
    var cornerRoom: CGFloat = 0
    var cornerHeight: CGFloat = 0
    var body: some View {
        let activity = Extras.activity(extra.activity)
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle().fill(Theme.sport(activity.colorId).opacity(0.22))
                Glyph(name: activity.icon, size: 22).foregroundStyle(Theme.sportInk(activity.colorId))
            }
            .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 6) {
                Text("EXTRA · " + extra.label.uppercased())
                    .font(.caption.weight(.bold)).tracking(0.6)
                    .foregroundStyle(Theme.sportInk(activity.colorId))
                Text(extra.what.isEmpty ? extra.label : extra.what)
                    .font(.headline).foregroundStyle(Theme.text).lineLimit(2)
                FlowRow(spacing: 6) {
                    if let m = extra.minutes { Pill(text: formatDuration(m * 60)) }
                    // The blocks of the week's own bar: this time is counted
                    // there. One that does not count shows nothing (his pick
                    // C1, 2026-09-30).
                    if extra.isTraining {
                        HStack(spacing: 4) {
                            Glyph(name: "icon-counts", size: 15)
                            Text("Counts as training").font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(Theme.secondary)
                        .padding(.horizontal, 9).padding(.vertical, 5)
                        .background(Capsule().fill(Theme.surface2))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Counts as training")
                    }
                    if extra.pending { Pill(text: "Waiting to sync", tint: Theme.secondary) }
                    if cornerRoom == 0 {
                        PhotoCountPill(owner: PhotoOwner(extra: extra))
                    }
                }
                .padding(.trailing, cornerRoom)
                .frame(minHeight: cornerHeight > 0 ? cornerHeight : nil, alignment: .leading)
            }
            Spacer(minLength: 0)
            // An extra is something done, so it carries the done tick wherever
            // the card is shown; the pen sits below it, in the same line.
            VStack(spacing: 0) {
                DoneTick(washed: true)
                if let adjust {
                    Spacer(minLength: 14)
                    RoundPen(action: adjust)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
            .foregroundStyle(Theme.sport(activity.colorId)))
    }
}

/* 2.33 (his ask, 1 Dec 2026): a session that ticked itself from another app says so on its card —
   "Workout Companion", "Magic Morning" or "Garmin" — not only on its own page. Green = done, as the tick. */
struct SourcePill: View {
    let workout: Workout
    var body: some View {
        let word = DoneTable.fromWord(NeighbourRules.tickedFrom(workout))
        if !word.isEmpty && workout.state == .done {
            Label(word, systemImage: "arrow.down.circle")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.today)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(Capsule().fill(Theme.today.opacity(0.12)))
                .accessibilityIdentifier("card-source-pill")
        }
    }
}
