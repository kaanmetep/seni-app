import Foundation

/// The first-run setup ("Telefonunu hazırlayalım."): which permissions to walk through, in what
/// order, and what is wrong right now. Pure: the app reads the phone's state into `SetupFacts`,
/// everything else is decided here (and unit-tested), so the guide, settings and the home
/// warning all agree.

/// One page of the guide. Order = the order they are asked in.
public enum SetupStep: String, CaseIterable, Codable, Sendable, Identifiable {
    /// Push: "eve vardı", league leads.
    case notifications
    /// Home point + While Using location (needs `LiveShare.place`).
    case home
    /// The "Always" upgrade, so arriving home counts with the app closed.
    case always
    /// "Aranızda kaç km": a coarse position now and then (While Using is enough). Only when the
    /// corner has the distance tracker.
    case distance
    /// Motion & Fitness for "Yolda" (needs `.moving`).
    case motion
    /// Today's steps side by side (Motion & Fitness). Only when the corner has the steps tracker.
    case steps
    /// Sleep Focus filter for "Uyuyor" (needs `.sleep`).
    case sleep
    /// AlarmKit wake-up alarm (needs `.sleep`, iOS 26+).
    case alarm
    /// The widget on the home screen. Not a permission: iOS lets only the user add it, so the
    /// guide shows how and notices (WidgetCenter) when it is there.
    case widget
    /// The widget on the lock screen (under the clock). Same deal: shown how, noticed on return.
    case lockWidget

    public var id: String { rawValue }
}

/// A plain snapshot of everything the guide needs to know about the phone.
public struct SetupFacts: Equatable, Codable, Sendable {
    public enum Permission: String, Codable, Sendable { case notAsked, granted, denied, restricted, unavailable }
    public enum Location: String, Codable, Sendable { case notAsked, denied, whenInUse, always }

    public var notifications: Permission = .notAsked
    /// nil = not known yet (registration still running or never tried).
    public var pushRegistered: Bool?
    /// The phone-wide switch (Gizlilik › Konum Servisleri).
    public var locationServicesOn = true
    public var location: Location = .notAsked
    /// "Tam Konum". Off breaks the home circle (it becomes kilometers wide).
    public var preciseLocation = true
    public var homeSet = false
    /// Accuracy of the fix home was saved from, meters.
    public var homeAccuracy: Double?
    public var motion: Permission = .notAsked
    /// Last time the Focus filter actually reached seni (proves it is set up).
    public var focusFilterSeenAt: Date?
    /// The distance / steps sharing switches (Settings › Mesafe, Adımlar) are on.
    public var sharesDistance = false
    public var sharesSteps = false
    public var alarm: Permission = .unavailable
    /// A seni widget is on the home screen / on the lock screen.
    public var homeWidget = false
    public var lockWidget = false
    public var lowPowerMode = false
    public var backgroundRefreshOn = true
    public var online = true

    public init() {}
}

public struct SetupIssue: Identifiable, Equatable, Sendable {
    public enum Code: String, Codable, Sendable, CaseIterable {
        case notificationsOff, pushNotRegistered
        case locationServicesOff, locationDenied, onlyWhileUsing, impreciseLocation, homeMissing, homeInaccurate
        case motionDenied, fitnessTrackingOff
        case sleepFilterUnverified
        case alarmDenied
        /// Came back from the home screen without a widget (never reported by `issues`: it's a choice).
        case widgetMissing
        case lockWidgetMissing
        case lowPowerMode, backgroundRefreshOff, offline
    }

    /// What a single tap can do about it.
    public enum Fix: String, Codable, Sendable {
        /// seni's page in the Settings app (the only Settings deep link Apple allows).
        case openSettings
        case setHomeHere
        case retryPush
        case showSleepHow
        /// Nothing to tap; the guide explains where to go.
        case explain
        case none
    }

    /// blocking = the share doesn't work at all; degraded = works, but late or only sometimes;
    /// info = the phone's own mode, the user may well want it.
    public enum Weight: Int, Codable, Sendable, Comparable {
        case info, degraded, blocking
        public static func < (a: Weight, b: Weight) -> Bool { a.rawValue < b.rawValue }
    }

    public let code: Code
    public let step: SetupStep?
    public let weight: Weight
    public let fix: Fix

    public var id: String { code.rawValue }

    public init(_ code: Code, step: SetupStep?, weight: Weight, fix: Fix) {
        self.code = code
        self.step = step
        self.weight = weight
        self.fix = fix
    }
}

public enum SetupDiagnosis {
    /// The pages for what was picked under "Şu an." (notifications always come first).
    /// `numbers`: the opt-in readings the corner shows (`.distance`, `.steps`), asked right after
    /// the permission they lean on, so they become one tap (Kaan 2026-12-10: "why weren't these asked").
    public static func steps(for shares: Set<LiveShare>, alarmsSupported: Bool, numbers: Set<SetupStep> = []) -> [SetupStep] {
        var steps: [SetupStep] = [.notifications]
        if shares.contains(.place) { steps += [.home, .always] }
        if numbers.contains(.distance) { steps.append(.distance) }
        if shares.contains(.moving) { steps.append(.motion) }
        if numbers.contains(.steps) { steps.append(.steps) }
        if shares.contains(.sleep) {
            steps.append(.sleep)
            if alarmsSupported { steps.append(.alarm) }
        }
        steps += [.widget, .lockWidget]
        return steps
    }

    /// Everything wrong right now for these shares, worst first.
    public static func issues(_ f: SetupFacts, shares: Set<LiveShare>) -> [SetupIssue] {
        var out: [SetupIssue] = []
        switch f.notifications {
        case .denied: out.append(.init(.notificationsOff, step: .notifications, weight: .blocking, fix: .openSettings))
        case .granted where f.pushRegistered == false:
            out.append(.init(.pushNotRegistered, step: .notifications, weight: .degraded, fix: .retryPush))
        default: break
        }

        if shares.contains(.place) {
            if !f.locationServicesOn {
                out.append(.init(.locationServicesOff, step: .home, weight: .blocking, fix: .explain))
            } else if f.location == .denied {
                out.append(.init(.locationDenied, step: .home, weight: .blocking, fix: .openSettings))
            } else {
                if f.location != .notAsked, !f.preciseLocation {
                    out.append(.init(.impreciseLocation, step: .home, weight: .blocking, fix: .openSettings))
                }
                if f.location == .whenInUse {
                    out.append(.init(.onlyWhileUsing, step: .always, weight: .degraded, fix: .openSettings))
                }
                if f.location != .notAsked, !f.homeSet {
                    out.append(.init(.homeMissing, step: .home, weight: .blocking, fix: .setHomeHere))
                } else if let accuracy = f.homeAccuracy, accuracy > maxHomeAccuracy {
                    out.append(.init(.homeInaccurate, step: .home, weight: .degraded, fix: .setHomeHere))
                }
            }
            if !f.backgroundRefreshOn {
                out.append(.init(.backgroundRefreshOff, step: nil, weight: .info, fix: .openSettings))
            }
        }

        if shares.contains(.moving) {
            switch f.motion {
            case .denied: out.append(.init(.motionDenied, step: .motion, weight: .blocking, fix: .openSettings))
            // Fitness Tracking is off phone-wide: no app can get it, seni's page doesn't show it.
            case .restricted: out.append(.init(.fitnessTrackingOff, step: .motion, weight: .blocking, fix: .explain))
            default: break
            }
        }

        if shares.contains(.sleep) {
            if f.focusFilterSeenAt == nil {
                out.append(.init(.sleepFilterUnverified, step: .sleep, weight: .degraded, fix: .showSleepHow))
            }
            if f.alarm == .denied {
                out.append(.init(.alarmDenied, step: .alarm, weight: .degraded, fix: .openSettings))
            }
        }

        if !shares.isEmpty, f.lowPowerMode {
            out.append(.init(.lowPowerMode, step: nil, weight: .info, fix: .none))
        }
        if !f.online {
            out.append(.init(.offline, step: nil, weight: .degraded, fix: .none))
        }
        // stable: worst first, then in step order
        return out.enumerated().sorted { a, b in
            a.element.weight != b.element.weight ? a.element.weight > b.element.weight : a.offset < b.offset
        }.map(\.element)
    }

    /// A step is done when it was answered well; skipped or broken steps are not.
    public static func isDone(_ step: SetupStep, _ f: SetupFacts) -> Bool {
        switch step {
        case .notifications: f.notifications == .granted
        case .home: f.homeSet && f.location != .denied && f.locationServicesOn && f.preciseLocation
        case .always: f.location == .always
        case .motion: f.motion == .granted
        case .distance: f.sharesDistance && (f.location == .whenInUse || f.location == .always)
        case .steps: f.sharesSteps && f.motion == .granted
        case .sleep: f.focusFilterSeenAt != nil
        case .alarm: f.alarm == .granted || f.alarm == .unavailable
        case .widget: f.homeWidget
        case .lockWidget: f.lockWidget
        }
    }

    /// Whether this page can be skipped silently because there is nothing left to ask.
    /// `.always` only makes sense once While Using is there (and not yet Always).
    public static func isRelevant(_ step: SetupStep, _ f: SetupFacts) -> Bool {
        switch step {
        case .always: f.location == .whenInUse
        case .motion, .steps: f.motion != .unavailable
        case .alarm: f.alarm != .unavailable
        default: true
        }
    }

    /// The fix the guide said was the best one; above this the circle may miss the house.
    public static let maxHomeAccuracy: Double = 120

    /// Issues that appeared since the last check and actually break something (home's warning tile).
    public static func newlyBroken(_ now: [SetupIssue], since before: Set<SetupIssue.Code>) -> [SetupIssue] {
        now.filter { $0.weight == .blocking && !before.contains($0.code) }
    }
}

/// What the guide did, for the support message ("konum: whenInUse → always 14:02").
/// A small ring buffer in UserDefaults; never leaves the phone unless the user sends a message.
public struct SetupLog {
    public static let key = "seni.setupLog"
    public static let limit = 60
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public func add(_ line: String, at date: Date = Date()) {
        let stamp = Self.stamp.string(from: date)
        var lines = defaults.stringArray(forKey: Self.key) ?? []
        lines.append("\(stamp) \(line)")
        if lines.count > Self.limit { lines.removeFirst(lines.count - Self.limit) }
        defaults.set(lines, forKey: Self.key)
    }

    public var lines: [String] { defaults.stringArray(forKey: Self.key) ?? [] }

    private static let stamp: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "MM-dd HH:mm:ss"
        return f
    }()
}

public extension SetupFacts {
    /// Flat key → value list for the support message and the log.
    var summary: [(String, String)] {
        [("bildirim", notifications.rawValue),
         ("push", pushRegistered.map { $0 ? "ok" : "fail" } ?? "?"),
         ("konum servisleri", locationServicesOn ? "on" : "off"),
         ("konum", location.rawValue),
         ("tam konum", preciseLocation ? "on" : "off"),
         ("ev", homeSet ? "set" + (homeAccuracy.map { " ±\(Int($0))m" } ?? "") : "none"),
         ("hareket", motion.rawValue),
         ("odak filtresi", focusFilterSeenAt.map { ISO8601DateFormatter().string(from: $0) } ?? "never"),
         ("alarm", alarm.rawValue),
         ("widget", (homeWidget ? "ana ekran" : "yok") + (lockWidget ? " + kilit" : "")),
         ("düşük güç", lowPowerMode ? "on" : "off"),
         ("arka plan yenileme", backgroundRefreshOn ? "on" : "off"),
         ("internet", online ? "on" : "off")]
    }
}
