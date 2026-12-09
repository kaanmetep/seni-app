#if os(iOS)
import CoreLocation

/// What the user allowed. "Always" lets iOS relaunch seni on a home geofence crossing.
public enum LocationAccess: Equatable, Sendable {
    case notAsked, denied, whenInUse, always

    var canMonitor: Bool { self == .whenInUse || self == .always }

    init(_ status: CLAuthorizationStatus) {
        switch status {
        case .authorizedAlways: self = .always
        case .authorizedWhenInUse: self = .whenInUse
        case .denied, .restricted: self = .denied
        default: self = .notAsked
        }
    }
}

/// Thin async wrapper over CLLocationManager for prompts and a single fix.
@MainActor
final class LocationAuthorizer: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var authWaiters: [CheckedContinuation<LocationAccess, Never>] = []
    private var fixWaiters: [CheckedContinuation<CLLocation, Error>] = []
    var onChange: ((LocationAccess) -> Void)?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    var access: LocationAccess { LocationAccess(manager.authorizationStatus) }

    /// "Tam Konum". Without it iOS blurs positions to kilometers and the home circle can't work.
    var isPrecise: Bool { manager.accuracyAuthorization == .fullAccuracy }

    func requestWhenInUse() async -> LocationAccess {
        guard access == .notAsked else { return access }
        return await withCheckedContinuation { c in
            authWaiters.append(c)
            manager.requestWhenInUseAuthorization()
        }
    }

    /// iOS shows "Change to Always Allow?" for apps already allowed While Using.
    /// There is no callback if the user keeps While Using, so this does not wait.
    func requestAlwaysUpgrade() {
        manager.requestAlwaysAuthorization()
    }

    func currentLocation() async throws -> CLLocation {
        try await withCheckedThrowingContinuation { c in
            fixWaiters.append(c)
            manager.requestLocation()
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let access = LocationAccess(manager.authorizationStatus)
        MainActor.assumeIsolated {
            onChange?(access)
            guard access != .notAsked else { return }
            authWaiters.forEach { $0.resume(returning: access) }
            authWaiters.removeAll()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        MainActor.assumeIsolated {
            fixWaiters.forEach { $0.resume(returning: last) }
            fixWaiters.removeAll()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        MainActor.assumeIsolated {
            fixWaiters.forEach { $0.resume(throwing: error) }
            fixWaiters.removeAll()
        }
    }
}
#endif
