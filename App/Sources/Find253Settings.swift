import SwiftUI
import WorkoutCore

/*
 * 2.53 lane "find" (his pick, 24 Dec 2026: "Five tabs, gear for Settings"). The iPhone's bar has
 * five tabs — Today · Sessions · Progress · Body · Coach — and Settings is the gear at the top right
 * of Today. It opens over Today, with the bar still below; Done (or any tab) closes it.
 *
 * Everything that used to pick the Settings tab now opens this door: the link
 * amsworkoutsync://settings, Today's "Connect Dropbox" chip, the DEBUG switch AMSWS_TAB=settings
 * (Core PhoneTabs253.landing says where each page name lands).
 */
@MainActor
final class SettingsDoor253: ObservableObject {
    static let shared = SettingsDoor253()
    @Published var open = false

    func show() { withAnimation(.easeInOut(duration: 0.2)) { open = true } }
    func close() { withAnimation(.easeInOut(duration: 0.2)) { open = false } }
}

/* The gear. Everyone knows it, so it carries no word; VoiceOver says "Settings". */
struct SettingsGear253: View {
    var body: some View {
        Button { SettingsDoor253.shared.show() } label: {
            TabMark(name: "control-settings", size: 24)
                .foregroundStyle(Theme.settings)
                .frame(width: 34, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Settings")
        .accessibilityIdentifier("today-settings")
    }
}

/*
 * The hook in Today's title row (TodayView.header, one line): "Key" and, on the iPhone, the gear.
 * The wide layout keeps Settings in its side list, so it gets the Key only.
 */
struct TodayTools253: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    private var wide: Bool { sizeClass == .regular && UIDevice.current.userInterfaceIdiom != .phone }

    var body: some View {
        HStack(spacing: 6) {
            KeyButton253(page: .today, tint: Theme.today, small: true)
            if !wide { SettingsGear253() }
        }
        .fixedSize()
    }
}

// MARK: - old version warning (his pick: "Old version warning")

extension PlanCloud {
    /* His devices as the version rule reads them. */
    var seen253: [DeviceVersions253.Seen] {
        var list = devices.map {
            DeviceVersions253.Seen(id: $0.id, kind: $0.kind, version: $0.appVersion, build: $0.build,
                                   lastMet: $0.lastMet, isThis: $0.id == Device.id)
        }
        #if DEBUG
        // Pictures: AMSWS_OLD_DEVICE=iPad:2.34 adds an invented iPad on 2.34, seen 19 days ago,
        // beside this device on its own version.
        if let raw = ProcessInfo.processInfo.environment["AMSWS_OLD_DEVICE"] {
            let parts = raw.split(separator: ":").map(String.init)
            let mine = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.53"
            if !list.contains(where: \.isThis) {
                list.append(.init(id: Device.id, kind: Device.word, version: mine, build: "1", lastMet: Date(), isThis: true))
            }
            list.append(.init(id: "debug-old", kind: parts.first ?? "iPad", version: parts.count > 1 ? parts[1] : "2.34",
                              build: "98", lastMet: Date().addingTimeInterval(-19 * 86400), isThis: false))
        }
        #endif
        return list
    }
}

/*
 * "Your iPad ran 2.34 when last seen, 18 Dec. Update it." — one line per device last seen on an older version than the newest
 * one seen. Nothing at all when every device is level. The orange circle is its one meaning: have a look.
 */
struct OldVersionLines253: View {
    @EnvironmentObject var store: Store
    var body: some View { Lines(cloud: store.cloud) }

    private struct Lines: View {
        @ObservedObject var cloud: PlanCloud
        var body: some View {
            let lines = DeviceVersions253.lines(cloud.seen253, now: Date())
            if !lines.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(lines, id: \.self) { line in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: "exclamationmark.circle").font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.coachWarning).accessibilityHidden(true)
                            Text(line).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                    }
                    Text("An older version can show the plan differently. Update it in TestFlight on that device.")
                        .font(.footnote).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("settings-old-version")
            }
        }
    }
}
