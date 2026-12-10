#if os(iOS)
import AppIntents
import Foundation
import SeniCore
#if canImport(AlarmKit)
import AlarmKit
import SwiftUI

/// seni's own wake-up alarms (AlarmKit, iOS 26+). Third-party apps cannot read Clock alarms,
/// so "alarmına 7 dk var" is only real for alarms set here.
@available(iOS 26.0, *)
@MainActor
public final class WakeAlarmService {
    public static let shared = WakeAlarmService()

    typealias Meta = SeniAlarmMeta

    private let manager = AlarmManager.shared
    private var updatesTask: Task<Void, Never>?

    public var isAuthorized: Bool { manager.authorizationState == .authorized }

    /// For the setup guide.
    public var permission: SetupFacts.Permission {
        switch manager.authorizationState {
        case .authorized: .granted
        case .denied: .denied
        default: .notAsked
        }
    }

    /// Shows the alarm permission prompt the first time.
    public func requestAuthorization() async -> Bool {
        let state = (try? await manager.requestAuthorization()) ?? .denied
        if state == .authorized { observe() }
        return state == .authorized
    }

    func resumeIfAllowed() {
        if isAuthorized { observe() }
    }

    /// Schedules a wake-up at `hour:minute`, repeating on `weekdays` (empty = once).
    /// `tint` comes from the caller (Palette) so this target stays free of SeniDesign.
    @discardableResult
    public func schedule(hour: Int, minute: Int, weekdays: [Locale.Weekday] = [], tint: Color) async throws -> UUID {
        let id = UUID()
        let alert: AlarmPresentation.Alert
        if #available(iOS 26.1, *) {
            alert = AlarmPresentation.Alert(title: "Günaydın")
        } else {
            alert = AlarmPresentation.Alert(
                title: "Günaydın",
                stopButton: AlarmButton(text: "Uyandım", textColor: .white, systemImageName: "sun.max")
            )
        }
        let attributes = AlarmAttributes<Meta>(presentation: AlarmPresentation(alert: alert), tintColor: tint)
        let schedule = Alarm.Schedule.relative(.init(
            time: .init(hour: hour, minute: minute),
            repeats: weekdays.isEmpty ? .never : .weekly(weekdays)
        ))
        _ = try await manager.schedule(
            id: id,
            configuration: .alarm(schedule: schedule, attributes: attributes, stopIntent: WakeAlarmStopIntent(alarmID: id.uuidString))
        )
        observe()
        return id
    }

    /// Testing helper: rings at an exact moment.
    @discardableResult
    public func schedule(at date: Date, tint: Color) async throws -> UUID {
        let id = UUID()
        let alert: AlarmPresentation.Alert
        if #available(iOS 26.1, *) {
            alert = AlarmPresentation.Alert(title: "Günaydın")
        } else {
            alert = AlarmPresentation.Alert(
                title: "Günaydın",
                stopButton: AlarmButton(text: "Uyandım", textColor: .white, systemImageName: "sun.max")
            )
        }
        let attributes = AlarmAttributes<Meta>(presentation: AlarmPresentation(alert: alert), tintColor: tint)
        _ = try await manager.schedule(
            id: id,
            configuration: .alarm(schedule: .fixed(date), attributes: attributes, stopIntent: WakeAlarmStopIntent(alarmID: id.uuidString))
        )
        observe()
        return id
    }

    public func cancelAll() {
        for alarm in (try? manager.alarms) ?? [] { try? manager.cancel(id: alarm.id) }
        PresenceEngine.shared.nextAlarmChanged(nil)
    }

    private func observe() {
        guard updatesTask == nil else { return }
        updatesTask = Task { [weak self] in
            guard let self else { return }
            for await alarms in manager.alarmUpdates {
                PresenceEngine.shared.nextAlarmChanged(Self.nextFire(alarms))
            }
        }
    }

    static func nextFire(_ alarms: [Alarm], now: Date = Date()) -> Date? {
        alarms.filter { $0.state == .scheduled }.compactMap { alarm -> Date? in
            switch alarm.schedule {
            case .fixed(let date): return date
            case .relative(let r):
                let days: Set<Int>
                if case .weekly(let list) = r.repeats { days = Set(list.map(\.calendarNumber)) } else { days = [] }
                return WakeAlarmTime.nextFire(hour: r.time.hour, minute: r.time.minute, weekdays: days, after: now)
            case nil: return nil
            @unknown default: return nil
            }
        }.min()
    }
}

private extension Locale.Weekday {
    /// Calendar numbering: 1 = Sunday … 7 = Saturday.
    var calendarNumber: Int {
        switch self {
        case .sunday: 1
        case .monday: 2
        case .tuesday: 3
        case .wednesday: 4
        case .thursday: 5
        case .friday: 6
        case .saturday: 7
        @unknown default: 1
        }
    }
}
#endif

/// Runs when the user stops a seni alarm: counts as "Uyandım".
public struct WakeAlarmStopIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Alarmı kapat"
    public static let isDiscoverable = false

    @Parameter(title: "Alarm")
    public var alarmID: String

    public init() {}
    public init(alarmID: String) { self.alarmID = alarmID }

    @MainActor
    public func perform() async throws -> some IntentResult {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *), let id = UUID(uuidString: alarmID) {
            try? AlarmManager.shared.stop(id: id)
        }
        #endif
        PresenceEngine.shared.markAwake()
        return .result()
    }
}
#endif
