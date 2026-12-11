import SwiftUI
import WorkoutCore

/*
 * The way back after illness, drawn as a staircase while a return is running.
 * The steps are the rule book's own (ReturnLadder, from RuleBook.ladderStep):
 * rest, two easy days, week 1, week 2, back on the plan. The step he is on is
 * filled green; the steps done carry the tick (done, as everywhere); the steps ahead
 * carry their number in a green ring (2.43; were pale). Nothing here changes his plan.
 */
struct ReturnLadderCard: View {
    @ObservedObject private var keeper = SuggestionKeeper.shared
    /* On Today the card follows the grey ladder line; on the illness page it is shown whenever a return runs. */
    var onToday = false
    /* The page spaces its rows this far apart; an empty card takes none of it. */
    var gap: CGFloat = 14

    var body: some View {
        let stairs = current()
        if stairs.isEmpty {
            Color.clear.frame(height: 0).padding(.top, -gap).accessibilityHidden(true)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text("THE WAY BACK")
                    .font(.caption.weight(.bold)).tracking(0.8)
                    .foregroundStyle(Theme.today)
                Text(ReturnLadder.intro(stairs))
                    .font(.footnote).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("return-ladder-intro")
                if let now = stairs.first(where: { $0.state == .current }) {
                    Text(ReturnLadder.todayLine(now.step))
                        .font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("return-ladder-today")
                }
                ForEach(stairs) { stair in row(stair) }
                if onToday, stairs.contains(where: { $0.state == .current && $0.step == .rest }) {
                    Text("Felt well again? Tap the Unwell face above, then I'm ill, and set Symptom-free since. The next steps then get their dates.")
                        .font(.caption).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
            // 2.43: a green rim so the card stands out from the page at night.
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.today.opacity(0.55), lineWidth: 1))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("return-ladder")
        }
    }

    private func current() -> [ReturnLadder.Stair] {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_LADDER"] != nil {
            // Invented: ill nine days ago, symptom-free three days ago, so today is step 2 (the two easy days).
            let today = keeper.today
            let h = RBHealthTaps(illSince: PlanView.addDays(today, -9), illness: .belowNeck,
                                 symptomFreeSince: PlanView.addDays(today, -3))
            return ReturnLadder.stairs(health: h, settings: RuleBookSettings(), today: today)
        }
        #endif
        guard keeper.readable else { return [] }
        if onToday {
            let step = keeper.ladder.step
            guard keeper.ladderStatus != nil || step == .back else { return [] }
        }
        return ReturnLadder.stairs(health: keeper.keep.health, settings: keeper.keep.settings, today: keeper.today)
    }

    private func when(_ s: ReturnLadder.Stair) -> String {
        if s.state == .current, !s.from.isEmpty, s.to.isEmpty { return "now, since " + Dates.short(s.from) }
        if !s.from.isEmpty, !s.to.isEmpty { return Dates.short(s.from) + " \u{2013} " + Dates.short(s.to) }
        if !s.from.isEmpty { return "from " + Dates.short(s.from) }
        if let d = s.days { return d == 1 ? "1 day" : "\(d) days" }
        return ""
    }

    /* 2.43: numbered steps, no staircase shift. Now = filled green, done = tick, still to come = green ring. */
    private func row(_ s: ReturnLadder.Stair) -> some View {
        let isNow = s.state == .current
        // On the filled step: white by day, dark ink by night (white on the bright night green was hard to read).
        let onGreen = Color.dynamic(light: 0xffffff, dark: 0x062319)
        let ink = isNow ? onGreen : Theme.text
        let sub = isNow ? onGreen : Theme.text.opacity(0.8)
        return HStack(alignment: .top, spacing: 10) {
            ZStack {
                switch s.state {
                case .done:
                    Circle().fill(Theme.today)
                    Glyph(name: "icon-check", size: 11).foregroundStyle(Color.white)
                case .current:
                    Circle().fill(onGreen)
                    Text("\(s.number)").font(.caption.weight(.bold)).foregroundStyle(Theme.today)
                case .ahead:
                    Circle().strokeBorder(Theme.today, lineWidth: 1.5)
                    Text("\(s.number)").font(.caption.weight(.bold)).foregroundStyle(Theme.today)
                }
            }
            .frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(s.title).font(.subheadline.weight(.semibold)).foregroundStyle(ink)
                    Spacer(minLength: 4)
                    Text(when(s)).font(.caption.weight(isNow ? .bold : .regular)).foregroundStyle(sub)
                }
                Text(s.words).font(.footnote).foregroundStyle(sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(isNow ? Theme.today : Theme.today.opacity(s.state == .done ? 0.20 : 0.13)))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("return-step-\(s.number)")
    }
}
