import SwiftUI
import UIKit
import WorkoutCore

/*
 * 2.24: the Home Screen actions (press and hold the app's icon). The items come from Core `HomeActions`, made from
 * the today note, and are set whenever that note is written (TodayNotePublisher). A tap hands the item's link to the
 * app's own link handling (amsworkoutsync://…), so it opens exactly what that link opens everywhere else —
 * including the guarded "done" link that Deck Mate uses.
 */
enum QuickActions {
    static func set(_ note: TodayNote) {
        guard !ProcessInfo.processInfo.isiOSAppOnMac else { return }
        let items = HomeActions.items(note: note).map { a in
            UIApplicationShortcutItem(type: a.kind, localizedTitle: a.title, localizedSubtitle: a.subtitle,
                                      icon: UIApplicationShortcutIcon(templateImageName: a.icon),
                                      userInfo: ["url": a.url as NSString])
        }
        if UIApplication.shared.shortcutItems != items { UIApplication.shared.shortcutItems = items }
    }

    /* A tap waiting for the app to come to the front (a cold start). */
    static var pending: URL?

    static func url(_ item: UIApplicationShortcutItem) -> URL? {
        (item.userInfo?["url"] as? String).flatMap(URL.init(string:))
    }

    static func openPending() {
        guard let url = pending else { return }
        pending = nil
        UIApplication.shared.open(url)
    }
}

final class QuickActionAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if let item = options.shortcutItem { QuickActions.pending = QuickActions.url(item) }
        let config = UISceneConfiguration(name: nil, sessionRole: session.role)
        config.delegateClass = QuickActionSceneDelegate.self
        return config
    }
}

final class QuickActionSceneDelegate: NSObject, UIWindowSceneDelegate {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        if let item = connectionOptions.shortcutItem { QuickActions.pending = QuickActions.url(item) }
    }

    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem,
                     completionHandler: @escaping (Bool) -> Void) {
        guard let url = QuickActions.url(shortcutItem) else { completionHandler(false); return }
        UIApplication.shared.open(url)
        completionHandler(true)
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        // A cold start: the views (and their link handling) are in place once the scene is active.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { QuickActions.openPending() }
    }
}
