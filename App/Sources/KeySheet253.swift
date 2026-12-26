import SwiftUI
import WorkoutCore

/*
 * 2.53 (his pick, 24 Dec 2026: "A Key button on each page"). A small "Key" at the top of Today,
 * Sessions (each view), a session page, Progress and Body opens the marks and colours used on THAT
 * page, each with its one meaning. The table is data (Core KeyTable253); this file only draws it,
 * with the very views the pages draw — the switch below covers every mark, so a mark without a
 * drawing does not compile.
 *
 * Not the wide side list's "Keys" (the keyboard keys) and not the guide's "Signs in this app".
 */
struct KeyButton253: View {
    let page: KeyPage
    var tint: Color = Theme.today
    /* 2.56 (his ask): Today's (i) a little smaller; the room to tap stays the same. */
    var small = false
    @State private var open = false
    @Environment(\.pageDoor253) private var door

    var body: some View {
        // 2.54 (his ask, 25 Dec 2026): an (i) in place of the word "Key"; VoiceOver still says Key.
        Button { open = true } label: {
            Image(systemName: "info.circle").font(small ? .title3 : .title2).foregroundStyle(tint)
                .frame(minWidth: 32, minHeight: 32).contentShape(Rectangle())
        }
            .buttonStyle(.plain)
            .accessibilityLabel("Key")
            .accessibilityIdentifier("key-open-" + page.rawValue)
            .accessibilityHint("What the marks and colours on this page mean")
            .sheet(isPresented: $open) { KeySheet253(page: page, tint: tint) }
            .onChange(of: open) { _, now in door?.keyOpen = now }   // Space on a session's page waits while the Key is open
            #if DEBUG
            // Pictures: AMSWS_KEY=today|sessionsList|sessionsWeek|sessionsMonth|sessionsYear|session|progress|body.
            .onAppear { if KeySheet253.debugPage == page, !KeySheet253.debugShown { KeySheet253.debugShown = true; open = true } }
            #endif
    }
}

struct KeySheet253: View {
    let page: KeyPage
    var tint: Color = Theme.today
    @Environment(\.dismiss) private var dismiss

    #if DEBUG
    static let debugPage = ProcessInfo.processInfo.environment["AMSWS_KEY"].flatMap(KeyPage.init(rawValue:))
    static var debugShown = false
    #endif

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(KeyTable253.marks(on: page), id: \.self) { mark in
                        row(mark)
                        Divider()
                    }
                }
                .padding(.horizontal, 16)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("key-sheet-" + page.rawValue)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Key \u{00B7} " + page.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("key-done")
                }
            }
        }
        .tint(tint)
        .presentationDetents([.medium, .large])
    }

    private func row(_ mark: KeyMark) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 12) {
                KeyDrawing253(mark: mark, page: page)
                    .frame(width: 64, alignment: .leading)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(HereWords253.here(mark.meaning)).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(mark.name(on: page)).font(.footnote).foregroundStyle(Theme.secondary)
                }
                Spacer(minLength: 0)
            }
            if mark == .sportColours { sports }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("key-row-" + mark.rawValue)
    }

    /* The sports by name: a colour without its word is a guess. */
    private var sports: some View {
        let list = Disciplines.five.map { ($0.id, $0.label) } + [("rowing", "Rowing"), ("race", "Race"), ("rest", "Rest")]
        return FlowRow(spacing: 10) {
            ForEach(list, id: \.0) { id, label in
                HStack(spacing: 5) {
                    Circle().fill(Theme.sport(id)).frame(width: 10, height: 10)
                    Text(label).font(.footnote).foregroundStyle(Theme.secondary)
                }
            }
        }
        .padding(.leading, 76)
    }
}

/* One mark, drawn as its page draws it. Exhaustive on purpose. */
struct KeyDrawing253: View {
    let mark: KeyMark
    /* The page the Key belongs to: the list draws frames, the Year squares, the others blocks. */
    let page: KeyPage

    var body: some View {
        switch mark {
        case .done:
            HStack(spacing: 5) {
                if page == .sessionsList { frame(Theme.today) } else if page != .session { block(.done) }
                if page != .sessionsYear { DoneTick().scaleEffect(0.7).frame(width: 18, height: 18) }
            }
        case .toDo: block(.toDo)
        case .missed: if page == .sessionsList { frame(Theme.missed.opacity(0.7)) } else { block(.missed) }
        case .onBreak: if page == .sessionsList { frame(Theme.onBreak) } else { block(.onBreak) }
        case .restDay:
            if page == .sessionsYear {
                RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.border, lineWidth: 1).frame(width: 16, height: 16)
            } else {
                RoundedRectangle(cornerRadius: 2).fill(Theme.sport("rest")).frame(width: 26, height: 3)
            }
        case .extra:
            HStack(spacing: 5) {
                if page != .sessionsList { DottedFill(colorId: "walk").frame(width: 30, height: 20) }
                DoneTick(washed: true).scaleEffect(0.7).frame(width: 18, height: 18)
            }
        case .today:
            if page == .sessionsYear {
                YearView.todayMark.frame(width: 16, height: 16)
            } else {
                Text(page == .today ? "T" : "24").font(.footnote.weight(.heavy).monospacedDigit()).foregroundStyle(Theme.today)
                    .frame(width: 30, height: 24)
                    .background { if page == .today { Circle().fill(Theme.today.opacity(0.18)) } else { RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.todayColumn) } }
            }
        case .raceDay:
            RoundedRectangle(cornerRadius: 3, style: .continuous).fill(Theme.sport("race")).frame(width: 30, height: 20)
        case .sportColours:
            HStack(spacing: 3) {
                ForEach(Disciplines.five.map(\.id), id: \.self) { Circle().fill(Theme.sport($0)).frame(width: 10, height: 10) }
            }
        case .fromApp:
            Image(systemName: "arrow.down.circle").font(.footnote.weight(.semibold)).foregroundStyle(Theme.today)
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(Capsule().fill(Theme.today.opacity(0.12)))
        case .pen:
            ZStack {
                Circle().fill(Theme.surface2)
                Glyph(name: "icon-pen", size: 14).foregroundStyle(Theme.secondary)
            }
            .frame(width: 30, height: 30)
        case .zonePill: ZonePill(text: "Z2", sport: "run")
        case .watchHeart:
            Glyph(name: "icon-heart", size: 20).foregroundStyle(Theme.secondary)
        case .mainStar:
            Text("\u{2605}").font(.title3).foregroundStyle(Theme.text)
        case .phaseColours:
            HStack(spacing: 2) {
                ForEach(0..<5, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 2).fill(Theme.phase(i, of: 5)).frame(width: 10, height: 20)
                }
            }
        case .extraTime:
            Text("+31m").font(.footnote.weight(.semibold)).foregroundStyle(Theme.extraHour)
        case .notWell:
            Image(systemName: "thermometer.medium").font(.footnote.weight(.semibold)).foregroundStyle(.white)
                .frame(width: 30, height: 22).background(Capsule().fill(NotWellColour263.fill))
        case .dayPart:
            HStack(spacing: 4) {
                ForEach(DayPart253.allCases, id: \.self) { Image(systemName: TomorrowWhenRow253.icon($0)).font(.footnote.weight(.semibold)).foregroundStyle(Theme.today) }
            }
        case .weather:
            HStack(spacing: 2) {
                ForEach(TodayWeatherCard.signs, id: \.0) { Image(systemName: $0.0).resizable().scaledToFit().frame(width: 14, height: 16).foregroundStyle($0.1) }
            }
        case .resting:
            Text("Sick").font(.footnote.weight(.bold)).foregroundStyle(Theme.illInk)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Capsule().fill(Theme.illSurface))
        case .attention:
            Image(systemName: "exclamationmark.circle").font(.title3.weight(.semibold)).foregroundStyle(Theme.coachWarning)
        case .bodyYesterday:
            // The line lives on Body's coloured head card: drawn on a patch of it, or it could not be seen at night.
            YesterdayLine.sample.frame(width: 30, height: 12).padding(.horizontal, 5).padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Theme.bodyFill))
        case .bodyBand:
            RoundedRectangle(cornerRadius: 2).fill(Theme.body.opacity(0.22)).frame(width: 30, height: 14)
        case .bodyLoadDot:
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.body.opacity(0.16)).frame(width: 44, height: 8)
                Capsule().fill(Theme.body.opacity(0.38)).frame(width: 18, height: 8).offset(x: 12)
                Circle().fill(Theme.body).frame(width: 12, height: 12).offset(x: 20)
            }
        }
    }

    /* The frame round a card in the list. */
    private func frame(_ colour: Color) -> some View {
        RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(colour, lineWidth: 2).frame(width: 30, height: 20)
    }

    private func block(_ look: SessionLook) -> some View {
        LookFill(sport: "run", look: look).frame(width: 30, height: 20)
    }
}

/*
 * The orange exclamation circle keeps ONE meaning: "Have a look: something wants your attention."
 * "Not read lately, nothing to do" (Connections) is not that: it gets this quiet grey clock.
 */
struct NotReadLatelyMark253: View {
    var body: some View {
        Glyph(name: "icon-clock", size: 15).foregroundStyle(Theme.secondary)
            .accessibilityHidden(true)
    }
}

/*
 * The hook for a page whose title another lane owns (Progress, Body): ONE line after the title,
 * `.modifier(KeyAtTrailing253(page: .progress, tint: Theme.progress))`. The title takes the page's
 * width and keeps its place (left, or centred); "Key" stands at its right end, on its last line.
 */
struct KeyAtTrailing253: ViewModifier {
    let page: KeyPage
    var tint: Color = Theme.today
    var centred = false

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: centred ? .center : .leading)
            .overlay(alignment: .bottomTrailing) { KeyButton253(page: page, tint: tint).padding(.bottom, 4) }
    }
}
