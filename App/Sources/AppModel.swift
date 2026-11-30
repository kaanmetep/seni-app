import Observation
import SeniCloud
import SeniCore
import SeniHome
import SeniPresence
import SeniStore
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Decides what the app shows and keeps the background plumbing running:
///   no account / no corner → onboarding
///   corner, nobody subscribed → paywall (locked)
///   corner + subscription (anyone's) → home
/// Also: pushes the subscription expiry to the corner, the automatic status to the server,
/// the opt-in distance and steps, and the push token.
@MainActor
@Observable
final class AppModel {
    enum Phase: Equatable { case launching, onboarding, locked, home }

    private(set) var phase: Phase = .launching
    let corner = CornerModel()
    let subs = Subscriptions.shared
    /// A key that arrived through a link before the user had a corner.
    var pendingJoinCode: String?

    private let cloud = SeniCloud.shared
    private var booted = false

    func boot() async {
        guard !booted else { return }
        booted = true
        subs.onRenewal = { [weak self] until in Task { await self?.pushPremium(until) } }
        subs.start()
        corner.onSignedOut = { [weak self] in
            Self.forgetLocalState(account: true)
            self?.route(to: .onboarding)
        }
        corner.onLeft = { [weak self] in
            Self.forgetLocalState(account: false)
            self?.route(to: .onboarding)
        }
        PresenceEngine.shared.onPublish = { status in
            guard let status else { return }
            Task { await SeniCloud.shared.syncPresence(status) }
        }
        #if DEBUG
        // `-seniFixture crew6` opens home on a local snapshot (screenshots, edge cases);
        // `-seniSignIn` with `-seniTestUser email pw` signs in at launch (simulator E2E).
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-seniFixture"), i + 1 < args.count {
            let name = args[i + 1]
            corner.loadFixture(name == "locked" ? "pair" : name)
            return route(to: name == "locked" ? .locked : .home)
        }
        if args.contains("-seniSignOut") {
            await cloud.signOut()
            Self.forgetLocalState(account: true)
        }
        if args.contains("-seniSignIn"), let i = args.firstIndex(of: "-seniTestUser"), i + 2 < args.count {
            await cloud.signOut()
            Self.forgetLocalState(account: true)
            _ = try? await cloud.signInWithPassword(email: args[i + 1], password: args[i + 2])
        }
        #endif
        await reload()
    }

    /// Re-reads the corner and routes. Offline with a cached corner still opens the app.
    func reload() async {
        #if DEBUG
        if corner.isFixture { return }
        #endif
        guard await cloud.isSignedIn else { return route(to: .onboarding) }
        await corner.refresh()
        guard let snap = corner.snapshot else { return route(to: .onboarding) }
        await subs.refreshEntitlement()
        if let until = subs.activeUntil, until > (snap.premiumUntil ?? .distantPast) { await pushPremium(until) }
        route(to: isEntitled ? .home : .locked)
        if phase == .home { await afterHome() }
    }

    /// After leaving (account = false) or signing out / deleting the account (true): nothing of the
    /// previous connection or person may show up again (old names in onboarding, "Arda'yı bekliyoruz",
    /// the cached snapshot in widgets). Signing out also forgets this phone's home point and sharing.
    static func forgetLocalState(account: Bool) {
        SnapshotCache.clear()
        DraftStore().reset()
        if account {
            PresenceEngine.shared.reset()
            let defaults = UserDefaults.standard
            defaults.removeObject(forKey: SharedSettings.shareDistanceKey)
            defaults.removeObject(forKey: SharedSettings.shareStepsKey)
            defaults.removeObject(forKey: "seni.wakeAlarm")
            if #available(iOS 26.0, *) { WakeAlarmService.shared.cancelAll() }
        }
        CornerModel.reloadWidgets()
    }

    var isEntitled: Bool {
        subs.isSubscribed || (corner.snapshot?.isPremium() ?? false)
    }

    private func route(to next: Phase) {
        guard phase != next else { return }
        withAnimation(.easeInOut(duration: 0.6)) { phase = next }
    }

    /// Called by onboarding once the user is in a corner (created or joined).
    func onboardingFinished() async {
        await reload()
        guard phase == .home else { return }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        guard settings.authorizationStatus == .notDetermined else { return }
        corner.onAllowNotifications = { [weak self] in Task { await self?.askForNotifications() } }
        try? await Task.sleep(for: .seconds(1.6))   // let home arrive first
        corner.asksForNotifications = true
    }

    func unlocked() async {
        if let until = subs.activeUntil { await pushPremium(until) }
        await reload()
    }

    private func pushPremium(_ until: Date) async {
        guard let id = corner.snapshot?.id else { return }
        try? await cloud.setPremium(id, until: until)
    }

    // MARK: Foreground work

    /// Status, distance and steps, whenever the app comes forward.
    func afterHome() async {
        PresenceEngine.shared.start()
        if let status = PresenceEngine.shared.status { await cloud.syncPresence(status) }
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: SharedSettings.shareDistanceKey) {
            if let fix = await PresenceEngine.shared.coarseLocation() {
                try? await cloud.setLocation(latitude: fix.latitude, longitude: fix.longitude)
            }
        } else {
            try? await cloud.clearLocation()
        }
        if defaults.bool(forKey: SharedSettings.shareStepsKey), let steps = await PresenceEngine.shared.stepsToday() {
            try? await cloud.setSteps(steps)
        }
        await corner.refresh()
    }

    // MARK: Notifications

    func askForNotifications() async {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        #if canImport(UIKit)
        if granted { UIApplication.shared.registerForRemoteNotifications() }
        #endif
    }

    func registerPushIfAllowed() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        #if canImport(UIKit)
        if settings.authorizationStatus == .authorized { UIApplication.shared.registerForRemoteNotifications() }
        #endif
    }

    func didRegister(token: Data) {
        let hex = token.map { String(format: "%02x", $0) }.joined()
        #if DEBUG
        let sandbox = true
        #else
        let sandbox = false
        #endif
        Task { try? await cloud.setPushToken(hex, sandbox: sandbox) }
    }

    // MARK: Links

    /// seni://j/KEY or https://getseni.app/j/KEY
    func open(_ url: URL) {
        let parts = url.pathComponents.filter { $0 != "/" }
        let key: String?
        if url.scheme == "seni", url.host == "j" { key = parts.first }
        else if let i = parts.firstIndex(of: "j"), i + 1 < parts.count { key = parts[i + 1] }
        else { key = nil }
        guard let key, phase == .onboarding || phase == .launching else { return }
        pendingJoinCode = key
    }
}

extension SeniCloud {
    /// Mirrors the resolved on-device status (never coordinates) to the corner.
    func syncPresence(_ status: PresenceStatus) async {
        try? await setStatus(status.state, source: status.source, since: status.since,
                             battery: status.batteryLevel, charging: status.isCharging, nextAlarm: status.nextAlarm)
    }
}
