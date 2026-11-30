import Foundation

/// What a member is doing right now, as the other side sees it on the widget.
/// Deliberately coarse: never a coordinate, never a place name.
public enum PresenceState: String, Codable, CaseIterable, Sendable {
    case home
    case out
    case onTheWay
    case sleeping
    case working
    /// Manual only (in-app picker): never derived automatically.
    case coffee
    case studying

    /// Short label for tiles ("Evde").
    public var title: String {
        switch self {
        case .home: "Evde"
        case .out: "Dışarıda"
        case .onTheWay: "Yolda"
        case .sleeping: "Uyuyor"
        case .working: "Çalışıyor"
        case .coffee: "Kahvede"
        case .studying: "Derste"
        }
    }
}

/// Where a status came from. Manual = the user said so (Shortcuts, Siri, in-app);
/// auto = derived from geofence / motion / Focus.
public enum PresenceSource: String, Codable, Sendable {
    case auto
    case manual
}

/// The one value the engine publishes and (later) syncs to the corner.
public struct PresenceStatus: Codable, Equatable, Sendable {
    public var state: PresenceState
    public var source: PresenceSource
    /// When the current state started ("2 saattir evde"). Kept across refreshes of the same state.
    public var since: Date
    /// When this value was last recomputed.
    public var updatedAt: Date
    /// 0...1, nil when unknown (simulator, monitoring off).
    public var batteryLevel: Double?
    public var isCharging: Bool?
    /// Next wake-up alarm set inside seni (AlarmKit). Clock app alarms are not readable.
    public var nextAlarm: Date?

    public init(
        state: PresenceState,
        source: PresenceSource,
        since: Date,
        updatedAt: Date,
        batteryLevel: Double? = nil,
        isCharging: Bool? = nil,
        nextAlarm: Date? = nil
    ) {
        self.state = state
        self.source = source
        self.since = since
        self.updatedAt = updatedAt
        self.batteryLevel = batteryLevel
        self.isCharging = isCharging
        self.nextAlarm = nextAlarm
    }

    public var isBatteryLow: Bool {
        guard let batteryLevel else { return false }
        return batteryLevel <= 0.2 && isCharging != true
    }
}
