#if DEBUG
import UIKit

/*
 * Speed meter, DEBUG only: AMSWS_LAGPROBE=<seconds to wait> scrolls the page on screen down and up by itself and
 * writes how long the app was busy for each frame. A frame has 16.7 ms (8.3 ms on a 120 Hz iPhone).
 */
@MainActor
final class DebugLagProbe: NSObject {
    static let shared = DebugLagProbe()
    private var link: CADisplayLink?
    private weak var view: UIScrollView?
    private var busy: [Double] = []
    private var woke = CACurrentMediaTime()
    private var down = true
    private var turns = 0
    private var observer: CFRunLoopObserver?

    static func startFromEnvironment() {
        guard let raw = ProcessInfo.processInfo.environment["AMSWS_LAGPROBE"], let wait = Double(raw) else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) { shared.start() }
    }

    private func start() {
        pokes()
        guard link == nil, let sv = DebugScrollOffset.onScreen() else { Self.say("LAG no scroll view"); return }
        view = sv
        observer = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.afterWaiting.rawValue | CFRunLoopActivity.beforeWaiting.rawValue, true, 9_999_999) { [weak self] _, what in
            MainActor.assumeIsolated {
                guard let self else { return }
                if what == .afterWaiting { self.woke = CACurrentMediaTime() } else { self.busy.append((CACurrentMediaTime() - self.woke) * 1000) }
            }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
        let l = CADisplayLink(target: self, selector: #selector(step))
        l.add(to: .main, forMode: .common)
        link = l
    }

    /* One small piece of news (a sync state, a number from Health): how long the app is busy with it. */
    private func pokes() {
        var out: [String] = []
        for _ in 0..<5 {
            let t = CACurrentMediaTime()
            IntentStore.shared.objectWillChange.send()
            RunLoop.main.run(mode: .default, before: Date())
            CATransaction.flush()
            out.append(String(format: "%.0f", (CACurrentMediaTime() - t) * 1000))
        }
        let t = CACurrentMediaTime()
        for _ in 0..<20 { _ = IntentStore.shared.view }
        Self.say("NEWS ms " + out.joined(separator: " ") + String(format: " | one store.view %.2f ms", (CACurrentMediaTime() - t) * 50))
    }

    @objc private func step() {
        guard let v = view else { return finish() }
        let end = max(0, v.contentSize.height - v.bounds.height + v.adjustedContentInset.bottom)
        var y = v.contentOffset.y + (down ? 22 : -22)
        if y >= end { y = end; down = false; turns += 1 }
        if y <= 0 { y = 0; down = true; turns += 1 }
        v.setContentOffset(CGPoint(x: v.contentOffset.x, y: y), animated: false)
        if turns >= 4 || busy.count > 420 { finish() }
    }

    private func finish() {
        link?.invalidate(); link = nil
        if let o = observer { CFRunLoopRemoveObserver(CFRunLoopGetMain(), o, .commonModes) }
        let b = busy.sorted()
        guard !b.isEmpty else { return }
        func at(_ p: Double) -> String { String(format: "%.1f", b[min(b.count - 1, Int(Double(b.count) * p))]) }
        Self.say("LAG height \(Int(view?.contentSize.height ?? 0)) turns \(b.count) median \(at(0.5)) p90 \(at(0.9)) p99 \(at(0.99)) max \(at(1)) over8 \(b.filter { $0 > 8.3 }.count) over16 \(b.filter { $0 > 16.7 }.count)")
        Self.say(Self.layers())
    }

    private static func say(_ line: String) {
        print(line)
        guard let path = ProcessInfo.processInfo.environment["AMSWS_LAGFILE"] else { return }
        let old = (try? String(contentsOfFile: path, encoding: .utf8)) ?? ""
        try? (old + line + "\n").write(toFile: path, atomically: true, encoding: .utf8)
    }

    /* What the screen has to be put together from: every layer, and the costly kinds (each needs a drawing round of its own). */
    private static func layers() -> String {
        var n = 0, masks = 0, clips = 0, shadows = 0, filters = 0, group = 0, kinds: [String: Int] = [:]
        func walk(_ l: CALayer) {
            if l.isHidden { return }
            n += 1
            if l.mask != nil { masks += 1 }
            if l.masksToBounds, l.cornerRadius > 0 { clips += 1 }
            if l.shadowOpacity > 0 { shadows += 1 }
            if !(l.filters ?? []).isEmpty || l.compositingFilter != nil { filters += 1 }
            if l.opacity < 1, l.allowsGroupOpacity, !(l.sublayers ?? []).isEmpty { group += 1 }
            kinds[String(describing: type(of: l)), default: 0] += 1
            l.sublayers?.forEach(walk)
        }
        for w in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).flatMap(\.windows) { walk(w.layer) }
        let top = kinds.sorted { $0.value > $1.value }.prefix(6).map { "\($0.key) \($0.value)" }.joined(separator: ", ")
        return "LAYERS \(n) masks \(masks) clips \(clips) shadows \(shadows) filters \(filters) groupOpacity \(group) | \(top)"
    }
}
#endif
