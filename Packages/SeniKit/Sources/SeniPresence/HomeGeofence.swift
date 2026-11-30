#if os(iOS)
import CoreLocation
import SeniCore

/// One circular condition around home, watched by CLMonitor (iOS 17).
/// With Always access iOS relaunches the app in the background on a crossing; the engine's
/// `start()` at launch reopens the same named monitor and the pending event is delivered.
/// Only "inside / outside" leaves this file; the coordinate stays in `PresenceStore`.
@MainActor
final class HomeGeofence {
    private static let monitorName = "seniHome" // letters and digits only, or CLMonitor asserts
    private static let conditionID = "home"

    var onChange: ((Bool, Date) -> Void)?
    private var session: AnyObject?
    /// iOS allows only one live CLMonitor per name: creating a second one while the first is
    /// still alive is an assertion crash. So the monitor is opened once and reused; every
    /// start()/stop() goes through this single task chain, in order.
    private var monitor: CLMonitor?
    private var listener: Task<Void, Never>?
    private var queue: Task<Void, Never>?

    private func enqueue(_ work: @escaping @MainActor (HomeGeofence) async -> Void) {
        let previous = queue
        queue = Task { [weak self] in
            await previous?.value
            guard let self else { return }
            await work(self)
        }
    }

    private func openMonitor() async -> CLMonitor {
        if let monitor { return monitor }
        let opened = await CLMonitor(Self.monitorName)
        monitor = opened
        listener = Task { [weak self] in
            do {
                for try await event in await opened.events where event.identifier == Self.conditionID {
                    switch event.state {
                    case .satisfied: self?.onChange?(true, event.date)
                    case .unsatisfied: self?.onChange?(false, event.date)
                    default: break
                    }
                }
            } catch {
                // Stream ended; keep the monitor object (a new one with the same name would crash).
            }
        }
        return opened
    }

    func start(home: HomePlace, always: Bool) {
        if #available(iOS 18.0, *) {
            // iOS 18+: an explicit session keeps monitoring authorized in the background.
            session = CLServiceSession(authorization: always ? .always : .whenInUse)
        }
        let condition = CLMonitor.CircularGeographicCondition(
            center: CLLocationCoordinate2D(latitude: home.latitude, longitude: home.longitude),
            radius: home.radius
        )
        enqueue { geofence in
            let monitor = await geofence.openMonitor()
            // Re-adding with the same id replaces the old circle (home moved).
            await monitor.add(condition, identifier: Self.conditionID, assuming: .unsatisfied)
        }
    }

    func stop() {
        session = nil
        enqueue { geofence in
            let monitor = await geofence.openMonitor()
            await monitor.remove(Self.conditionID)
        }
    }
}
#endif
