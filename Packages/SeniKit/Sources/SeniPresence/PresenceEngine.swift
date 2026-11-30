#if os(iOS)
import Foundation
import Observation
import SeniCore

/// The one place every detector reports to. It stores the raw signals, resolves them into a
/// single `PresenceStatus` (rules live in `PresenceResolver`, SeniCore) and publishes it.
///
/// Never asks for a permission on its own: `start()` only resumes what the user already allowed.
/// Prompts happen from explicit calls (`setHomeHere`, `enableMotion`, alarm authorization).
@MainActor
@Observable
public final class PresenceEngine {
    public static let shared = PresenceEngine()

    public private(set) var status: PresenceStatus?
    public private(set) var signals: PresenceSignals
    public private(set) var home: HomePlace?
    public private(set) var locationAccess: LocationAccess = .notAsked
    public private(set) var motionAccess: MotionActivityReader.Access = .notAsked
    public private(set) var lastError: String?

    /// Called with every status change. Where the backend sync goes.
    @ObservationIgnored public var onPublish: ((PresenceStatus?) -> Void)?

    @ObservationIgnored private let store: PresenceStore
    @ObservationIgnored private let location = LocationAuthorizer()
    @ObservationIgnored private let geofence = HomeGeofence()
    @ObservationIgnored private let motion = MotionActivityReader()
    @ObservationIgnored private let battery = BatteryReader()
    @ObservationIgnored private var started = false

    public init(store: PresenceStore = PresenceStore()) {
        self.store = store
        self.signals = store.loadSignals()
        self.home = store.loadHome()
        self.status = store.loadStatus()

        geofence.onChange = { [weak self] isHome, at in
            self?.ingest { $0.place = .init(isHome: isHome, at: at) }
            // Leaving home is the moment "yolda" matters; grab the latest activity once.
            if !isHome { self?.motion.refreshLatest() }
        }
        motion.onChange = { [weak self] m in self?.ingest { $0.motion = m } }
        battery.onChange = { [weak self] b in self?.ingest { $0.battery = b } }
        location.onChange = { [weak self] access in self?.locationChanged(access) }
    }

    // MARK: Lifecycle

    /// Call at launch (also background relaunches from a geofence event) and when the app
    /// becomes active. Resumes only what is already permitted; shows no prompts.
    public func start() {
        signals = store.loadSignals() // intents may have written while we were away
        locationAccess = location.access
        motionAccess = MotionActivityReader.access
        if !started {
            started = true
            battery.start()
            if let home, locationAccess.canMonitor { geofence.start(home: home, always: locationAccess == .always) }
            if motionAccess == .allowed { motion.start() }
            if #available(iOS 26.0, *) { WakeAlarmService.shared.resumeIfAllowed() }
        } else if motionAccess == .allowed {
            motion.refreshLatest()
        }
        recompute()
    }

    // MARK: Home (location)

    /// Asks for location (While Using, then the Always upgrade), reads one fix and makes it home.
    /// Show the value first ("eve gelince otomatik 'Evde' olursun") before calling this.
    public func setHomeHere(radius: Double = 150) async {
        lastError = nil
        do {
            let access = await location.requestWhenInUse()
            guard access.canMonitor else { lastError = "Konum izni verilmedi."; return }
            let fix = try await location.currentLocation()
            let place = HomePlace(latitude: fix.coordinate.latitude, longitude: fix.coordinate.longitude, radius: radius)
            home = place
            store.save(place)
            // We just stood here, so we are home.
            ingest { $0.place = .init(isHome: true, at: Date()) }
            geofence.start(home: place, always: location.access == .always)
            if location.access != .always { location.requestAlwaysUpgrade() }
        } catch {
            lastError = "Konum alınamadı."
        }
    }

    public func clearHome() {
        geofence.stop()
        home = nil
        store.save(nil as HomePlace?)
        ingest { $0.place = nil }
    }

    private func locationChanged(_ access: LocationAccess) {
        locationAccess = access
        guard let home else { return }
        if access.canMonitor { geofence.start(home: home, always: access == .always) } else { geofence.stop() }
    }

    // MARK: Motion

    /// Shows the Motion & Fitness prompt the first time.
    public func enableMotion() {
        motion.start()
        // The prompt answer arrives asynchronously; re-read a moment later.
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            motionAccess = MotionActivityReader.access
        }
    }

    // MARK: Manual + Focus (called from App Intents)

    public func setManual(_ state: PresenceState) {
        ingest { $0.manual = .init(state: state, at: Date()) }
    }

    /// "Uyandım": ends sleeping (focus or manual) right now.
    public func markAwake() {
        ingest {
            $0.awakeAt = Date()
            if $0.manual?.state == .sleeping { $0.manual = nil }
        }
    }

    public func focusChanged(_ mode: PresenceSignals.FocusMode) {
        ingest { $0.focus = .init(mode: mode, at: Date()) }
    }

    func nextAlarmChanged(_ date: Date?) {
        guard signals.nextAlarm != date else { return }
        ingest { $0.nextAlarm = date }
    }

    // MARK: Resolve + publish

    func ingest(_ change: (inout PresenceSignals) -> Void) {
        signals = store.loadSignals()
        change(&signals)
        store.save(signals)
        recompute()
    }

    private func recompute() {
        let next = PresenceResolver.resolve(signals, previous: status)
        // updatedAt always moves; publish only real changes.
        let changed = next?.state != status?.state || next?.source != status?.source
            || next?.batteryLevel != status?.batteryLevel || next?.isCharging != status?.isCharging
            || next?.nextAlarm != status?.nextAlarm
        status = next
        store.save(next)
        guard changed else { return }
        // TODO(backend): push `next` (state, source, since, battery, nextAlarm; never coordinates)
        // to the corner, then reload widget timelines (WidgetCenter) once the extension exists.
        onPublish?(next)
    }

    /// Wipes local presence data (testing / sign-out).
    public func reset() {
        if home != nil { geofence.stop() }
        motion.stop()
        store.reset()
        signals = PresenceSignals()
        home = nil
        status = nil
        onPublish?(nil)
    }
}
#endif
