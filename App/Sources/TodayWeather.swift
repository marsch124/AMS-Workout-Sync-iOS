import SwiftUI
import CoreLocation
import WorkoutCore

/*
 * Weather and daylight for today's outdoor session: a card of four columns
 * under its card (Air, Wind, Rain, Sunset; 2.60). The forecast comes from Open-Meteo (free, no key — the service AMS
 * Packing uses too). Only the coordinates, rounded to one decimal, leave the
 * phone. Location is asked "when in use", reduced accuracy; with no
 * permission, no network or no outdoor session the card is simply absent.
 */

enum WeatherSwitch {
    static let key = "weather-and-daylight-on-today"
    static var isOn: Bool { UserDefaults.standard.object(forKey: key) as? Bool ?? true }

    /* AMSWS_FAKE_WEATHER=1: invented weather and daylight, no network, no permission. */
    static var fake: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_FAKE_WEATHER"] != nil
        #else
        return false
        #endif
    }
}

struct WeatherPlace: Equatable { let latitude: Double; let longitude: Double }

struct WeatherSnapshot {
    let day: String
    let place: WeatherPlace
    var hours: [WeatherHour]
    let fetchedAt: Date
}

@MainActor
final class TodayWeatherModel: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = TodayWeatherModel()
    @Published private(set) var snapshot: WeatherSnapshot?

    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<WeatherPlace?, Never>?
    private var askedAuthorisation = false
    /* 2.48: when the last fetch failed (this run only). */
    private var lastFailed: Date?
    /* 2.49, for Settings › Connections: when the forecast last came, whether the last try failed, and whether iOS keeps the place from the app. */
    @Published private(set) var lastGood: Date? = UserDefaults.standard.object(forKey: "weather.lastGood") as? Date
    @Published private(set) var failed = false
    var placeRefused: Bool { manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted }

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyReduced
    }

    /* Today's forecast, from the cache when it is under an hour old. Never throws, never shows an error. */
    /* 2.49: `now: true` is "Read all again" on Settings › Connections: it does not wait for the hour or the two minutes. */
    func refresh(day: String, now: Bool = false) async {
        if WeatherSwitch.fake { snapshot = Self.invented(day: day); lastGood = snapshot?.fetchedAt; return }
        guard WeatherSwitch.isOn else { snapshot = nil; return }
        if !now {
            if let s = snapshot, s.day == day, Date().timeIntervalSince(s.fetchedAt) < 3600 { return }
            // 2.48: after a fetch that failed, the next try comes two minutes later — not at every look, not after an hour.
            if let f = lastFailed, Date() >= f, Date().timeIntervalSince(f) < 120 { return }
        }
        guard let place = await locate() else { return }
        guard let hours = try? await Self.forecast(place), !hours.isEmpty else {
            // 2.48: the forecast already held for today stays; one from another day goes. The hour is not stamped.
            lastFailed = Date()
            failed = true
            if let s = snapshot, s.day != day { snapshot = nil }
            return
        }
        lastFailed = nil
        failed = false
        snapshot = WeatherSnapshot(day: day, place: place, hours: hours, fetchedAt: Date())
        lastGood = Date()
        UserDefaults.standard.set(lastGood, forKey: "weather.lastGood")
    }

    // MARK: place

    private func locate() async -> WeatherPlace? {
        guard waiting == nil else { return nil }
        switch manager.authorizationStatus {
        case .denied, .restricted: return nil
        default: break
        }
        return await withCheckedContinuation { c in
            waiting = c
            if manager.authorizationStatus == .notDetermined {
                askedAuthorisation = true
                manager.requestWhenInUseAuthorization()
            } else {
                manager.requestLocation()
            }
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            guard self.askedAuthorisation, self.waiting != nil else { return }
            switch manager.authorizationStatus {
            case .notDetermined: return
            case .denied, .restricted: self.finish(nil)
            default: manager.requestLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let c = locations.last?.coordinate
        Task { @MainActor in
            // One decimal is all that is kept or sent (about 10 km).
            self.finish(c.map { WeatherPlace(latitude: ($0.latitude * 10).rounded() / 10, longitude: ($0.longitude * 10).rounded() / 10) })
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.finish(nil) }
    }

    private func finish(_ place: WeatherPlace?) {
        askedAuthorisation = false
        let c = waiting
        waiting = nil
        c?.resume(returning: place)
    }

    // MARK: forecast

    private static func forecast(_ place: WeatherPlace) async throws -> [WeatherHour] {
        var url = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        url.queryItems = [
            .init(name: "latitude", value: String(format: "%.1f", place.latitude)),
            .init(name: "longitude", value: String(format: "%.1f", place.longitude)),
            .init(name: "hourly", value: "temperature_2m,apparent_temperature,precipitation_probability,wind_speed_10m"),
            .init(name: "wind_speed_unit", value: "ms"),
            .init(name: "timezone", value: "auto"),
            .init(name: "forecast_days", value: "1"),
        ]
        var request = URLRequest(url: url.url!, timeoutInterval: 10)
        request.httpMethod = "GET"
        let (data, response) = try await URLSession.shared.data(for: request)
        // 2.48: an error answer is a failure, never "a day without weather".
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let h = root["hourly"] as? [String: Any], let times = h["time"] as? [String] else { throw URLError(.cannotParseResponse) }
        // Round 28 safety: only figures that can be weather (an odd answer never crashes the rounding on Today).
        func column(_ k: String) -> [Double?] {
            (h[k] as? [Any] ?? []).map { ($0 as? NSNumber)?.doubleValue }.map { $0.flatMap { $0.isFinite && abs($0) <= 200 ? $0 : nil } }
        }
        let t = column("temperature_2m"), f = column("apparent_temperature")
        let r = column("precipitation_probability"), w = column("wind_speed_10m")
        var out: [WeatherHour] = []
        for (i, stamp) in times.enumerated() {
            // "2026-11-25T14:00": the hour is the two digits after the T (the forecast's own, local to the place).
            guard let hour = Int(stamp.dropFirst(11).prefix(2)), i < t.count, let temp = t[i] else { continue }
            out.append(WeatherHour(hour: hour, tempC: temp, feelsC: (i < f.count ? f[i] : nil) ?? temp,
                                   windMs: (i < w.count ? w[i] : nil) ?? 0, rainPercent: (i < r.count ? r[i] : nil) ?? 0))
        }
        return out
    }

    /* The picture switch: Stockholm-ish, a cool breezy afternoon with rain coming. */
    private static func invented(day: String) -> WeatherSnapshot {
        // In small typed steps on purpose: GitHub's Xcode could not work this out as one expression (26 Nov 2026).
        let hours: [WeatherHour] = (0..<24).map { (h: Int) -> WeatherHour in
            let swing: Double = Double(min(h, 24 - h)) / 6.0
            let rain: Double = (15...16).contains(h) ? 55.0 : 10.0
            return WeatherHour(hour: h, tempC: 9.0 + swing, feelsC: 5.0 + swing, windMs: 5.2, rainPercent: rain)
        }
        return WeatherSnapshot(day: day, place: WeatherPlace(latitude: 59.3, longitude: 18.1), hours: hours, fetchedAt: Date())
    }
}

/*
 * 2.60 (his list, 26 Dec 2026: "now it looks like AI slop"): the weather of today's outdoor session as a
 * card built like the morning numbers — Air, Wind, Rain and Sunset in equal columns, aligned left, each
 * with its own coloured icon. Before: one grey line of words. Nothing at all when there is nothing to say.
 * 2.62 (his ask): one line, icon and figure side by side, the words gone; VoiceOver still says them and the (i) lists the icons.
 * The air's thermometer has a sun; the plain thermometer belongs to Not well.
 */
struct TodayWeatherCard: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var model = TodayWeatherModel.shared
    let workout: Workout
    let mapping: Mapping

    private struct Item: Identifiable {
        let id: String
        let icon: String
        let colour: Color
        let figure: String
        let spoken: String
    }

    var body: some View {
        let items = self.items()
        if !items.isEmpty {
            // 2.62 (his ask): icon and figure on one line, no words under them. Where one line is too narrow, two by two.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { n, i in
                        if n > 0 { Spacer(minLength: 10) }
                        cell(i).fixedSize()
                    }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .leading), count: 2), alignment: .leading, spacing: 8) {
                    ForEach(items) { cell($0) }
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("today-weather-card")
        }
    }

    private func cell(_ i: Item) -> some View {
        HStack(spacing: 6) {
            Image(systemName: i.icon).font(.title3.weight(.medium)).foregroundStyle(i.colour)
            Text(i.figure).font(.headline).foregroundStyle(Theme.text)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(i.spoken)
        .accessibilityIdentifier(i.id)
    }

    private func items() -> [Item] {
        guard let s = model.snapshot, s.day == store.today else { return [] }
        let sun = Daylight.times(day: s.day, latitude: s.place.latitude, longitude: s.place.longitude)
        let clock = DateFormatter(); clock.dateFormat = "HH:mm"
        var cal = Calendar.current; cal.timeZone = TimeZone.current

        // The session's hours when the plan gives a start, else the hours of daylight.
        var from = 8, to = 18
        if let sun {
            from = cal.component(.hour, from: sun.sunrise)
            to = cal.component(.hour, from: sun.sunset)
        }
        if let start = OutdoorSession.startTime(in: workout.source ?? [:]) {
            let length = Int(((Plan.plannedSeconds(workout, mapping) ?? 3600) / 3600).rounded(.up))
            from = start.hour; to = start.hour + max(1, length)
        }
        var out: [Item] = []
        if let f = WeatherLine.facts(s.hours, from: from, to: to) {
            out.append(Item(id: "today-weather", icon: "thermometer.sun", colour: Self.air, figure: "\(f.temp)\u{00B0}",
                            spoken: "\(f.temp) degrees" + (f.feels.map { ", feels like \($0)" } ?? "")))
            out.append(Item(id: "today-wind", icon: "wind", colour: Self.wind, figure: "\(f.wind)\u{00A0}m/s",
                            spoken: "Wind \(f.wind) metres per second, \(WeatherLine.windWord(f.windExact))"))
            out.append(Item(id: "today-rain", icon: "drop", colour: Self.rain, figure: f.rain.map { $0.contains("\u{2013}") ? $0 + "\u{00A0}h" : $0 + ":00" } ?? "Dry",
                            spoken: f.rain.map { "Rain likely, hour " + $0.replacingOccurrences(of: "\u{2013}", with: " to ") } ?? "Dry"))
        }
        if let sun {
            #if DEBUG
            let now = WeatherSwitch.fake ? Date(timeIntervalSince1970: (sun.sunrise.timeIntervalSince1970 + sun.sunset.timeIntervalSince1970) / 2) : Date()
            #else
            let now = Date()
            #endif
            if now < sun.sunrise {
                let t = clock.string(from: sun.sunrise)
                out.append(Item(id: "today-daylight", icon: "sunrise", colour: Self.sun, figure: t, spoken: "Light from \(t)"))
            } else if now < sun.sunset {
                let t = clock.string(from: sun.sunset)
                out.append(Item(id: "today-daylight", icon: "sunset", colour: Self.sun, figure: t, spoken: "Light until \(t)"))
            }
        }
        return out
    }

    /* The four icons in their order, for the Key. */
    static let signs: [(String, Color)] = [("thermometer.sun", air), ("wind", wind), ("drop", rain), ("sunset", sun)]

    private static let air = Color.dynamic(light: 0xB8520A, dark: 0xFF9D57)
    private static let wind = Color.dynamic(light: 0x6A3FD0, dark: 0xB79BFF)
    private static let rain = Color.dynamic(light: 0x1763C4, dark: 0x74B2FF)
    private static let sun = Color.dynamic(light: 0x93650A, dark: 0xF2C14E)
}

/* Settings: the one switch. The permission question comes only when Today first has an outdoor session and this is on. */
struct WeatherSettingsSection: View {
    @AppStorage(WeatherSwitch.key) private var on = true

    var body: some View {
        SectionHeading(text: "Weather")
        Toggle(isOn: $on) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Weather and daylight on Today").font(.body.weight(.semibold)).foregroundStyle(Theme.text)
                Text("For an outdoor session: the forecast and when it gets dark. Your place is asked only when Today first needs it, and only a rounded place, about 10 km wide, is sent.")
                    .font(.footnote).foregroundStyle(Theme.secondary)
            }
        }
        .tint(Theme.today)
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .accessibilityIdentifier("settings-weather-switch")
    }
}
