import SwiftUI
import WorkoutCore

/*
 * The two questions, each answered with one tap.
 *
 *   "How do you feel?"   — Today, once a morning, six faces with a word each,
 *                          each in its own colour; Unwell also opens Stop sign and I'm ill.
 *   "How hard was it?"   — after Done, the numbers 1 to 10.
 *
 * Neither leads to advice. The first is kept on the phone; the second goes
 * into the plan's own Effort column.
 */

/*
 * One of the five faces. Apple's symbol set has a single face, the smiling
 * one, so all five are drawn here in its manner — a thin round line, two oval
 * eyes — and differ only in the mouth (his pick of 24 November 2026: "Faces
 * but Apple SF icons", then look 1 of the three ways round the missing
 * faces). Drawn on a 24-point grid and scaled.
 */
struct FaceMark: View {
    let feel: Feel
    var size: CGFloat = 26

    var body: some View {
        ZStack {
            FaceLines(feel: feel)
                .stroke(style: StrokeStyle(lineWidth: size * 1.55 / 24, lineCap: .round, lineJoin: .round))
            FaceEyes(feel: feel).fill()
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct FaceLines: Shape {
    let feel: Feel
    func path(in rect: CGRect) -> Path {
        let s = rect.width / 24
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * s, y: rect.minY + y * s) }
        var path = Path()
        path.addEllipse(in: CGRect(x: rect.minX + 2.8 * s, y: rect.minY + 2.8 * s, width: 18.4 * s, height: 18.4 * s))
        switch feel {
        case .unwell:
            // A wavy mouth: queasy rather than sad.
            path.move(to: p(7.8, 15.8))
            path.addQuadCurve(to: p(9.9, 15.8), control: p(8.85, 14.3))
            path.addQuadCurve(to: p(12, 15.8), control: p(10.95, 17.3))
            path.addQuadCurve(to: p(14.1, 15.8), control: p(13.05, 14.3))
            path.addQuadCurve(to: p(16.2, 15.8), control: p(15.15, 17.3))
        case .bad:
            path.move(to: p(7.9, 16.6))
            path.addCurve(to: p(12, 14), control1: p(8.8, 14.9), control2: p(10.2, 14))
            path.addCurve(to: p(16.1, 16.6), control1: p(13.8, 14), control2: p(15.2, 14.9))
        case .tired:
            // Eyes closed: two short lines where the others have ovals.
            path.move(to: p(7.6, 10)); path.addLine(to: p(10.2, 10))
            path.move(to: p(13.8, 10)); path.addLine(to: p(16.4, 10))
            path.move(to: p(8.7, 16))
            path.addCurve(to: p(12, 14.8), control1: p(9.7, 15.2), control2: p(10.8, 14.8))
            path.addCurve(to: p(15.3, 16), control1: p(13.2, 14.8), control2: p(14.3, 15.2))
        case .ok:
            path.move(to: p(8.4, 15.4)); path.addLine(to: p(15.6, 15.4))
        case .good:
            path.move(to: p(7.9, 14.2))
            path.addCurve(to: p(12, 16.8), control1: p(8.8, 15.9), control2: p(10.2, 16.8))
            path.addCurve(to: p(16.1, 14.2), control1: p(13.8, 16.8), control2: p(15.2, 15.9))
        case .great:
            path.move(to: p(7.2, 13.3)); path.addLine(to: p(16.8, 13.3))
            path.addCurve(to: p(12, 17.6), control1: p(16.4, 16), control2: p(14.6, 17.6))
            path.addCurve(to: p(7.2, 13.3), control1: p(9.4, 17.6), control2: p(7.6, 16))
            path.closeSubpath()
        }
        return path
    }
}

private struct FaceEyes: Shape {
    let feel: Feel
    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard feel != .tired else { return path }
        let s = rect.width / 24
        let y: CGFloat = feel == .great ? 9.3 : 9.7
        for x in [CGFloat(8.9), 15.1] {
            path.addEllipse(in: CGRect(x: rect.minX + (x - 0.95) * s, y: rect.minY + (y - 1.45) * s,
                                       width: 1.9 * s, height: 2.9 * s))
        }
        return path
    }
}

/*
 * The morning question. A tap on a face saves it at once; the card then stays
 * for "Anything to add?" — a few words that travel with the answer. Save keeps
 * them, Skip leaves any earlier comment as it was.
 *
 * Six faces since 2.35, each in its own colour (Theme.feel). Unwell is an
 * answer like the others; the page that holds the card also opens the
 * "Not well?" plate on it, so there is one place for both (his ask, 7 Dec 2026).
 *
 * Since 2.36 the card stays all day: once answered, and with the few words
 * saved or skipped, it is one slim row — the question and six small faces,
 * today's answer framed. A tap on a small face answers like a big one.
 */
struct FeelCard: View {
    /* Today's answer while he is changing it; nil the first time. */
    var current: Feel?
    /* The comment already given today, put in the field. */
    var note: String = ""
    /* Unwell is offered only where the plan lives in the app: Stop sign and I'm ill need it. */
    var showsUnwell = true
    /* Answered, and not adding words: one slim row instead of the whole card. */
    var slim = false
    let pick: (Feel) -> Void
    var saveNote: (String) -> Void = { _ in }
    var skip: () -> Void = {}
    /* A tap on the saved words under the slim row: the field comes back. */
    var editNote: () -> Void = {}

    @State private var text = ""
    @FocusState private var focused: Bool
    /* 2.49.5, his pick: once answered, the card folds to one thin line; Change opens the faces again. */
    @State private var unfolded = false

    private var faces: [Feel] {
        // An Unwell answer that came from another device stays in view even where it cannot be given.
        showsUnwell || current == .unwell ? Feel.allCases : Feel.moods
    }

    var body: some View {
        Group {
            if slim, let current, !unfolded { foldedRow(current) } else if slim { slimRow } else { whole }
        }
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .onAppear {
            text = note
            if !slim, current != nil, current != .unwell { focused = true }
        }
        .onChange(of: current) { old, new in
            // Unwell opens a page of its own: no keyboard under it.
            if old == nil, new != nil, new != .unwell { focused = true }
        }
        .onChange(of: slim) { _, small in
            // The card opens again for a few words: the saved ones are in the field.
            if small { focused = false; unfolded = false } else { text = note; if current != nil, current != .unwell { focused = true } }
        }
    }

    /*
     * 2.49.5: the answered card folded — today's face, its word, the start of his words,
     * and Change on the right. A tap anywhere on the line opens the six faces again.
     */
    private func foldedRow(_ feel: Feel) -> some View {
        Button { withAnimation(.easeInOut(duration: 0.15)) { unfolded = true } } label: {
            HStack(spacing: 8) {
                FaceMark(feel: feel, size: 18).foregroundStyle(Theme.feel(feel))
                Text(feel.spoken)
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                    .lineLimit(1).fixedSize()
                if !note.isEmpty {
                    Text("\u{201C}" + note + "\u{201D}")
                        .font(.footnote).foregroundStyle(Theme.secondary).lineLimit(1)
                }
                Spacer(minLength: 4)
                Text("Change").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.today)
            }
            .padding(.horizontal, 14).padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("feel-folded")
        .accessibilityLabel("Today: \(feel.spoken)" + (note.isEmpty ? "" : ", \(note)") + ". Change")
    }

    /* The whole day after the answer: the question and six small faces on one row. */
    private var slimRow: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Text("How do you feel?")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .accessibilityIdentifier("feel-question")
                HStack(spacing: 4) {
                    ForEach(faces) { f in
                        let hue = Theme.feel(f)
                        Button { pick(f); unfolded = false } label: {
                            FaceMark(feel: f, size: 19).foregroundStyle(hue)
                                .frame(width: 28, height: 28)
                                .background(RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(current == f ? hue.opacity(0.16) : Theme.surface))
                                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(current == f ? hue : Theme.border, lineWidth: 1.5))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(f.word)
                        .accessibilityIdentifier("feel-\(f.rawValue)")
                        .accessibilityLabel(f.word)
                        .accessibilityAddTraits(current == f ? .isSelected : [])
                    }
                }
                Spacer(minLength: 0)
            }
            if !note.isEmpty {
                Text("\u{201C}" + note + "\u{201D}")
                    .font(.footnote).foregroundStyle(Theme.secondary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture { editNote() }
                    .accessibilityIdentifier("feel-note-line")
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
    }

    private var whole: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("How do you feel?")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                .accessibilityIdentifier("feel-question")
            HStack(spacing: faces.count > 5 ? 5 : 6) {
                ForEach(faces) { f in
                    let hue = Theme.feel(f)
                    Button {
                        // Unwell opens a page: the keyboard, if up, goes down first.
                        if f == .unwell { focused = false }
                        pick(f)
                    } label: {
                        VStack(spacing: 2) {
                            FaceMark(feel: f).foregroundStyle(hue)
                            Text(f.word).font(.caption.weight(.semibold)).foregroundStyle(Theme.secondary)
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 7).padding(.bottom, 5)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(current == f ? hue.opacity(0.16) : Theme.surface))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(current == f ? hue : Theme.border, lineWidth: 1.5))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("feel-\(f.rawValue)")
                    .accessibilityLabel(f.word)
                }
            }
            if current != nil {
                Text("Anything to add?")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                    .padding(.top, 2)
                TextField("A few words, like slept badly or sore legs", text: $text, axis: .vertical)
                    .lineLimit(1...4)
                    .font(.subheadline)
                    .focused($focused)
                    .onChange(of: text) { _, new in if new.count > 200 { text = String(new.prefix(200)) } }
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.surface2))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.border, lineWidth: 1))
                    .accessibilityIdentifier("feel-note-field")
                HStack(spacing: 10) {
                    Button { saveNote(text.trimmingCharacters(in: .whitespacesAndNewlines)) } label: {
                        Text("Save").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.today))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("feel-note-save")
                    Button { skip() } label: {
                        Text("Skip").font(.subheadline).foregroundStyle(Theme.secondary)
                            .padding(.horizontal, 14).frame(minHeight: 36)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("feel-note-skip")
                }
            }
        }
        .padding(14)
    }
}

extension Feel {
    /* As a neighbour app's answer reads on its line: "Feeling good", "Feeling OK". */
    var spoken: String { "Feeling " + (self == .ok ? "OK" : word.lowercased()) }
}

/* The numbers 1 to 10, one tap. The words under it name three of them so the scale needs no memory. */
struct EffortRow: View {
    var tint: Color = Theme.today
    var idPrefix = "effort"
    let pick: (Int) -> Void

    var body: some View {
        VStack(spacing: 5) {
            HStack(spacing: 4) {
                ForEach(1...10, id: \.self) { n in
                    Button { pick(n) } label: {
                        Text("\(n)")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(tint)
                            .frame(maxWidth: .infinity, minHeight: 34)
                            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(tint, lineWidth: 1.5))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("\(idPrefix)-\(n)")
                    .accessibilityLabel("\(n) out of 10")
                }
            }
            HStack {
                Text("1 very easy")
                Spacer()
                Text("7 hard")
                Spacer()
                Text("10 all out")
            }
            .font(.caption).foregroundStyle(Theme.secondary)
        }
    }
}

/* "How hard was it?" on a session's or an extra's own page, until it is answered. */
struct HowHardCard: View {
    let pick: (Int) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("How hard was it?")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                .accessibilityIdentifier("how-hard-question")
            EffortRow(pick: pick)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
    }
}
