import SwiftUI
import WorkoutCore

/* "Note": a free note on a done session. Enter is a new line and never saves. */
struct SessionNoteSheet: View {
    let key: String
    /* The note as it stood when he began. */
    @State private var opened: String
    /* What he typed and what the page began with. False when the plan cannot take it just now: the page stays. */
    let save: (String, String) -> Bool
    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @State private var problem: String?
    /* Saved or cancelled: a last correction by the keyboard brings no draft back. */
    @State private var closing = false
    /* The page opened with words from last time that were never saved. */
    private let fromLastTime: Bool
    @FocusState private var writing: Bool

    init(key: String, now: String, save: @escaping (String, String) -> Bool) {
        self.key = key; self.save = save
        let draft = SessionNoteDraft.load(key)
        fromLastTime = draft != nil
        _opened = State(initialValue: draft?.opened ?? now)
        _text = State(initialValue: draft?.text ?? now)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 8) {
                if fromLastTime {
                    Text("Not saved last time. Save keeps these words, Cancel drops them.").font(.footnote).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("session-note-unsaved")
                }
                TextEditor(text: $text)
                    .focused($writing).font(.body).foregroundStyle(Theme.text)
                    .scrollContentBackground(.hidden).padding(8).frame(minHeight: 72)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface)).overlay(FieldEdge(radius: 12))
                    .accessibilityLabel("Note").accessibilityIdentifier("session-note-text")
                if ProcessInfo.processInfo.isiOSAppOnMac {
                    Text("Enter: new line \u{00B7} \u{2318} Enter: Save \u{00B7} Esc: Cancel").font(.footnote).foregroundStyle(Theme.secondary)
                }
                if let problem { Text(problem).font(.footnote).foregroundStyle(Theme.danger).fixedSize(horizontal: false, vertical: true) }
                Button { finish() } label: { Text("Save").font(.headline).frame(maxWidth: .infinity, minHeight: 44) }
                    .buttonStyle(.borderedProminent).tint(Theme.mainButton)
                    .keyboardShortcut(.return, modifiers: .command)
                    .accessibilityIdentifier("session-note-save")
            }
            .padding(16)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Note").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { closing = true; SessionNoteDraft.forget(key); dismiss() }.keyboardShortcut(.cancelAction) } }
        }
        // A pull down never throws away words he typed.
        .interactiveDismissDisabled(text != opened)
        .onChange(of: text) { _, new in if !closing { SessionNoteDraft.keep(SessionNoteDraft(opened: opened, text: new), key) } }
        .onAppear { writing = true }
    }

    private func finish() {
        if save(text, opened) { closing = true; SessionNoteDraft.forget(key); dismiss() } else {
            problem = "The plan cannot take a note on this \(Device.word) just now, so nothing was saved. Try again in a moment."
        }
    }
}
