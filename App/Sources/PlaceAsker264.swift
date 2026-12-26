import CoreLocation
import Foundation
import WorkoutCore

/*
 * 2.64: where he is, for the weather, asked on a thread of its own. CoreLocation waits for the phone's
 * location service; asked on the main thread, a service that hung froze the whole app (seen on a test
 * iPhone, 26 Dec 2026), and a question never answered kept the weather away until the next start.
 */
final class PlaceAsker264: NSObject, CLLocationManagerDelegate {
    enum Answer {
        case place(WeatherPlace), refused, silent
        var isRefused: Bool { if case .refused = self { return true } else { return false } }
    }

    private var thread: Thread?
    /* Everything below is touched on that thread only. */
    private var manager: CLLocationManager?
    private var waiting: Once?
    private var round = 0
    private let lock = NSLock()

    /* One question; always answered: 12 seconds for the place, a minute while iOS shows its own question. */
    func ask() async -> Answer {
        await withCheckedContinuation { c in
            let once = Once(c)
            perform { self.begin(once) }
            // Were the location service itself stuck, that thread with it, the answer still comes from here.
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 75) { once.answer(.silent) }
        }
    }

    /* Whether iOS keeps the place from the app, without asking for it. */
    func isRefused() async -> Bool {
        await withCheckedContinuation { c in
            let once = Once(c)
            perform {
                let s = self.theManager().authorizationStatus
                once.answer(s == .denied || s == .restricted ? .refused : .silent)
            }
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 10) { once.answer(.silent) }
        }.isRefused
    }

    /* Answers its question once, whoever comes first. */
    private final class Once: @unchecked Sendable {
        private var c: CheckedContinuation<Answer, Never>?
        private let lock = NSLock()
        init(_ c: CheckedContinuation<Answer, Never>) { self.c = c }
        func answer(_ a: Answer) {
            lock.lock(); let mine = c; c = nil; lock.unlock()
            mine?.resume(returning: a)
        }
    }

    private func theManager() -> CLLocationManager {
        if let manager { return manager }
        let made = CLLocationManager()
        made.delegate = self
        made.desiredAccuracy = kCLLocationAccuracyReduced
        manager = made
        return made
    }

    private func perform(_ work: @escaping () -> Void) {
        lock.lock()
        if thread == nil {
            let t = Thread {
                // A port keeps the loop alive with nothing to do.
                RunLoop.current.add(NSMachPort(), forMode: .default)
                while true { autoreleasepool { _ = RunLoop.current.run(mode: .default, before: .distantFuture) } }
            }
            t.name = "place"; t.qualityOfService = .utility
            t.start()
            thread = t
        }
        let on = thread!
        lock.unlock()
        Job(work).perform(#selector(Job.run), on: on, with: nil, waitUntilDone: false)
    }

    private final class Job: NSObject {
        let work: () -> Void
        init(_ work: @escaping () -> Void) { self.work = work }
        @objc func run() { work() }
    }

    private func begin(_ c: Once) {
        waiting?.answer(.silent)
        waiting = c
        round += 1
        let m = theManager()
        switch m.authorizationStatus {
        case .denied, .restricted: finish(.refused)
        case .notDetermined: endAfter(60); m.requestWhenInUseAuthorization()
        default: endAfter(12); m.requestLocation()
        }
    }

    private func endAfter(_ seconds: TimeInterval) {
        let mine = round
        RunLoop.current.add(Timer(timeInterval: seconds, repeats: false) { [weak self] _ in
            guard let self, self.round == mine else { return }
            self.finish(.silent)
        }, forMode: .default)
    }

    private func finish(_ answer: Answer) {
        let c = waiting
        waiting = nil
        c?.answer(answer)
    }

    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        guard waiting != nil else { return }
        switch m.authorizationStatus {
        case .notDetermined: return
        case .denied, .restricted: finish(.refused)
        default: round += 1; endAfter(12); m.requestLocation()
        }
    }

    func locationManager(_ m: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        // One decimal is all that is kept or sent (about 10 km).
        guard let c = locations.last?.coordinate else { finish(.silent); return }
        finish(.place(WeatherPlace(latitude: (c.latitude * 10).rounded() / 10, longitude: (c.longitude * 10).rounded() / 10)))
    }

    func locationManager(_ m: CLLocationManager, didFailWithError error: Error) { finish(.silent) }
}
