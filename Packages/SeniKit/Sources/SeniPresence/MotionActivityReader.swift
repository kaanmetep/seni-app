#if os(iOS)
import CoreMotion
import SeniCore

/// CoreMotion activity → "yolda". Updates only flow while the app runs (foreground or a
/// background wake such as a geofence event), so the engine also asks for the latest sample.
@MainActor
public final class MotionActivityReader {
    /// `restricted` = Fitness Tracking is off phone-wide (Gizlilik › Hareket ve Fitness), not just for seni.
    public enum Access: Equatable, Sendable { case notAsked, allowed, denied, restricted, unavailable }

    public static var access: Access {
        guard CMMotionActivityManager.isActivityAvailable() else { return .unavailable }
        switch CMMotionActivityManager.authorizationStatus() {
        case .authorized: return .allowed
        case .denied: return .denied
        case .restricted: return .restricted
        default: return .notAsked
        }
    }

    var onChange: ((PresenceSignals.Motion) -> Void)?
    private let manager = CMMotionActivityManager()
    private var running = false

    /// First call shows the Motion & Fitness prompt.
    func start() {
        guard CMMotionActivityManager.isActivityAvailable(), !running else { return }
        running = true
        manager.startActivityUpdates(to: .main) { [weak self] activity in
            guard let activity else { return }
            MainActor.assumeIsolated { self?.onChange?(Self.signal(activity)) }
        }
    }

    /// Touching the manager before permission can show the prompt: only stop what was started.
    func stop() {
        guard running else { return }
        manager.stopActivityUpdates()
        running = false
    }

    /// Latest activity from the last 15 minutes (works after a background relaunch).
    func refreshLatest() {
        guard Self.access == .allowed else { return }
        let now = Date()
        manager.queryActivityStarting(from: now.addingTimeInterval(-15 * 60), to: now, to: .main) { [weak self] list, _ in
            guard let last = list?.last else { return }
            MainActor.assumeIsolated { self?.onChange?(Self.signal(last)) }
        }
    }

    private static func signal(_ a: CMMotionActivity) -> PresenceSignals.Motion {
        PresenceSignals.Motion(
            activity: .from(stationary: a.stationary, walking: a.walking, running: a.running,
                            cycling: a.cycling, automotive: a.automotive),
            isConfident: a.confidence != .low,
            at: a.startDate
        )
    }
}
#endif
