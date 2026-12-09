import Foundation

/// "Şu an." — what each person shares live, picked during onboarding. Each one (except the
/// battery) needs a permission, asked on home right after sign-up, only for what was picked.
public enum LiveShare: String, CaseIterable, Codable, Sendable, Identifiable {
    /// "Konum": evde / dışarıda… (home geofence, location).
    case place
    /// Yolda (Motion & Fitness).
    case moving
    /// Uyuyor (Sleep Focus filter) and the wake-up alarm.
    case sleep
    /// Battery level (no permission).
    case battery

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .place: String(localized: "Konum")
        case .moving: String(localized: "Yolda mı")
        case .sleep: String(localized: "Uyuyor mu")
        case .battery: String(localized: "Şarjı kaç")
        }
    }

    /// Needs something from the user after sign-up (a permission or a Focus setting).
    public var needsSetup: Bool { self != .battery }

    // MARK: Handing the choice from onboarding to home

    static let pendingKey = "seni.livePending"
    static let shareBatteryKey = "seni.shareBattery"
    static let chosenKey = "seni.liveChosen"

    /// Onboarding finished: remember what to set up on home, and whether to share the battery.
    public static func store(_ chosen: Set<LiveShare>, defaults: UserDefaults = .standard) {
        let pending = allCases.filter { chosen.contains($0) && $0.needsSetup }.map(\.rawValue)
        defaults.set(pending, forKey: pendingKey)
        defaults.set(chosen.contains(.battery), forKey: shareBatteryKey)
        defaults.set(allCases.filter(chosen.contains).map(\.rawValue), forKey: chosenKey)
    }

    /// What was picked in onboarding (kept for the setup review in Settings); nil = never chosen
    /// on this phone (joined someone, or an older install).
    public static func chosen(defaults: UserDefaults = .standard) -> Set<LiveShare>? {
        defaults.stringArray(forKey: chosenKey).map { Set($0.compactMap(LiveShare.init(rawValue:))) }
    }

    /// Sign-out: the next person on this phone chooses again.
    public static func forget(defaults: UserDefaults = .standard) {
        [pendingKey, shareBatteryKey, chosenKey].forEach(defaults.removeObject(forKey:))
    }

    /// What home still has to set up (in order), and clears it.
    public static func takePending(defaults: UserDefaults = .standard) -> [LiveShare] {
        let raw = defaults.stringArray(forKey: pendingKey) ?? []
        defaults.removeObject(forKey: pendingKey)
        return raw.compactMap(LiveShare.init(rawValue:))
    }

    /// Battery is shared unless it was left out in onboarding (people who joined share it).
    public static func sharesBattery(defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: shareBatteryKey) as? Bool ?? true
    }

    public static func setSharesBattery(_ on: Bool, defaults: UserDefaults = .standard) {
        defaults.set(on, forKey: shareBatteryKey)
    }
}
