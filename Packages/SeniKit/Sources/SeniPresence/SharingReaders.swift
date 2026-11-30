#if os(iOS)
import CoreLocation
import CoreMotion
import Foundation

/// Readings that are shared on purpose (opt-in toggles in Settings), not derived into a status:
/// a coarse position for the distance between members, and today's step count.
public extension PresenceEngine {
    /// One coarse fix if location is already allowed (never prompts on its own). For sharing the
    /// distance only: rounded to ~100 m before upload; the server never returns it to anyone.
    func coarseLocation(askIfNeeded: Bool = false) async -> (latitude: Double, longitude: Double)? {
        let reader = OneShotLocation.shared
        if askIfNeeded, CLLocationManager().authorizationStatus == .notDetermined {
            await reader.requestWhenInUse()
        }
        let status = CLLocationManager().authorizationStatus
        guard status == .authorizedAlways || status == .authorizedWhenInUse else { return nil }
        guard let loc = await reader.fix() else { return nil }
        return (loc.coordinate.latitude, loc.coordinate.longitude)
    }

    /// Steps since midnight (Motion & Fitness permission; prompts the first time it is called).
    func stepsToday() async -> Int? {
        guard CMPedometer.isStepCountingAvailable() else { return nil }
        let pedometer = CMPedometer()
        let start = Calendar.current.startOfDay(for: Date())
        return await withCheckedContinuation { cont in
            pedometer.queryPedometerData(from: start, to: Date()) { data, _ in
                cont.resume(returning: data?.numberOfSteps.intValue)
            }
        }
    }
}

/// A single, low-accuracy location fix.
@MainActor
final class OneShotLocation: NSObject, CLLocationManagerDelegate {
    static let shared = OneShotLocation()
    private let manager = CLLocationManager()
    private var waiting: [CheckedContinuation<CLLocation?, Never>] = []
    private var authWaiting: [CheckedContinuation<Void, Never>] = []

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func requestWhenInUse() async {
        await withCheckedContinuation { cont in
            authWaiting.append(cont)
            manager.requestWhenInUseAuthorization()
        }
    }

    func fix() async -> CLLocation? {
        if let recent = manager.location, recent.timestamp.timeIntervalSinceNow > -600 { return recent }
        return await withCheckedContinuation { cont in
            waiting.append(cont)
            manager.requestLocation()
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard manager.authorizationStatus != .notDetermined else { return }
        Task { @MainActor in
            let list = authWaiting
            authWaiting = []
            list.forEach { $0.resume() }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let loc = locations.last
        Task { @MainActor in
            let list = waiting
            waiting = []
            list.forEach { $0.resume(returning: loc) }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            let list = waiting
            waiting = []
            list.forEach { $0.resume(returning: nil) }
        }
    }
}
#endif
