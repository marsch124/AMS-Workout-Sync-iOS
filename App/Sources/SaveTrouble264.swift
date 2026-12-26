import SwiftUI
import WorkoutCore

/*
 * 2.64: something he did that could not be written on this device is said on Today, and goes by itself
 * once it is written. Before, a log on a full device looked done until the app was closed, and a
 * diary answer, a break or a chat line was lost without a word.
 */
@MainActor
final class SaveTrouble264: ObservableObject {
    static let shared = SaveTrouble264()
    @Published private(set) var open: Set<String> = []

    init() {
        #if DEBUG
        if ProcessInfo.processInfo.environment["AMSWS_SAVE_TROUBLE"] != nil { open = ["your log"] }   // for the picture and the screen test
        #endif
    }

    /* Set by Store: writes the waiting log again. */
    var logAgain: (() -> Void)?
    private var trying: Task<Void, Never>?

    /* Every 20 seconds while the app is open, whatever page is on screen, until all is written. */
    func keepTrying() {
        guard trying == nil, !open.isEmpty else { return }
        trying = Task { [weak self] in
            while let self, !self.open.isEmpty {
                try? await Task.sleep(nanoseconds: 20_000_000_000)
                if self.open.contains("your log") { self.logAgain?() }
                if self.open.contains("your diary") { Diary.shared.saveAgain() }
                if self.open.contains("your breaks and answers") { SuggestionKeeper.shared.saveAgain() }
                if self.open.contains("your Coach chat") { CoachModel.shared.saveAgain() }
            }
            self?.trying = nil
        }
    }

    func report(_ what: String, saved: Bool) {
        if saved { if open.contains(what) { open.remove(what) } } else if !open.contains(what) { open.insert(what) }
        keepTrying()
    }

    var words: String? {
        guard !open.isEmpty else { return nil }
        return "Not saved yet on this \(Device.word): \(open.sorted().joined(separator: ", ")). Free some room and keep the app open until this line is gone."
    }
}

struct SaveTroubleCard264: View {
    @ObservedObject private var trouble = SaveTrouble264.shared

    var body: some View {
        if let words = trouble.words {
            VStack(alignment: .leading, spacing: 6) {
                Label("Not saved yet", systemImage: "exclamationmark.triangle.fill").font(.headline).foregroundStyle(Theme.danger)
                Text(words).font(.subheadline).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.danger, lineWidth: 2))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("save-trouble")
        }
    }
}
