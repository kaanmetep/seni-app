#if os(iOS)
import CoreLocation
import SeniCore

/// One circular condition around home, watched by CLMonitor (iOS 17).
/// With Always access iOS relaunches the app in the background on a crossing; the engine's
/// `start()` at launch reopens the same named monitor and the pending event is delivered.
/// Only "inside / outside" leaves this file; the coordinate stays in `PresenceStore`.
@MainActor
final class HomeGeofence {
    private static let monitorName = "seni.home"
    private static let conditionID = "home"

    var onChange: ((Bool, Date) -> Void)?
    private var task: Task<Void, Never>?
    private var session: AnyObject?

    func start(home: HomePlace, always: Bool) {
        task?.cancel()
        if #available(iOS 18.0, *) {
            // iOS 18+: an explicit session keeps monitoring authorized in the background.
            session = CLServiceSession(authorization: always ? .always : .whenInUse)
        }
        let condition = CLMonitor.CircularGeographicCondition(
            center: CLLocationCoordinate2D(latitude: home.latitude, longitude: home.longitude),
            radius: home.radius
        )
        task = Task { [weak self] in
            let monitor = await CLMonitor(Self.monitorName)
            // Re-adding with the same id replaces the old circle (home moved).
            await monitor.add(condition, identifier: Self.conditionID, assuming: .unsatisfied)
            do {
                for try await event in await monitor.events where event.identifier == Self.conditionID {
                    switch event.state {
                    case .satisfied: self?.onChange?(true, event.date)
                    case .unsatisfied: self?.onChange?(false, event.date)
                    default: break
                    }
                }
            } catch {
                // Stream ended (monitor invalidated); the next start() reopens it.
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        session = nil
        Task {
            let monitor = await CLMonitor(Self.monitorName)
            await monitor.remove(Self.conditionID)
        }
    }
}
#endif
