import SwiftUI
import AMSIcons

/*
 * 2.50 (his pick T2): the mark of a tab (iPhone) or a side-list row (iPad, Mac) shows its page, not a sport.
 * Today = the today mark, Sessions = a list, Body = the heart with a pulse line, Coach = a person,
 * Progress = bars, Settings = a gear, Plan = the plan mark.
 * Names starting "icon-" are the app's own drawings (Glyph); "control-" and "app-" are marks of the shared icon
 * library that Glyph does not list. Each takes the colour around it.
 */
struct TabMark: View {
    let name: String
    var size: CGFloat = 24

    /*
     * The Coach's mark. A chat bubble (the library's `textMessage`) is wanted; the pinned revision of the icon
     * package does not hold it yet, so the closest mark it has stands in: a head and shoulders in a ring.
     * When the package is moved on, this one line changes to "app-textMessage" and its case below is added.
     */
    static let coach = "app-person"

    var body: some View {
        switch name {
        case "control-list":
            ControlMarkView(.list, size: size).modifier(OneImage())
        case "control-settings":
            ControlMarkView(.settings, size: size).modifier(OneImage())
        case "app-person":
            AppMarkView(.person, size: size).modifier(OneImage())
        default:
            Glyph(name: name, size: size)
        }
    }

    /* One element for VoiceOver and the screen tests, as Glyph is. */
    private struct OneImage: ViewModifier {
        func body(content: Content) -> some View {
            content.accessibilityElement().accessibilityAddTraits(.isImage)
        }
    }
}
