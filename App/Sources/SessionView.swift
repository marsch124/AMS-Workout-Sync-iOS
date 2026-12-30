import SwiftUI
import WorkoutCore

struct SessionView: View {
    @EnvironmentObject var store: Store
    let key: String
    @State private var logging = false
    @State private var moving = false
    @State private var changing = false
    @Environment(\.dismiss) private var leave
    /* 2.61: a done session's plan is folded until he taps it. */
    @State private var planOpen = false
    /* He tapped Mark done or opened the log form: when the session turns done, the page goes to its results. */
    @State private var byHim = false
    @Environment(\.dynamicTypeSize) private var typeSize
    private var planShown: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_PLAN_OPEN"] != nil { return true }
        #endif
        return planOpen
    }
    /* 2.48: "Not done after all" asks first. */
    @State private var askingNotDone = false
    /* The day's workouts in Apple Health that could be this session. */
    @State private var healthMatches: [HealthWorkout] = []
    @State private var zoneAsk: ZoneAsk?
    /* 2.50 (T7): what the More menu opens. */
    @State private var moreSheet: MoreSheet?
    @State private var poolOpen = false
    @ObservedObject private var shelf = ShelfStore.shared
    /* Round 28 safety: the Space key on "Done" only while no sheet, alert or dialog of this page is up. */
    private var spaceLogs: Bool { door.isQuiet && !logging && !moving && !changing && !askingNotDone && zoneAsk == nil
        && moreSheet == nil && !poolOpen && !photosCovered }
    @State private var photosCovered = false
    @ObservedObject private var neighbours = Neighbours.shared
    /* 2.53: this page's Change sheet, and whether its Key is open. */
    @StateObject private var door = PageDoor253()

    /* Pictures: the choice the Change sheet opens on (AMSWS_MOVE=swap|shorten|rest; anything else is Move). */
    private static var debugChangeKind: ChangeKind253 {
        ChangeKind253(rawValue: ProcessInfo.processInfo.environment["AMSWS_MOVE"] ?? "") ?? .move
    }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            if let w = store.workout(key), let mapping = store.mapping {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        SportBadge(discipline: w.discipline, size: 56)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(w.discipline.label.uppercased())
                                .font(.caption.weight(.bold)).tracking(0.6)
                                .foregroundStyle(Theme.sportInk(w.discipline.id))
                            Text(Dates.long(w.dayKey)).font(.subheadline).foregroundStyle(Theme.secondary)
                        }
                        Spacer()
                        KeyButton253(page: .session, tint: Theme.plan)   // 2.53: what the marks on this page mean
                        if w.state == .done { DoneTick() }
                    }
                    .id("page-top")

                    // 2.57: a pen changes what it stands beside. Here the workout itself (day, sport, words, length, zone,
                    // purpose, out of the plan); the one beside What you did changes what he logged.
                    HStack(alignment: .top, spacing: 8) {
                        Text(ShortName273.short(w.title.bikeWords, sport: w.discipline.label)).font(.title2.weight(.bold)).foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("session-title")
                        Spacer(minLength: 0)
                        if store.canChangePlan {
                            Button { changing = true } label: { Glyph(name: "icon-pen", size: 14) }
                                .settingsButton(tint: Theme.secondary)
                                .accessibilityIdentifier("session-change")
                                .accessibilityLabel("Edit the session")
                        }
                    }
                    /*
                     * 2.61 (his pick): a done session opens with what he did — figures, note, photos — and the plan
                     * folds into one line under them. A session still to do keeps the plan first.
                     */
                    let done = w.state == .done && w.discipline.id != "rest"
                    if !done { planTop(w, mapping); ClaudeAdviceBox(key: key) }   // 2.77 (his ask)
                    RehearsalOnSession(key: key)   // 2.78
                    if done { figuresBlock(w, mapping) }
                    // 2.50 (T14): the watch's line in minutes and zones ("Pulse: 32 of 45 min in zone 2"), never "hard".
                    if w.state == .done { SessionPulseLine(workout: w, mapping: mapping) }
                    // Strength done in Workouts: one line, and one button that logs it.
                    // 2.84: a session marked from Garmin has no such line; its watch section says where it came from.
                    if GarminMark.ids(inSource: NeighbourRules.tickedFrom(w)).isEmpty, let s = neighbours.strength(for: w, among: store.view?.forDay(w.dayKey) ?? []) {
                        NeighbourDoneLine(workout: w, state: s)
                    }
                    if w.discipline.id == "strength" {
                        // 2.50: "Open Workout Companion" and "No-gym version" sit in More; while away
                        // without a gym the no-gym card stays here, as the first choice.
                        if noGymFirstChoice(w) {
                            NoGymEntry(workout: w, minutes: Int(((Plan.plannedSeconds(w, mapping) ?? 0) / 60).rounded()))
                        }
                        GymDayBlock(day: w.dayKey, today: store.today)
                    }

                    if !done { planText(w, mapping) }

                    if let label = w.waitingLabel {
                        Text("Logged on this \(Device.word) · " + label.lowercased()).font(.headline).foregroundStyle(Theme.secondary)
                    }
                    if store.canLog, w.discipline.id != "rest" {
                        if w.state == .done {
                            // Logged: the session is finished. Missed and Move no
                            // longer apply; a small grey Adjust stays for a typo,
                            // and the Garmin numbers are offered only until they
                            // are in (his answers, 2026-09-21).
                            HStack(spacing: 10) {
                                if !garminIn(w, mapping) && !healthMatches.isEmpty {
                                    Button { logging = true } label: {
                                        HStack(spacing: 5) {
                                            Glyph(name: "icon-heart", size: 13)
                                            Text("Fill from Garmin")
                                        }
                                    }
                                    .settingsButton(tint: Theme.today)
                                    .accessibilityIdentifier("session-fill-from-garmin")
                                }
                                Spacer(minLength: 0)
                                // A button that looks like one, in the quiet grey:
                                // it is a correction, not the day's work (his ask, 2026-09-23).
                                // The pen lives on the What you did line (his pick). A session
                                // logged a moment ago has no figures yet — nothing to sit on —
                                // so there it stays here, and is never out of reach.
                                if Self.figures(w, mapping).isEmpty { penButton }
                                // 2.50 (T7): "Not done after all" (2.48, asks first) is the last, red entry of More.
                                moreMenu(w, mapping)
                            }
                        } else if store.offersChange(w) || hasMore(w) {
                            /*
                             * All four on one line, at one size — his screenshot of
                             * 22 September, the green button ringed and an arrow
                             * down to the row beneath it. A full-width button 60
                             * points tall took the whole screen's attention and
                             * left the other three reading as an afterthought.
                             *
                             * It keeps its colour, filled where the others are
                             * outlined, because it is still the one that finishes
                             * the session: same size is what he asked for, not the
                             * same weight. The planned length stays on it — that
                             * number is the promise that nothing is invented, and
                             * it is the whole reason one tap is safe. "Done as
                             * planned" shortens to "Done" only so that all four
                             * fit a 390-point screen without shrinking.
                             */
                            /*
                             * 2.53: Done is the biggest button and reads as one — the words "Mark done · 35m", no tick
                             * (a tick before "Done" read as "it is done already"). Log details beside it; Missed is the
                             * smaller one, in a calm grey (red is for alarm only). 2.61: those three are at the foot of the
                             * page (footBar). Here, equally wide: Change (Move · Swap · Shorten · Rest day, only for a session of today or later) and More.
                             */
                            HStack(spacing: 6) {
                                ChangeButton253(workout: w, style: .half)
                                moreMenu(w, mapping, wide: true)
                            }
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        }
                    } else {
                        // A rest day, or a plan that cannot be logged from here: More alone.
                        if hasMore(w) { HStack { Spacer(minLength: 0); moreMenu(w, mapping) } }
                    }
                    #if DEBUG
                    // Picture: AMSWS_SESSION_MORE=1 lays More's entries out on the page (a menu cannot be opened by a switch).
                    if ProcessInfo.processInfo.environment["AMSWS_SESSION_MORE"] != nil {
                        VStack(alignment: .leading, spacing: 8) { moreEntries(w, mapping) }
                            .buttonStyle(.bordered).controlSize(.small).tint(Theme.plan)
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
                            .accessibilityElement(children: .contain)
                            .accessibilityIdentifier("session-more-picture")
                    }
                    #endif

                    // 2.49: what he did to this session today, and its Undo (the same line as on Today).
                    SessionActionLine(key: key).id("session-action")

                    // "How hard was it?" — where the Done button was, until it
                    // is answered. One tap writes the plan's own Effort column;
                    // unanswered it simply waits here, with no reminder.
                    if store.canLog, w.state == .done, w.discipline.id != "rest",
                       mapping.columns["rpe"] != nil, Stats.actualsOf(w, mapping).rpe == 0 {
                        HowHardCard { store.setEffort(w, $0) }
                    }

                    // 2.53: grey, never red. A day that passed without a mark is missed too, and says so.
                    // 2.61: right after the tap the line with Undo says it already.
                    if w.missed, !saidMissed {
                        Text("Marked missed").font(.headline).foregroundStyle(Theme.missed)
                            .accessibilityIdentifier("session-marked-missed")
                    } else if !w.missed, w.look(store) == .missed {
                        Text("Missed \u{00B7} the day passed without a mark").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.missed)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("session-passed")
                    }

                    if !done { figuresBlock(w, mapping) }
                    /*
                     * What he wrote sits with what he did, above the pictures —
                     * his arrow, same screenshot. Under the photographs it came
                     * after the strip, the two buttons and the line about where
                     * pictures are kept, which put three unrelated things between
                     * the session's numbers and his own words about them.
                     */
                    // 2.83: on a done session the note stands in the box "Your notes on this session", at this same place.
                    let notesBox = w.state == .done && w.discipline.id != "rest"
                    if notesBox {
                        SessionNotesBlock(workout: w, mapping: mapping).id("notes-block")
                    } else if let notes = w.results["notes"]?.text, !notes.isEmpty {
                        // Always in full: without fixedSize the last line of a long
                        // note was cut to "It was ver…" (screen walk, 2026-09-22).
                        Text(notes).font(.body).foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
                    }

                    // 2.57: Add photo and Change order are on the page itself, right under what he did and wrote.
                    PhotoStrip(owner: PhotoOwner(w), canAdd: w.discipline.id != "rest", onCovered: { photosCovered = $0 })

                    if w.state == .done, w.discipline.id != "rest" { DoneSessionGarmin(workout: w, mapping: mapping) }
                    if done {
                        Button { withAnimation(.easeInOut(duration: 0.15)) { planOpen.toggle() } } label: {
                            HStack {
                                Text("The plan").font(.headline).foregroundStyle(Theme.text)
                                Spacer(minLength: 0)
                                Image(systemName: planShown ? "chevron.down" : "chevron.right").foregroundStyle(Theme.plan)
                            }
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityValue(planShown ? "Open" : "Folded")
                        .accessibilityIdentifier("session-plan-fold")
                        if planShown { planTop(w, mapping); planText(w, mapping) }
                    }
                    SessionLadderLabel(showsState: w.dayKey >= store.today)
                    Color.clear.frame(height: 1).id("page-end")
                }
                .padding(16)
            } else {
                Text("This session is no longer in the plan.").foregroundStyle(Theme.secondary).padding(32)
            }
        }
        // 2.61 (his pick): Mark done, Log details and Missed stay at the foot of the page, however long the plan is.
        .safeAreaInset(edge: .bottom, spacing: 0) { footBar }
        // Logged or marked missed: the page goes to what it has to say about it (the figures on top; the line with Undo).
        .onChange(of: store.workout(key)?.state == .done) { _, done in
            // Only after his own tap: a mark that arrives from the watch or iCloud never moves the page under him.
            if done, byHim { byHim = false; withAnimation { proxy.scrollTo("page-top", anchor: .top) } }
        }
        .onChange(of: store.workout(key)?.missed ?? false) { _, missed in
            guard missed else { return }
            DispatchQueue.main.async { withAnimation { proxy.scrollTo("session-action", anchor: .center) } }
        }
        .background(Theme.bg.ignoresSafeArea())
        #if DEBUG
        .task {
            // Picture: AMSWS_SESSION_SCROLL=1 scrolls to the notes block, =end to the bottom.
            guard let w = ProcessInfo.processInfo.environment["AMSWS_SESSION_SCROLL"] else { return }
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            proxy.scrollTo(w == "end" ? "page-end" : "notes-block", anchor: w == "end" ? .bottom : .top)
        }
        #endif
        }
        .navigationBarTitleDisplayMode(.inline)
        // 2.50 (T7): "Send" left the top bar for More ("Send…"); the same question follows.
        .sheet(item: $moreSheet) { sheet in moreSheetView(sheet) }
        .fullScreenCover(isPresented: $poolOpen) {
            if let w = store.workout(key) {
                PoolCardView(title: w.title.bikeWords, set: w.swimSet, close: { poolOpen = false })
            }
        }
        .sheet(item: $zoneAsk) { ask in ZoneSheet(ask: ask).environmentObject(store) }
        .task(id: key) {
            guard let w = store.workout(key),
                  HealthImport.shared.inUse || ProcessInfo.processInfo.environment["AMSWS_FAKE_HEALTH"] != nil else { return }
            let all = await HealthImport.shared.workouts(on: w.dayKey)
            let sport = w.discipline.id
            healthMatches = all.filter { sport == "other" || sport == "brick" || $0.sport == sport || (sport == "run" && $0.sport == "walk") }
        }
        .onAppear { if ReminderCentre.shared.takeLogForm(for: key) { logging = true } }
        .sheet(isPresented: $logging, onDismiss: { byHim = false }) {   // cancelled: a later mark of the watch must not move the page
            if let w = store.workout(key), let mapping = store.mapping {
                LogFormView(workout: w, mapping: mapping).environmentObject(store)
            }
        }
        .sheet(isPresented: $changing) {
            if let d = store.draft(of: key) {
                SessionEditView(key: key, draft: d, onRemoved: {
                    // The session no longer exists: leave its page too.
                    DispatchQueue.main.async { leave() }
                }).environmentObject(store)
            }
        }
        // 2.53: the one Change sheet (Move · Swap · Shorten · Rest day). Only the picture switch AMSWS_MOVE opens it from
        // here; AMSWS_MOVE=swap|shorten|rest opens it on that choice.
        .sheet(isPresented: $moving) {
            if let w = store.workout(key) {
                ChangeSheet253(workout: w, start: Self.debugChangeKind).environmentObject(store)
            }
        }
        .changeSheet253(door)   // on the page, not on the button: the button goes when the session becomes a rest day
        .alert("Take this session back to not done?", isPresented: $askingNotDone) {
            Button("Not done after all", role: .destructive) {
                if let w = store.workout(key) { store.notDone(w) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            // Fix round 3 (finding 3): a session the watch brought back turns into rest again, and the question says so.
            Text(store.broughtBack(key) ? "It came back because your watch recorded it. Not done after all removes its logged numbers and makes it rest again. To correct a number, use Log details instead."
                 : store.planLivesHere ? "Its logged time, distance, effort and heart rate are removed. Your note stays."
                                     : "Its logged time, distance, effort, heart rate and note are removed.")
        }
        #if DEBUG
        .onAppear {
            if ProcessInfo.processInfo.environment["AMSWS_LOGFORM"] != nil { logging = true }
            if ProcessInfo.processInfo.environment["AMSWS_MOVE"] != nil { moving = true }
            if ProcessInfo.processInfo.environment["AMSWS_EDIT"] == "1" { changing = true }
            if ProcessInfo.processInfo.environment["AMSWS_ZONE"] != nil, let w = store.workout(key) { zoneAsk = ZoneAsk(intensity: w.planned.intensity, sport: w.discipline.id) }
            // Was NoGymEntry's own switch; the entry now lives in More unless away without a gym.
            if ProcessInfo.processInfo.environment["AMSWS_NOGYM"] != nil, let w = store.workout(key), w.discipline.id == "strength",
               !noGymFirstChoice(w) { moreSheet = .noGym }
        }
        #endif
    }

    // MARK: - 2.61: the parts of the page

    /* He marked it missed today, on this device: the line with Undo stands on the page. */
    private var saidMissed: Bool {
        TodayActionLog.shared.actions.contains { $0.kind == .missed && $0.subject == key && $0.day == store.today }
    }

    @ViewBuilder private var footBar: some View {
        if let w = store.workout(key), let mapping = store.mapping, store.canLog, w.discipline.id != "rest", w.state != .done {
            // The largest text sizes: under each other, so no word is cut.
            let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 6))
            row {
                if let planned = Plan.plannedSeconds(w, mapping), planned > 0 {
                    Button {
                        byHim = true; store.logAsPlanned(w)
                    } label: {
                        Text("Mark done \u{00B7} \(formatDuration(planned))")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 30)
                    }
                    .buttonStyle(.borderedProminent).tint(Theme.mainButton)
                    // Space = this button, but only while nothing is laid over the page: a space typed
                    // in a box on a sheet must never log the session.
                    .keyboardShortcut(spaceLogs ? KeyboardShortcut(.space, modifiers: []) : nil)
                    .accessibilityIdentifier("session-done-as-planned")
                }
                Button { byHim = true; logging = true } label: {
                    HStack(spacing: 5) {
                        if !healthMatches.isEmpty { Glyph(name: "icon-heart", size: 13) }
                        Text(w.missed ? "Log it after all" : "Log details")
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 30)
                }
                .buttonStyle(.bordered).tint(Theme.today)
                .accessibilityIdentifier("session-log-details")
                if !w.missed {
                    // 2.61 (his pick): one tap; the line on the page offers Undo.
                    Button { byHim = false; store.markMissed(w) } label: { Text("Missed").font(.footnote.weight(.semibold)) }
                    .buttonStyle(.bordered).controlSize(.small).tint(Theme.missed)
                    .accessibilityIdentifier("session-missed")
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(Theme.bg)
            // The same soft fade as above Save: a box running under it reads as "more below".
            .background(alignment: .top) {
                LinearGradient(colors: [Theme.bg.opacity(0), Theme.bg], startPoint: .top, endPoint: .bottom)
                    .frame(height: 20).offset(y: -20).allowsHitTesting(false)
            }
        }
    }

    /* What the session is for, and its length, distance, zone and block. */
    @ViewBuilder private func planTop(_ w: Workout, _ mapping: Mapping) -> some View {
        // 2.50 (T15): ONE "Why:" line — the plan's own purpose joined with the app's reason.
        SessionWhyLine(workout: w, purpose: Self.purposeText(w))
        FlowRow(spacing: 6) {
            if let s = Plan.plannedSeconds(w, mapping), s > 0 {
                Pill(text: formatDuration(s)).accessibilityIdentifier("session-length")
            }
            if let d = w.planned.distanceRaw { Pill(text: jsNumberString(d) + " " + mapping.units.distance) }
            if !w.planned.intensity.isEmpty {
                if store.zones != nil {
                    // What Z2 means for him this season — the zones sheet, one tap away.
                    Button { zoneAsk = ZoneAsk(intensity: w.planned.intensity, sport: w.discipline.id) } label: {
                        ZonePill(text: w.planned.intensity, sport: w.discipline.id)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("zone-pill")
                } else {
                    Pill(text: w.planned.intensity)
                }
            }
            RunPowerPill(workout: w)
            // 2.57 (his ask): "This block" left More. The block's name is the pill; a tap says what it is for.
            if w.discipline.id != "rest", let block = CoachBlocks.block(store, on: w.dayKey) {
                Button { moreSheet = .block(block) } label: {
                    HStack(spacing: 5) {
                        Text(block.title)
                        Image(systemName: "chevron.right").imageScale(.small)
                    }
                    .font(.footnote.weight(.semibold)).foregroundStyle(.white)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(Theme.seasonFill))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("session-block-intro")
                .accessibilityLabel("This block: \(block.title), what it is for")
                // 2.73: the plan's own name again only when the block is another one (an easy week or the race week inside a phase).
                if !w.phase.isEmpty, BlockIntro.shortName(w.phase).caseInsensitiveCompare(block.name) != .orderedSame { Pill(text: w.phase) }
            } else if !w.phase.isEmpty { Pill(text: w.phase) }
            AwayChip(workout: w)
        }
    }

    /* The plan's own words, and what goes with them. */
    @ViewBuilder private func planText(_ w: Workout, _ mapping: Mapping) -> some View {
        // 2.73: the name above is short; the plan's whole name stands here, so no instruction is lost.
        // Not when the plan's own words below (or the Why line above) already are that name.
        let whole = CardWords256.title(w.title.bikeWords, sport: w.discipline.label).trimmingCharacters(in: .whitespacesAndNewlines)
        if ShortName273.short(whole, sport: w.discipline.label) != whole, !w.sections.contains(where: { $0.text.contains(w.title) }) {
            VStack(alignment: .leading, spacing: 6) {
                Text("WHAT TO DO").font(.caption.weight(.bold)).tracking(0.6).foregroundStyle(Theme.secondary)
                Text(whole).font(.body).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("session-full-name")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        }
        // The plan's "Purpose" block is in the Why line above (T15), so it is not said twice.
        ForEach(Array(w.sections.filter { !SessionWhy.isWhyHeading($0.label) }.enumerated()), id: \.offset) { _, section in
            VStack(alignment: .leading, spacing: 6) {
                Text(section.label.bikeWords.uppercased()).font(.caption.weight(.bold)).tracking(0.6)
                    .foregroundStyle(Theme.secondary)
                Text(section.text.bikeWords).font(.body).foregroundStyle(Theme.text)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        }

        // Two calm lines of general habit: fuel on a session still to do; protein on a to-do or done strength session.
        if w.state != .done, !w.missed, let fuel = SessionAdvice.fuelLine(for: w, mapping) {
            Text(fuel).font(.footnote).foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("session-fuel")
        }
        if let protein = SessionAdvice.proteinLine(for: w) {
            Text(protein).font(.footnote).foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("session-protein")
        }
        if w.state != .done, !w.missed, let plan = SessionAdvice.intervalSteps(for: w, mapping) {
            GarminCard(plan: plan)
        }
    }

    @ViewBuilder private func figuresBlock(_ w: Workout, _ mapping: Mapping) -> some View {
        let figures = Self.figures(w, mapping)
        if !figures.isEmpty {
            HStack(alignment: .center, spacing: 8) {
                SectionHeading(text: "What you did")
                if store.canLog, w.state == .done { penButton }
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(figures, id: \.0) { label, value in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(value).font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(Theme.text)
                        Text(label).font(.caption).foregroundStyle(Theme.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
                }
            }
        }
    }

    // MARK: - 2.50 (T7): More

    /* What an entry of More opens as a sheet. */
    enum MoreSheet: Identifiable {
        case drills([DrillCard]), drillsAll, swimCheck, block(BlockSpan), noGym
        var id: String {
            switch self {
            case .drills: return "drills"
            case .drillsAll: return "drills-all"
            case .swimCheck: return "swim-check"
            case .block(let b): return "block-" + b.id
            case .noGym: return "nogym"
            }
        }
    }

    /* The plan's own purpose words (its "Purpose" / "Why" blocks), for the one Why line. */
    static func purposeText(_ w: Workout) -> String? {
        let words = w.sections.filter { SessionWhy.isWhyHeading($0.label) }.map(\.text)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return words.isEmpty ? nil : words.joined(separator: " ")
    }

    /* Away without a gym on this day: the no-gym card is the first choice and stays on the page (as NoGymEntry decides). */
    private func noGymFirstChoice(_ w: Workout) -> Bool {
        guard let p = AwayStore.current(today: store.today), p.contains(w.dayKey) else { return false }
        return Away.lacking(Away.need(sport: .strength, text: w.title), in: p) != nil
    }

    private func noGymMinutes(_ w: Workout, _ mapping: Mapping) -> Int {
        #if DEBUG
        if let v = ProcessInfo.processInfo.environment["AMSWS_NOGYM_MIN"], let n = Int(v) { return n }
        #endif
        return Int(((Plan.plannedSeconds(w, mapping) ?? 0) / 60).rounded())
    }

    /* 2.57: More shows only when it holds something (a plain run or ride still to do has nothing in it). */
    private func hasMore(_ w: Workout) -> Bool {
        let sport = w.discipline.id
        if sport == "swim" || (store.canLog && sport != "rest" && w.state == .done) { return true }
        if sport == "strength", !noGymFirstChoice(w) || neighbours.workoutsInstalled { return true }
        return !DrillCards.matches(in: Self.drillText(w), discipline: sport).isEmpty
    }
    private static func drillText(_ w: Workout) -> String { ([w.title] + w.sections.map(\.text)).joined(separator: " \n ") }

    /* ONE button with a word: every action of the page that is not Done, Log details or Missed. */
    private func moreMenu(_ w: Workout, _ mapping: Mapping, wide: Bool = false) -> some View {
        Group {
            if !hasMore(w) {
                EmptyView()
            } else if wide {
                // 2.53: an equal half of the row it shares with Change.
                Menu {
                    moreEntries(w, mapping)
                } label: {
                    Text("More").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 30)
                }
                .buttonStyle(.bordered).tint(Theme.plan)
            } else {
                Menu {
                    moreEntries(w, mapping)
                } label: {
                    Text("More")
                }
                .settingsButton(tint: Theme.plan)
                .fixedSize()
            }
        }
        .accessibilityIdentifier("session-more")
    }

    /*
     * The entries, in words, each with its old identifier. A missed session is gone for ever:
     * no Move (2.53: Move is in the Change button, which a missed or past session does not get). Destructive last, in red: "Not done after all" (it still asks first).
     */
    @ViewBuilder private func moreEntries(_ w: Workout, _ mapping: Mapping) -> some View {
        let sport = w.discipline.id
        // 2.57 (his ask, 25 December 2026): Edit the session is the pen beside the title, This block is the pill with its
        // name; Repeat, Save as favourite, Send it to somebody and Ask the Coach are gone from this page.
        Section {
            if sport == "swim" {
                Button("Pool card") { poolOpen = true }
                    .accessibilityIdentifier("pool-card-open")
            }
            coachEntries(w)
            if sport == "strength" {
                if !noGymFirstChoice(w) {
                    Button("No-gym version") { moreSheet = .noGym }
                        .accessibilityIdentifier("nogym-open")
                }
                if neighbours.workoutsInstalled {
                    Button("Open Workout Companion") { neighbours.openWorkouts() }
                        .accessibilityIdentifier("open-workouts")
                }
            }
        }
        if store.canLog, sport != "rest", w.state == .done {
            // 2.84 (his ask): "Marked from Garmin · Undo" was a panel on the page. On the day of the mark it stands here
            // in place of Not done after all: both take the session back, so only one of them shows.
            if GarminMarkToday.shows(w, store: store) {
                Section(GarminMark.line) {
                    Button("Undo") { if let now = store.workout(key) { store.notDone(now) } }
                        .accessibilityIdentifier("session-garmin-undo")
                }
            } else {
                Section {
                    Button("Not done after all", role: .destructive) { askingNotDone = true }
                        .accessibilityIdentifier("session-not-done")
                }
            }
        }
    }

    /* The drill cards its words name, the swim video check, and the block it belongs to (were CoachSessionRows). */
    @ViewBuilder private func coachEntries(_ w: Workout) -> some View {
        let sport = w.discipline.id
        let text = Self.drillText(w)
        let found = DrillCards.matches(in: text, discipline: sport)
        if !found.isEmpty {
            Button(DrillCards.rowWords(found)) { moreSheet = .drills(found) }
                .accessibilityIdentifier("session-drill-cards")
        } else if sport == "swim" && DrillCards.mentionsDrillsInGeneral(text) {
            Button("Drill cards: swim drills") { moreSheet = .drillsAll }
                .accessibilityIdentifier("session-drill-cards")
        }
        if sport == "swim" {
            Button("Swim video check") { moreSheet = .swimCheck }
                .accessibilityIdentifier("session-swim-check")
        }
    }

    @ViewBuilder private func moreSheetView(_ sheet: MoreSheet) -> some View {
        switch sheet {
        case .drills(let cards): DrillCardsSheet(cards: cards)
        case .drillsAll: DrillCardsSheet(cards: DrillCards.cards(of: .swim))
        case .swimCheck: NavigationStack { SwimCheckPage(inSheet: true) }.environmentObject(store)
        case .block(let b): BlockIntroSheet(block: b)
        case .noGym:
            if let w = store.workout(key), let mapping = store.mapping {
                NoGymCard(minutes: noGymMinutes(w, mapping))
            }
        }
    }

    /* The pen: one button, wherever it is shown. */
    private var penButton: some View {
        Button { logging = true } label: { Glyph(name: "icon-pen", size: 14) }
            .settingsButton(tint: Theme.secondary)
            .accessibilityIdentifier("session-adjust")
            .accessibilityLabel("Adjust logged data")
    }

    /*
     * Are the Garmin numbers in? Yes if this phone saw them used in the form,
     * or — so it also holds on a new phone, or after logging in Excel — if the
     * recorded time matches a workout from Health within a minute and, where
     * the watch measured a distance, the recorded distance matches it too.
     */
    private func garminIn(_ w: Workout, _ mapping: Mapping) -> Bool {
        if HealthMark.used(w) { return true }
        guard let seconds = ShareText.actualSeconds(w, mapping) else { return false }
        let minutes = Int((seconds / 60).rounded())
        let km = Self.loggedKm(w, mapping)
        return healthMatches.contains { h in
            guard abs(Int((h.seconds / 60).rounded()) - minutes) <= 1 else { return false }
            guard let metres = h.metres, metres > 0 else { return true }
            guard let km else { return false }
            let watch = metres / 1000
            return abs(km - watch) <= max(0.02, watch * 0.02)
        }
    }

    /* The recorded distance in kilometres: the waiting log first, then the sheet. */
    static func loggedKm(_ w: Workout, _ mapping: Mapping) -> Double? {
        if let p = w.pending {
            guard let raw = p.actualDistance,
                  let v = Double(raw.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)) else { return nil }
            return p.distanceUnit == "m" ? v / 1000 : v
        }
        guard let v = w.results["actualDistance"]?.number else { return nil }
        return mapping.units.distance == "m" ? v / 1000 : v
    }

    /* The recorded numbers, each in its own unit, only where the sheet holds one. */
    static func figures(_ w: Workout, _ mapping: Mapping) -> [(String, String)] {
        var out: [(String, String)] = []
        if let d = w.results["actualDuration"] {
            let seconds = d.number.flatMap { durationFromCell($0, mapping.units.duration) }
            out.append(("Duration", seconds.map(formatDuration) ?? d.text))
        }
        if let d = w.results["actualDistance"] { out.append(("Distance", d.text + " " + mapping.units.distance)) }
        if let p = w.results["avgPace"] {
            let label = w.discipline.id == "bike" ? "Speed" : (w.discipline.id == "swim" ? "Pace /100 m" : "Pace /km")
            out.append((label, p.text))
        }
        if let h = w.results["avgHr"] { out.append(("Heart rate", h.text + " bpm")) }
        if let h = w.results["maxHr"] { out.append(("Max heart rate", h.text + " bpm")) }
        if let e = w.results["rpe"] { out.append(("Effort", e.text + " / 10")) }
        return out
    }
}

/*
 * How to build an interval session once in the Garmin Connect app. One line
 * until it is opened; no account, no network. "Copy the steps" puts the plain
 * text on the clipboard.
 */
private struct GarminCard: View {
    let plan: IntervalPlan
    @State private var open = false
    @State private var copied = false

    init(plan: IntervalPlan) {
        self.plan = plan
        #if DEBUG
        _open = State(initialValue: ProcessInfo.processInfo.environment["AMSWS_GARMIN"] == "1")
        #endif
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                // The whole heading, never cut: it takes a second line before the button gives way.
                Text("Build it like this in Garmin Connect").font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(open ? "Hide the steps" : "Show the steps") { open.toggle() }
                    .settingsButton(tint: Theme.today)
                    .fixedSize()
                    .accessibilityIdentifier("garmin-card")
            }
            if open {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(SessionAdvice.garminLines(for: plan).enumerated()), id: \.offset) { _, line in
                        Text(line).font(.footnote).foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Text(SessionAdvice.garminTemplateLine).font(.footnote).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button(copied ? "Copied" : "Copy the steps") {
                    UIPasteboard.general.string = SessionAdvice.garminText(for: plan)
                    copied = true
                }
                .settingsButton(tint: Theme.today)
                .accessibilityIdentifier("garmin-copy")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
    }
}

/*
 * 2.42: "Ask the Coach" on a session's page. Opens the Coach (tab on the
 * iPhone, side row on iPad and Mac) with ready questions for this session.
 * Shown only while Claude is on: never a button that leads nowhere.
 */
struct AskCoachButton: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var client = ClaudeClient.shared
    let workout: Workout
    let mapping: Mapping

    var body: some View {
        if workout.discipline.id != "rest", client.isOn || ClaudeKey.isFake {
            Button {
                CoachModel.shared.open(focus: Self.focus(workout, mapping, today: store.today))
            } label: {
                HStack(spacing: 6) {
                    Glyph(name: "icon-walk", size: 16)
                    Text("Ask the Coach")
                }
            }
            .settingsButton(tint: Theme.coach)
            .accessibilityIdentifier("session-ask-coach")
        }
    }

    static func focus(_ w: Workout, _ mapping: Mapping, today: String) -> CoachFocus {
        let state = CoachAsk.state(day: w.dayKey, today: today, done: w.state == .done, missed: w.missed)
        let minutes = Plan.plannedSeconds(w, mapping).map { Int(($0 / 60).rounded()) }
        let about = CoachAsk.about(key: w.key, day: w.dayKey, sport: w.discipline.label, plannedMinutes: minutes,
                                   zone: w.planned.intensity, state: state, figures: SessionView.figures(w, mapping))
        return CoachFocus(key: w.key, label: CoachAsk.label(sport: w.discipline.label, day: w.dayKey), about: about, state: state)
    }
}

/* On a session of today or later while he is sick: one line saying training is paused (2.56: Not well itself is on Today only). */
struct SessionLadderLabel: View {
    @ObservedObject private var keeper = SuggestionKeeper.shared
    var showsState = false

    var body: some View {
        if showsState, keeper.sick != nil {
            Text(RuleBookWords.sickWords).font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                .accessibilityIdentifier("session-ladder")
        }
    }
}
