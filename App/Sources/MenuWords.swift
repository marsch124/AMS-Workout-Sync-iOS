import SwiftUI

/*
 * A menu entry with one of our own drawn icons. Before iOS 27 a menu draws no such icon, and an entry built
 * that way was not there at all for VoiceOver (found 25 Dec 2026 on iOS 26: the words showed, but the entry
 * could not be reached by name). There it is the words alone, which looks the same and can be read.
 */
struct MenuWords: View {
    let words: String
    let glyph: String

    var body: some View {
        if #available(iOS 27, *) {
            Label { Text(words) } icon: { Glyph(name: glyph, size: 18) }
        } else {
            Text(words)
        }
    }
}
