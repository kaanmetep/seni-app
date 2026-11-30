#if os(iOS)
import UIKit
import SeniCore

/// Battery level + charging, no permission needed. Rounded to 5 % so tiny changes don't spam syncs.
@MainActor
final class BatteryReader {
    var onChange: ((PresenceSignals.Battery?) -> Void)?
    private var observers: [NSObjectProtocol] = []

    func start() {
        let device = UIDevice.current
        device.isBatteryMonitoringEnabled = true
        let center = NotificationCenter.default
        for name in [UIDevice.batteryLevelDidChangeNotification, UIDevice.batteryStateDidChangeNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.emit() }
            })
        }
        emit()
    }

    private func emit() {
        let device = UIDevice.current
        // -1 / .unknown in the simulator or when monitoring is off.
        guard device.batteryLevel >= 0, device.batteryState != .unknown else { onChange?(nil); return }
        let level = (Double(device.batteryLevel) * 20).rounded() / 20
        let charging = device.batteryState == .charging || device.batteryState == .full
        onChange?(.init(level: level, isCharging: charging))
    }
}
#endif
