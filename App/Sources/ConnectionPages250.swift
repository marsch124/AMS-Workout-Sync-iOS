import SwiftUI
import WorkoutCore

/*
 * 2.50 (T9) — every outside link is set up from Settings › Connections. Garmin, Claude, Apple Health,
 * Calendar and Dropbox no longer have rows of their own on Settings; a tap on a Connections row opens the
 * page that link's Settings row (or section) used to show. Garmin's and Claude's pages are unchanged;
 * Apple Health, Calendar and Dropbox were sections on the Settings page, so they get a plain page around
 * exactly the same controls.
 *
 * DEBUG: AMSWS_CONNECTIONS_PAGE=1 opens Connections; a tap on a row opens its page.
 */
@MainActor
enum ConnectionPages {
    /* The rows that open a page. Weather (its switch stays on Settings) and the notes (nothing to set) do not. */
    static func opens(_ id: String) -> Bool {
        ["garmin", "claude", "icloud", "health", "gym", "dropbox", "calendar", "reminders"].contains(id)
    }

    @ViewBuilder
    static func page(_ id: String) -> some View {
        switch id {
        case "garmin", "gym": GarminSettingsView()          // the gym folder is chosen on the Garmin page
        case "claude": ClaudeSettingsView()
        case "icloud": ICloudPage()
        case "health": HealthConnectionPage()
        case "dropbox": DropboxConnectionPage()
        case "calendar": CalendarConnectionPage()
        case "reminders": RemindersSettingsView()
        default: EmptyView()
        }
    }
}

/* The frame every Settings page has: the controls in a scroll view, the small centred title. */
private struct ConnectionPageFrame<Content: View>: View {
    let title: String
    let titleID: String
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                content
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 32)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(title)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(title).font(.headline).foregroundStyle(Theme.text).accessibilityIdentifier(titleID)
            }
        }
    }
}

/* Settings › Connections › Apple Health: what was the Apple Health section of Settings. */
struct HealthConnectionPage: View {
    var body: some View {
        ConnectionPageFrame(title: "Apple Health", titleID: "health-page-title") {
            HealthSettings()
        }
    }
}

/* Settings › Connections › Calendar: what was the Calendar section of Settings. */
struct CalendarConnectionPage: View {
    var body: some View {
        ConnectionPageFrame(title: "Calendar", titleID: "calendar-page-title") {
            if Device.isPhone {
                CalendarSettings()
            } else {
                // Written by the iPhone alone, into iCloud's calendars: it shows here already.
                SettingsRow(title: "Kept by your iPhone",
                            sub: "The Training calendar is written by your iPhone and appears in Calendar on this \(Device.word) through iCloud.")
                    .accessibilityIdentifier("calendar-on-iphone")
            }
        }
    }
}

/* Settings › Connections › Dropbox: what was the Dropbox section of Settings (iPhone only). */
struct DropboxConnectionPage: View {
    @EnvironmentObject var store: Store
    @State private var browsing = false
    @State private var connecting = false
    @State private var problem: String?

    var body: some View {
        ConnectionPageFrame(title: "Dropbox", titleID: "dropbox-page-title") {
            if Dropbox.shared.isConnected {
                // Disconnecting strands anything still waiting: it is kept
                // on the phone, but nothing can be sent until he connects
                // and picks the plan again. Say so before he presses it.
                let waiting = store.queue.count
                SettingsRow(title: Dropbox.shared.account.isEmpty ? "Connected" : Dropbox.shared.account,
                            sub: store.planLivesHere ? "Only needed for going back to Excel." : waiting == 0
                                ? "The app can read and write only the files you point it at."
                                : "The app can read and write only the files you point it at. \(waiting) entr\(waiting == 1 ? "y is" : "ies are") still waiting to be sent — disconnecting keeps them on this phone, but nothing goes to Dropbox until you connect and choose the plan again.",
                            action: ("Disconnect", {
                                Dropbox.shared.disconnect()
                                store.dropboxPath = nil
                            }), actionID: "dropbox-disconnect")
            } else if store.planLivesHere {
                SettingsRow(title: connecting ? "Connecting…" : "Not connected", sub: "Only needed for going back to Excel.",
                            action: ("Connect", { Task { await connect() } }), actionID: "dropbox-connect")
            } else {
                SettingsRow(title: "Not connected", sub: "Use Connect Dropbox in Settings, under Your plan.")
            }
            if let problem {
                Text(problem).font(.footnote).foregroundStyle(Theme.danger)
            }
        }
        .sheet(isPresented: $browsing) {
            DropboxBrowser(path: "") { file in
                browsing = false
                store.chooseDropbox(file)
            }
        }
    }

    /* The same as Settings' own Connect: sign in, then choose the workbook. */
    private func connect() async {
        connecting = true
        problem = nil
        do {
            _ = try await Dropbox.shared.connect()
            browsing = true
        } catch DropboxError.cancelled {
        } catch {
            problem = error.localizedDescription
        }
        connecting = false
    }
}
