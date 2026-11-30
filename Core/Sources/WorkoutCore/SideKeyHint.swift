import Foundation

/*
 * 2.26 (his pick, 30 Nov 2026, option 2): while ⌘ is held, each side-list row shows the key that opens it,
 * faint grey at the row's end. The number is the row's place, the same as its keyboard shortcut.
 */
public enum SideKeyHint {
    /* "⌘1" for the first row … "⌘7" for the seventh; nothing past 9 (there is no ⌘10). */
    public static func label(row index: Int) -> String? {
        guard (0..<9).contains(index) else { return nil }
        return "\u{2318}\(index + 1)"
    }
}
