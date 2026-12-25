import Foundation
import os
import WorkoutCore

/*
 * 2.52: the Training tile on AMS Walk Through's Board. The content is in Core (WalkGlanceMaker, tested); this writes
 * it as `Documents/Glance/training.json` into Walk Through's iCloud container, off the main thread, only when the
 * content changed. Without iCloud or the container nothing is written (logged, never shown). Not on the Mac: there
 * the app often runs hidden all day for AMS Tria Menu and would only repeat what the iPhone already wrote.
 */
@MainActor
enum WalkGlanceWriter {
    static let container = "iCloud.com.schabbauer.AMSWalkThrough"
    static let fileName = "training.json"
    private static var last: WalkGlanceFile?
    private static let log = Logger(subsystem: "com.schabbauer.AMSWorkoutSync", category: "walk-glance")

    static func write(_ store: Store, note: TodayNote) {
        guard !ProcessInfo.processInfo.isiOSAppOnMac, let mapping = store.mapping else { return }
        let today = store.today
        let minutes = WalkGlanceMaker.minutesByDay(store.displayed, mapping, extras: store.allExtras,
                                                   from: PlanView.addDays(today, -6), to: today)
        // 2.54 (his pick, 25 Dec 2026): Today no longer asks "How do you feel?", so nothing waits for him here
        // and the tile on Walk Through's Board never lights up for it.
        let feelWaits = false
        let file = WalkGlanceMaker.make(note: note, minutesByDay: minutes, feelWaits: feelWaits)
        if let last, WalkGlanceMaker.sameContent(last, file) { return }
        guard let data = WalkGlanceMaker.encoded(file) else { return }
        let log = log
        Task.detached(priority: .utility) {
            guard let root = FileManager.default.url(forUbiquityContainerIdentifier: container) else {
                log.notice("Walk Through's iCloud container is not available; training.json not written")
                return
            }
            let dir = root.appendingPathComponent("Documents/Glance", isDirectory: true)
            do {
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                try data.write(to: dir.appendingPathComponent(fileName), options: .atomic)
                // Remembered only once written: after a failure (or no container) the next call tries again.
                await MainActor.run { WalkGlanceWriter.last = file }
            } catch {
                log.error("training.json not written: \(error.localizedDescription, privacy: .public)")
            }
        }
    }
}
