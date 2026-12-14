import SwiftUI

/*
 * How the plan in iCloud stands on this device. Always shown as a dot WITH
 * its words — the dot alone never carries the meaning.
 */
enum SyncStatus: Equatable {
    case off                 // iCloud is off, or this device is not signed in
    case working             // on its way up or down
    case same(Date?)         // the same on all devices; when they last met
    case problem(String)     // the words say which
    case noted(Date, String) // the same on all devices, and a meeting took something out: the words say what (until he has looked)
    /* 2.49: all is joined on this device, but iCloud has not taken (or not yet brought) every file. The words say what; red once only he can set it right. */
    case waiting(String, needsYou: Bool)

    var words: String {
        switch self {
        case .off: return "iCloud is off"
        case .working: return "On its way"
        case .same: return "Same on all devices"
        case .problem(let why): return why
        case .noted(_, let words): return words
        case .waiting(let words, _): return words
        }
    }

    var tint: Color {
        switch self {
        case .off: return Theme.secondary
        case .working: return Theme.extraHour
        case .same, .noted: return Theme.today
        case .problem: return Theme.danger
        case .waiting(_, let needsYou): return needsYou ? Theme.danger : Theme.extraHour
        }
    }
}
