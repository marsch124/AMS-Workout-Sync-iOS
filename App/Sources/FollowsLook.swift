import SwiftUI
import UIKit

/*
 * 2.27: a page pushed inside a tab (Settings › iCloud was the one seen) kept the day look when the device turned to
 * night while it was open. The app's top screen hears the change, but the navigation layers inside it kept the old
 * look (seen 30 Nov 2026: top screen dark, every UIKitNavigationController below still light). So when the top
 * screen's look changes, every layer below it is told the new look directly. A layer that set its own look
 * (a photo page is always dark) is left alone: only layers still following the device, or told by this hook
 * before, are set.
 */
struct FollowsLook: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content.onChange(of: scheme) { _, now in
            LookPass.pass(now == .dark ? .dark : .light)
        }
    }
}

@MainActor
enum LookPass {
    /* The layers this hook has set, so a later change sets them again (weak: gone layers drop out). */
    private static let told = NSHashTable<UIViewController>.weakObjects()

    static func pass(_ style: UIUserInterfaceStyle) {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        for window in windows {
            guard let root = window.rootViewController else { continue }
            // The top screen keeps following the device, or it would stop hearing the next change.
            root.children.forEach { tell($0, style) }
            if let shown = root.presentedViewController { tell(shown, style) }
        }
    }

    private static func tell(_ vc: UIViewController, _ style: UIUserInterfaceStyle) {
        if vc.overrideUserInterfaceStyle == .unspecified || told.contains(vc) {
            vc.overrideUserInterfaceStyle = style
            told.add(vc)
        }
        vc.children.forEach { tell($0, style) }
        if let shown = vc.presentedViewController, shown.presentingViewController === vc { tell(shown, style) }
    }
}
