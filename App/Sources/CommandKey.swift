import SwiftUI
import UIKit
import GameController

/*
 * 2.26: is ⌘ held right now? Watched two ways, so it works whatever has focus, on the iPad with a keyboard and on
 * the Mac: every key press the app receives (TriApplication below), and Apple's GameController keyboard.
 * Let go, or the app goes to the background → false.
 * AMSWS_CMDHELD=1 shows it held, for the guide pictures.
 */
@MainActor
final class CommandKey: ObservableObject {
    static let shared = CommandKey()
    @Published private(set) var held = ProcessInfo.processInfo.environment["AMSWS_CMDHELD"] == "1"
    private let pinned = ProcessInfo.processInfo.environment["AMSWS_CMDHELD"] == "1"
    private var tokens: [NSObjectProtocol] = []

    private init() {
        guard !pinned else { return }
        UIApplication.watchCommandKey()
        let centre = NotificationCenter.default
        tokens.append(centre.addObserver(forName: .GCKeyboardDidConnect, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { CommandKey.shared.watch() }
        })
        tokens.append(centre.addObserver(forName: .GCKeyboardDidDisconnect, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { CommandKey.shared.set(false) }
        })
        tokens.append(centre.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { CommandKey.shared.set(false) }
        })
        watch()
    }

    private func watch() {
        guard let input = GCKeyboard.coalesced?.keyboardInput else { return }
        input.keyChangedHandler = { input, _, code, pressed in
            guard code == .leftGUI || code == .rightGUI else { return }
            // The press itself says down or up; the other ⌘ key may still be down.
            let other: GCKeyCode = code == .leftGUI ? .rightGUI : .leftGUI
            let down = pressed || (input.button(forKeyCode: other)?.isPressed ?? false)
            DispatchQueue.main.async { CommandKey.shared.set(down) }
        }
    }

    fileprivate func set(_ down: Bool) {
        if held != down { held = down }
    }
}

/*
 * Every key press the app receives passes UIApplication.sendEvent — ⌘ on its own too. SwiftUI uses its own
 * UIApplication class (an Info.plist NSPrincipalClass is ignored), so the base method is swapped once at start.
 */
extension UIApplication {
    static func watchCommandKey() {
        guard let original = class_getInstanceMethod(UIApplication.self, #selector(UIApplication.sendEvent(_:))),
              let mine = class_getInstanceMethod(UIApplication.self, #selector(UIApplication.tri_sendEvent(_:))) else { return }
        method_exchangeImplementations(original, mine)
    }

    @objc func tri_sendEvent(_ event: UIEvent) {
        if let presses = event as? UIPressesEvent {
            for press in presses.allPresses {
                guard let key = press.key else { continue }
                if key.keyCode == .keyboardLeftGUI || key.keyCode == .keyboardRightGUI {
                    let down = press.phase != .ended && press.phase != .cancelled
                    MainActor.assumeIsolated { CommandKey.shared.set(down) }
                } else if press.phase == .began {
                    // Another key: its flags say whether ⌘ is still down (catches a missed release).
                    let down = key.modifierFlags.contains(.command)
                    MainActor.assumeIsolated { CommandKey.shared.set(down) }
                }
            }
        }
        tri_sendEvent(event) // the original, after the swap
    }
}
