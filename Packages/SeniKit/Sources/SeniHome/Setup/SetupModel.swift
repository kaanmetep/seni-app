#if os(iOS)
import Network
import Observation
import SeniCloud
import SeniCore
import SeniDesign
import SeniPresence
import SwiftUI
import UIKit
import UserNotifications
import WidgetKit

/// The brain of the setup guide. Reads the phone into `SetupFacts`, asks one permission at a
/// time, watches what happened (iOS gives no callback for several prompts, so it infers from
/// the app going inactive → active), fixes what it can by itself and keeps a short log that is
/// attached when the user writes to us.
///
/// Automatic actions:
///  - back from Settings / a system prompt → everything is re-read; a fixed step moves on by itself
///  - "Always" prompt never appeared (iOS shows it once per install) → straight to the Settings route
///  - weak first location fix → retried up to twice, best one kept (PresenceEngine)
///  - push registration failed → retried once quietly
///  - not home during setup → location is asked now, and a 21:00 reminder asks "evde misin?"
///  - the same step failing twice, or 90 s on one step → "Takıldın mı? Bize yaz" comes forward
@MainActor
@Observable
public final class SetupModel {
    public enum Mode: Equatable { case firstRun, review }

    /// What a step looks like right now.
    public enum Phase: Equatable {
        case idle
        /// A system prompt is (probably) on screen.
        case asking
        case done
        /// The answer was "no" or something failed; the issue says what and how to fix it.
        case problem(SetupIssue.Code)
        /// Waiting for something the user does outside seni (Focus test, Settings).
        case waiting
    }

    public let mode: Mode
    public let shares: Set<LiveShare>
    public let steps: [SetupStep]

    public private(set) var facts = SetupFacts()
    public private(set) var index = 0
    /// Opened from the summary ("Aç" / "Düzelt"): only these steps, then straight back to the
    /// summary, no walking through the rest again (Kaan 2026-12-10). nil = the normal walk.
    public private(set) var fixing: Set<SetupStep>?
    public private(set) var phase: Phase = .idle
    public private(set) var finished = false
    /// Shows the "Takıldın mı?" support row on the current step.
    public private(set) var looksStuck = false
    /// The step the user said "Sonra" to.
    public private(set) var skipped: Set<SetupStep> = []
    /// "Evde değilim" was chosen: home is saved later.
    public private(set) var notHomeNow = false

    @ObservationIgnored let presence = PresenceEngine.shared
    @ObservationIgnored private let log = SetupLog()
    @ObservationIgnored private var failures: [SetupStep: Int] = [:]
    @ObservationIgnored private var stepStarted = Date()
    @ObservationIgnored private var stuckTimer: Task<Void, Never>?
    @ObservationIgnored private var askedAt: Date?
    @ObservationIgnored private var wentInactive = false
    @ObservationIgnored private let path = NWPathMonitor()
    @ObservationIgnored var pushRegistered: () -> Bool? = { nil }
    @ObservationIgnored var retryPush: () -> Void = {}

    public init(shares: Set<LiveShare>, mode: Mode = .firstRun, numbers: Set<SetupStep> = []) {
        self.mode = mode
        self.shares = shares
        var alarms = false
        if #available(iOS 26.0, *) { alarms = true }
        self.steps = SetupDiagnosis.steps(for: shares, alarmsSupported: alarms, numbers: numbers)
        path.pathUpdateHandler = { [weak self] p in
            let online = p.status == .satisfied
            Task { @MainActor in self?.facts.online = online }
        }
        path.start(queue: .main)
        if mode == .review { finished = true }
    }

    deinit { path.cancel() }

    public var step: SetupStep? { finished ? nil : steps[safe: index] }

    /// Per step: does it work right now (the progress rail lights only these).
    public var litSteps: [Bool] {
        steps.enumerated().map { i, s in
            (i == index && phase == .done) || (SetupDiagnosis.isRelevant(s, facts) && SetupDiagnosis.isDone(s, facts))
        }
    }

    /// The Focus test ran and the filter never arrived.
    public private(set) var failedSleepTest = false
    public var issues: [SetupIssue] { SetupDiagnosis.issues(facts, shares: shares) }
    public var blockingCount: Int { issues.filter { $0.weight == .blocking }.count }

    // MARK: Reading the phone

    public func refresh() async {
        presence.refreshAccess()
        var f = facts
        let n = await UNUserNotificationCenter.current().notificationSettings()
        switch n.authorizationStatus {
        case .authorized, .provisional, .ephemeral: f.notifications = .granted
        case .denied: f.notifications = .denied
        default: f.notifications = .notAsked
        }
        f.pushRegistered = pushRegistered()
        f.locationServicesOn = await PresenceEngine.locationServicesOn()
        switch presence.locationAccess {
        case .notAsked: f.location = .notAsked
        case .denied: f.location = .denied
        case .whenInUse: f.location = .whenInUse
        case .always: f.location = .always
        }
        f.preciseLocation = presence.preciseLocation
        f.homeSet = presence.home != nil
        f.homeAccuracy = presence.home?.accuracy
        switch presence.motionAccess {
        case .allowed: f.motion = .granted
        case .denied: f.motion = .denied
        case .restricted: f.motion = .restricted
        case .unavailable: f.motion = .unavailable
        case .notAsked: f.motion = .notAsked
        }
        f.focusFilterSeenAt = presence.signals.focus?.at
        f.sharesDistance = UserDefaults.standard.bool(forKey: SharedSettings.shareDistanceKey)
        f.sharesSteps = UserDefaults.standard.bool(forKey: SharedSettings.shareStepsKey)
        if #available(iOS 26.0, *) { f.alarm = WakeAlarmService.shared.permission } else { f.alarm = .unavailable }
        let widgets = await Self.installedWidgets()
        f.homeWidget = widgets.contains { !$0.isAccessory }
        f.lockWidget = widgets.contains { $0.isAccessory }
        f.lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
        f.backgroundRefreshOn = UIApplication.shared.backgroundRefreshStatus == .available
        if f != facts {
            if f.location != facts.location { log.add("konum \(facts.location.rawValue) → \(f.location.rawValue)") }
            if f.notifications != facts.notifications { log.add("bildirim → \(f.notifications.rawValue)") }
            if f.motion != facts.motion { log.add("hareket → \(f.motion.rawValue)") }
            if f.homeWidget != facts.homeWidget || f.lockWidget != facts.lockWidget {
                log.add("widget: ana ekran \(f.homeWidget), kilit \(f.lockWidget)")
            }
            facts = f
        }
    }

    // MARK: Flow

    public func begin() async {
        log.add("kurulum açıldı (\(mode == .firstRun ? "ilk" : "ayarlar"), \(steps.map(\.rawValue).joined(separator: ",")))")
        await refresh()
        if mode == .firstRun { settle(); armStuckTimer() }
    }

    /// Moves to the next step that still needs the user. Already-done steps are skipped
    /// (someone who allowed notifications before doesn't see that page again).
    private func settle() {
        while let step, SetupDiagnosis.isDone(step, facts) || !SetupDiagnosis.isRelevant(step, facts) {
            index += 1
        }
        if index >= steps.count { finish() }
    }

    public func next() {
        guard !finished else { return }
        if let fixing {
            // only the rest of what was opened from the summary, then back to it
            if let i = steps.indices.first(where: { $0 > index && fixing.contains(steps[$0])
                && SetupDiagnosis.isRelevant(steps[$0], facts) && !SetupDiagnosis.isDone(steps[$0], facts) }) {
                index = i
                phase = .idle
                looksStuck = false
                stepStarted = Date()
                armStuckTimer()
            } else {
                self.fixing = nil
                finish()
            }
            Haptics.softBeat()
            return
        }
        index += 1
        phase = .idle
        looksStuck = false
        stepStarted = Date()
        settle()
        armStuckTimer()
        Haptics.softBeat()
    }

    public func skip() {
        guard let step else { return }
        skipped.insert(step)
        log.add("\(step.rawValue): sonra")
        next()
    }

    /// Jumps back to one step (from the summary's "Düzelt").
    public func open(_ step: SetupStep, along: [SetupStep] = []) {
        guard let i = steps.firstIndex(of: step) else { return }
        fixing = Set(along).union([step])
        skipped.remove(step)
        finished = false
        index = i
        phase = .idle
        stepStarted = Date()
        armStuckTimer()
    }

    private func finish() {
        finished = true
        phase = .idle
        stuckTimer?.cancel()
        log.add("bitti; sorunlar: \(issues.map(\.code.rawValue).joined(separator: ",").ifEmpty("yok"))")
        Self.rememberIssues(issues)
    }

    // MARK: The primary button of each step

    public func primary() async {
        guard let step else { return }
        switch step {
        case .notifications: await askNotifications()
        case .home: await saveHome()
        case .always: askAlways()
        case .motion: await askMotion()
        case .distance: await shareDistance()
        case .steps: await shareSteps()
        case .sleep: startFocusTest()
        case .alarm: await askAlarm()
        case .widget, .lockWidget: startWidgetWait()
        }
    }

    /// iOS has no API to add a widget: the user leaves for the home screen, and when seni comes
    /// back to the front WidgetCenter tells whether one is there now.
    private func startWidgetWait() {
        phase = .waiting
        wentInactive = false
        stepStarted = Date()
        log.add(step == .lockWidget ? "widget: kilit ekranına gitti" : "widget: ana ekrana gitti")
    }

    private func askNotifications() async {
        if facts.notifications == .denied { return openSettings() }
        phase = .asking
        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        if granted { UIApplication.shared.registerForRemoteNotifications() }
        await refresh()
        log.add("bildirim istendi → \(granted)")
        if granted { advanceDone() } else { fail(.notificationsOff) }
    }

    private func saveHome() async {
        if !facts.locationServicesOn { return fail(.locationServicesOff) }
        if facts.location == .denied || (!facts.preciseLocation && facts.location != .notAsked) { return openSettings() }
        phase = .asking
        let result = await presence.setHomeHere(askAlways: false)
        await refresh()
        log.add("ev kaydı → \(result)")
        switch result {
        case .saved:
            notHomeNow = false
            Self.cancelHomeReminder()
            if facts.preciseLocation { advanceDone() } else { fail(.impreciseLocation) }
        case .denied: fail(.locationDenied)
        case .servicesOff: fail(.locationServicesOff)
        case .noFix: fail(.homeMissing)
        }
    }

    /// "Evde değilim": permission now, home later (a reminder at 21:00 if notifications are on).
    public func notHome() async {
        notHomeNow = true
        phase = .asking
        let access = await presence.requestLocation()
        await refresh()
        log.add("evde değil; konum → \(access)")
        if access == .denied { return fail(.locationDenied) }
        await Self.scheduleHomeReminder()
        phase = .idle
        next()
    }

    private func askAlways() {
        phase = .asking
        askedAt = Date()
        wentInactive = false
        presence.requestAlwaysUpgrade()
        log.add("her zaman istendi")
        // iOS shows this prompt once per install. If the app never went inactive, it didn't
        // appear: the only way left is Settings.
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.6))
            guard phase == .asking, !wentInactive, step == .always else { return }
            await refresh()
            if facts.location == .always { return advanceDone() }
            log.add("her zaman penceresi çıkmadı")
            fail(.onlyWhileUsing)
        }
    }

    /// Turns distance sharing on (the app uploads a coarse fix on its next refresh) and asks for
    /// While Using if it was never asked.
    private func shareDistance() async {
        if facts.location == .denied || !facts.locationServicesOn { return openSettings() }
        UserDefaults.standard.set(true, forKey: SharedSettings.shareDistanceKey)
        phase = .asking
        _ = await presence.coarseLocation(askIfNeeded: true)
        await refresh()
        log.add("mesafe → \(facts.location.rawValue)")
        if facts.location == .whenInUse || facts.location == .always { advanceDone() } else { fail(.locationDenied) }
    }

    /// Turns step sharing on; Motion & Fitness is the same permission "Yolda" uses.
    private func shareSteps() async {
        if facts.motion == .denied { return openSettings() }
        if facts.motion == .restricted { return fail(.fitnessTrackingOff) }
        UserDefaults.standard.set(true, forKey: SharedSettings.shareStepsKey)
        phase = .asking
        let access = facts.motion == .granted ? .allowed : await presence.requestMotion()
        await refresh()
        log.add("adım → \(access)")
        switch access {
        case .allowed: advanceDone()
        case .restricted: fail(.fitnessTrackingOff)
        default: fail(.motionDenied)
        }
    }

    private func askMotion() async {
        if facts.motion == .denied { return openSettings() }
        if facts.motion == .restricted { return fail(.fitnessTrackingOff) }
        phase = .asking
        let access = await presence.requestMotion()
        await refresh()
        log.add("hareket → \(access)")
        switch access {
        case .allowed: advanceDone()
        case .restricted: fail(.fitnessTrackingOff)
        default: fail(.motionDenied)
        }
    }

    /// The Focus filter can't be checked by asking iOS; it is proven when it reaches us.
    /// So: "turn Sleep on from Control Center for a second" and watch for it.
    private func startFocusTest() {
        phase = .waiting
        wentInactive = false
        stepStarted = Date()
        log.add("odak testi başladı")
    }

    private func askAlarm() async {
        guard #available(iOS 26.0, *) else { return advanceDone() }
        if facts.alarm == .denied { return openSettings() }
        phase = .asking
        let ok = await WakeAlarmService.shared.requestAuthorization()
        await refresh()
        log.add("alarm → \(ok)")
        if ok { advanceDone() } else { fail(.alarmDenied) }
    }

    // MARK: Watching

    /// From the view's scenePhase: a prompt, Control Center or Settings took the screen.
    public func scene(_ phase: ScenePhase) {
        if phase == .inactive || phase == .background { wentInactive = true; return }
        guard phase == .active else { return }
        Task { @MainActor in
            await refresh()
            react()
        }
    }

    /// Something changed while the guide is open (back from Settings, the Focus filter fired).
    public func react() {
        guard let step else { return }
        if SetupDiagnosis.isDone(step, facts) {
            if case .done = phase { return }
            return advanceDone()
        }
        switch (step, phase) {
        case (.always, .asking) where wentInactive:
            // the prompt was answered and it is still While Using
            if facts.location == .whenInUse { log.add("her zaman: kullanırken kaldı"); fail(.onlyWhileUsing) }
        case (.widget, .waiting) where wentInactive:
            log.add("widget: döndü, widget yok")
            fail(.widgetMissing)
        case (.lockWidget, .waiting) where wentInactive:
            log.add("kilit widget: döndü, widget yok")
            fail(.lockWidgetMissing)
        case (.sleep, .waiting) where wentInactive:
            // came back from Control Center without the filter firing
            log.add("odak testi: filtre gelmedi")
            failedSleepTest = true
            fail(.sleepFilterUnverified)
        default: break
        }
    }

    /// The Focus filter reached seni (PresenceEngine.signals changed).
    public func focusSignal(_ at: Date?) {
        guard let at, at > stepStarted.addingTimeInterval(-2) else { return }
        facts.focusFilterSeenAt = at
        log.add("odak filtresi geldi")
        if step == .sleep { advanceDone() }
    }

    private func advanceDone() {
        phase = .done
        Haptics.heartbeat()
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.1))
            if case .done = phase { next() }
        }
    }

    private func fail(_ code: SetupIssue.Code) {
        phase = .problem(code)
        if let step { failures[step, default: 0] += 1 }
        if (step.flatMap { failures[$0] } ?? 0) >= 2 { looksStuck = true }
        // quiet automatic fix: push registration
        if code == .pushNotRegistered { retryPush() }
    }

    private func armStuckTimer() {
        stuckTimer?.cancel()
        stuckTimer = Task { @MainActor [weak self] in
            // the how-to pages (sleep, widgets) are read and watched first: give them longer
            let howTo: Set<SetupStep> = [.sleep, .widget, .lockWidget]
            let long = self?.step.map(howTo.contains) ?? false
            try? await Task.sleep(for: .seconds(long ? 180 : 90))
            guard !Task.isCancelled, let self, !self.finished else { return }
            self.looksStuck = true
            self.log.add("\(self.step?.rawValue ?? "?"): 90 sn takıldı")
        }
    }

    // MARK: Fixes

    public func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        log.add("ayarlar açıldı")
        phase = .waiting
    }

    public func perform(_ issue: SetupIssue) async {
        switch issue.fix {
        case .openSettings: openSettings()
        case .setHomeHere: open(.home)
        case .retryPush:
            retryPush()
            try? await Task.sleep(for: .seconds(2))
            await refresh()
        case .showSleepHow: open(.sleep)
        case .explain, .none: if let s = issue.step { open(s) }
        }
    }

    // MARK: Support

    /// Everything we know, for "Bize yaz". No coordinates, no names.
    public func diagnostics() -> [String: Any] {
        let device = UIDevice.current
        var facts: [String: String] = [:]
        for (k, v) in self.facts.summary { facts[k] = v }
        return [
            "app": "\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"))",
            "ios": device.systemVersion,
            "model": Self.modelIdentifier,
            "locale": Locale.current.identifier,
            "tz": TimeZone.current.identifier,
            "shares": shares.map(\.rawValue).sorted(),
            "step": step?.rawValue ?? "summary",
            "phase": String(describing: phase),
            "issues": issues.map(\.code.rawValue),
            "facts": facts,
            "log": Array(log.lines.suffix(30)),
        ]
    }

    func logLine(_ s: String) { log.add(s) }

    static var modelIdentifier: String {
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { raw in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
    }

    // MARK: Remembered issues (home's "durumun güncellenmiyor" warning)

    static let knownIssuesKey = "seni.setupKnownIssues"

    static func rememberIssues(_ issues: [SetupIssue]) {
        UserDefaults.standard.set(issues.map(\.code.rawValue), forKey: knownIssuesKey)
    }

    static var knownIssues: Set<SetupIssue.Code> {
        Set((UserDefaults.standard.stringArray(forKey: knownIssuesKey) ?? []).compactMap(SetupIssue.Code.init(rawValue:)))
    }

    /// Sign-out: the log, the remembered issues and a pending reminder belong to the old account.
    public static func forgetLocal() {
        UserDefaults.standard.removeObject(forKey: SetupLog.key)
        UserDefaults.standard.removeObject(forKey: knownIssuesKey)
        cancelHomeReminder()
    }

    /// Something broke since the guide last finished (or the warning was dismissed). Only for
    /// phones that went through the guide once: earlier "no"s are choices, not breakage.
    public static func newlyBroken(pushRegistered: Bool?) async -> SetupIssue? {
        guard UserDefaults.standard.object(forKey: knownIssuesKey) != nil else { return nil }
        let probe = SetupModel(shares: SetupRequest.review.shares, mode: .review)
        probe.pushRegistered = { pushRegistered }
        await probe.refresh()
        return SetupDiagnosis.newlyBroken(probe.issues, since: knownIssues).first
    }

    /// "Tamam" on the warning tile: this state is now the accepted one.
    public static func acceptCurrentIssues(pushRegistered: Bool?) async {
        let probe = SetupModel(shares: SetupRequest.review.shares, mode: .review)
        probe.pushRegistered = { pushRegistered }
        await probe.refresh()
        rememberIssues(probe.issues)
    }

    /// For "Bize yaz" outside the guide: read the phone once, keep the result.
    static var lastDiagnostics: [String: Any]?

    static func prepareDiagnostics(pushRegistered: Bool?) async {
        let probe = SetupModel(shares: SetupRequest.review.shares, mode: .review)
        probe.pushRegistered = { pushRegistered }
        await probe.refresh()
        lastDiagnostics = probe.diagnostics()
    }

    // MARK: Widgets

    struct InstalledWidget { let kind: String; let isAccessory: Bool }

    static func installedWidgets() async -> [InstalledWidget] {
        await withCheckedContinuation { cont in
            WidgetCenter.shared.getCurrentConfigurations { result in
                let list = (try? result.get()) ?? []
                cont.resume(returning: list.map {
                    InstalledWidget(kind: $0.kind,
                                    isAccessory: [.accessoryCircular, .accessoryRectangular, .accessoryInline].contains($0.family))
                })
            }
        }
    }

    // MARK: Home reminder

    static let homeReminderID = "seni.setup.home"

    /// Tonight at 21:00 (tomorrow if it's past): "Evde misin?" → opens the home step.
    static func scheduleHomeReminder() async {
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .authorized else { return }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Evde misin?")
        content.body = String(localized: "Dokun, evini kaydedelim. Sonra eve gelip gitmen kendiliğinden görünür.")
        content.userInfo = ["seni": "setHome"]
        var when = DateComponents()
        when.hour = 21
        let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: false)
        try? await center.add(UNNotificationRequest(identifier: homeReminderID, content: content, trigger: trigger))
    }

    static func cancelHomeReminder() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [homeReminderID])
    }
}

private extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

private extension String {
    func ifEmpty(_ fallback: String) -> String { isEmpty ? fallback : self }
}
#endif
