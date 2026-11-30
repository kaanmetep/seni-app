import Foundation

/// Raw, timestamped inputs from each detector. Stored locally only; the resolver turns them
/// into one `PresenceStatus`. Nothing here leaves the phone.
public struct PresenceSignals: Codable, Equatable, Sendable {
    /// Home geofence (CLMonitor).
    public struct Place: Codable, Equatable, Sendable {
        public var isHome: Bool
        public var at: Date
        public init(isHome: Bool, at: Date) { self.isHome = isHome; self.at = at }
    }

    public enum Activity: String, Codable, Sendable {
        case stationary, walking, running, cycling, automotive, unknown

        var isVehicle: Bool { self == .automotive || self == .cycling }
        var isOnFoot: Bool { self == .walking || self == .running }
    }

    /// CoreMotion activity.
    public struct Motion: Codable, Equatable, Sendable {
        public var activity: Activity
        /// CMMotionActivity confidence medium or high.
        public var isConfident: Bool
        public var at: Date
        public init(activity: Activity, isConfident: Bool, at: Date) {
            self.activity = activity; self.isConfident = isConfident; self.at = at
        }
    }

    public enum FocusMode: String, Codable, CaseIterable, Sendable {
        case sleep, work, off
    }

    /// Focus Filter: set when a Focus the user linked to seni turns on/off.
    public struct Focus: Codable, Equatable, Sendable {
        public var mode: FocusMode
        public var at: Date
        public init(mode: FocusMode, at: Date) { self.mode = mode; self.at = at }
    }

    /// The user said it themselves (Shortcuts, Siri, in-app).
    public struct Manual: Codable, Equatable, Sendable {
        public var state: PresenceState
        public var at: Date
        public init(state: PresenceState, at: Date) { self.state = state; self.at = at }
    }

    public struct Battery: Codable, Equatable, Sendable {
        public var level: Double
        public var isCharging: Bool
        public init(level: Double, isCharging: Bool) { self.level = level; self.isCharging = isCharging }
    }

    public var place: Place?
    public var motion: Motion?
    public var focus: Focus?
    public var manual: Manual?
    /// "Uyandım": a Sleep focus that started before this moment no longer counts.
    public var awakeAt: Date?
    public var battery: Battery?
    public var nextAlarm: Date?

    public init(
        place: Place? = nil,
        motion: Motion? = nil,
        focus: Focus? = nil,
        manual: Manual? = nil,
        awakeAt: Date? = nil,
        battery: Battery? = nil,
        nextAlarm: Date? = nil
    ) {
        self.place = place
        self.motion = motion
        self.focus = focus
        self.manual = manual
        self.awakeAt = awakeAt
        self.battery = battery
        self.nextAlarm = nextAlarm
    }
}

/// Turns signals into one status. Pure, so every rule is unit-tested.
///
/// Priority, highest first:
/// 1. Manual, until it expires or a newer place/focus change or a confident vehicle trip contradicts it.
/// 2. Sleep focus (unless "Uyandım" came after it started).
/// 3. On the way: confident car/bike motion, or walking shortly after leaving home.
/// 4. Work focus.
/// 5. Home geofence: home / out.
/// Nothing known → nil (the widget shows the last synced status or nothing, never a guess).
public enum PresenceResolver {
    public struct Rules: Sendable {
        /// A manual status fades after this long without being confirmed.
        public var manualLifetime: TimeInterval = 4 * 3600
        /// Motion older than this is ignored (CoreMotion updates stop when the app sleeps).
        public var motionFreshness: TimeInterval = 10 * 60
        /// Walking counts as "yolda" only this soon after leaving home.
        public var walkAfterLeavingHome: TimeInterval = 20 * 60
        public init() {}
    }

    public static func resolve(
        _ s: PresenceSignals,
        previous: PresenceStatus? = nil,
        now: Date = Date(),
        rules: Rules = Rules()
    ) -> PresenceStatus? {
        guard let (state, source) = decide(s, now: now, rules: rules) else { return nil }
        let since = previous.flatMap { $0.state == state && $0.source == source ? $0.since : nil } ?? now
        return PresenceStatus(
            state: state,
            source: source,
            since: since,
            updatedAt: now,
            batteryLevel: s.battery?.level,
            isCharging: s.battery?.isCharging,
            nextAlarm: s.nextAlarm.flatMap { $0 > now ? $0 : nil }
        )
    }

    static func decide(_ s: PresenceSignals, now: Date, rules: Rules) -> (PresenceState, PresenceSource)? {
        let vehicle = s.motion.map {
            $0.activity.isVehicle && $0.isConfident && now.timeIntervalSince($0.at) <= rules.motionFreshness
        } ?? false

        if let manual = s.manual, isManualValid(manual, s, vehicle: vehicle, now: now, rules: rules) {
            return (manual.state, .manual)
        }

        if let focus = s.focus, focus.mode == .sleep, !(s.awakeAt.map { $0 >= focus.at } ?? false) {
            return (.sleeping, .auto)
        }

        if vehicle { return (.onTheWay, .auto) }

        if let motion = s.motion, let place = s.place,
           motion.activity.isOnFoot, motion.isConfident,
           now.timeIntervalSince(motion.at) <= rules.motionFreshness,
           !place.isHome, now.timeIntervalSince(place.at) <= rules.walkAfterLeavingHome {
            return (.onTheWay, .auto)
        }

        if s.focus?.mode == .work { return (.working, .auto) }

        if let place = s.place { return (place.isHome ? .home : .out, .auto) }

        return nil
    }

    private static func isManualValid(
        _ manual: PresenceSignals.Manual,
        _ s: PresenceSignals,
        vehicle: Bool,
        now: Date,
        rules: Rules
    ) -> Bool {
        if now.timeIntervalSince(manual.at) > rules.manualLifetime { return false }
        if let place = s.place, place.at > manual.at { return false }
        if let focus = s.focus, focus.at > manual.at { return false }
        if vehicle, let motion = s.motion, motion.at > manual.at, manual.state != .onTheWay { return false }
        return true
    }
}

public extension PresenceSignals.Activity {
    /// CMMotionActivity can set several flags at once (e.g. automotive + stationary at a red light).
    /// The most specific movement wins; stationary only when nothing else is set.
    static func from(stationary: Bool, walking: Bool, running: Bool, cycling: Bool, automotive: Bool) -> Self {
        if automotive { return .automotive }
        if cycling { return .cycling }
        if running { return .running }
        if walking { return .walking }
        if stationary { return .stationary }
        return .unknown
    }
}
