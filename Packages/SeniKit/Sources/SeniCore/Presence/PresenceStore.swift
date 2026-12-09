import Foundation

/// Local persistence for presence signals + the last published status.
/// App Intents (Shortcuts, Focus Filter, alarm stop) may run while the app UI is not up,
/// so everything goes through here. Switch `suiteName` to the App Group when widgets land.
public struct PresenceStore: Sendable {
    private let signalsKey = "presence.signals.v1"
    private let statusKey = "presence.status.v1"
    private let homeKey = "presence.home.v1"
    private let suiteName: String?

    public init(suiteName: String? = nil) {
        self.suiteName = suiteName
    }

    private var defaults: UserDefaults {
        suiteName.flatMap(UserDefaults.init(suiteName:)) ?? .standard
    }

    public func loadSignals() -> PresenceSignals { read(signalsKey) ?? PresenceSignals() }
    public func save(_ signals: PresenceSignals) { write(signals, signalsKey) }

    public func loadStatus() -> PresenceStatus? { read(statusKey) }
    public func save(_ status: PresenceStatus?) { write(status, statusKey) }

    /// The home point lives only on this phone; it is never synced.
    public func loadHome() -> HomePlace? { read(homeKey) }
    public func save(_ home: HomePlace?) { write(home, homeKey) }

    /// Read–modify–write for one-shot callers (intents).
    public func updateSignals(_ change: (inout PresenceSignals) -> Void) {
        var s = loadSignals()
        change(&s)
        save(s)
    }

    public func reset() {
        [signalsKey, statusKey, homeKey].forEach(defaults.removeObject(forKey:))
    }

    private func read<T: Decodable>(_ key: String) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    private func write<T: Encodable>(_ value: T?, _ key: String) {
        guard let value, let data = try? JSONEncoder().encode(value) else {
            defaults.removeObject(forKey: key)
            return
        }
        defaults.set(data, forKey: key)
    }
}

/// Center + radius of the home geofence.
public struct HomePlace: Codable, Equatable, Sendable {
    public var latitude: Double
    public var longitude: Double
    /// Meters. iOS needs ~100 m+ to be reliable; 150 m covers GPS drift in apartments.
    public var radius: Double
    /// How sure the fix was, meters (nil for homes saved before this was kept).
    public var accuracy: Double?

    public init(latitude: Double, longitude: Double, radius: Double = 150, accuracy: Double? = nil) {
        self.latitude = latitude
        self.longitude = longitude
        self.radius = radius
        self.accuracy = accuracy
    }
}
