import Foundation

/*
 * 2.48: a file of his that could not be read is never written over.
 *
 * Photos' list, the diary and the Coach chat each started EMPTY when their file was there but could not
 * be read or understood (cut short, written by a newer version), and the next save then wrote that empty
 * state over the file. Now such a file is first put aside beside the original under a dated name
 * ("diary-unreadable-2026-12-14-071200.json"), kept for rescue; if even that fails, nothing is written.
 * The shelf has done the same since round 28 (ShelfStore.load).
 */
enum KeptFile {
    /* True when the file is out of the way (or was never there), so a new one may be written. */
    static func putAside(_ url: URL, readsNow: (Data) -> Bool) -> Bool {
        guard FileManager.default.fileExists(atPath: url.path) else { return true }
        // The first read may have failed only for a moment (the device still locked, the file busy).
        // A file that reads fine now is good: it is neither put aside nor written over in this run.
        if let data = try? Data(contentsOf: url), readsNow(data) { return false }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd-HHmmss"
        let ext = url.pathExtension
        let name = url.deletingPathExtension().lastPathComponent + "-unreadable-" + f.string(from: Date()) + (ext.isEmpty ? "" : "." + ext)
        let aside = url.deletingLastPathComponent().appendingPathComponent(name)
        return (try? FileManager.default.moveItem(at: url, to: aside)) != nil
    }
}
