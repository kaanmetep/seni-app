#if os(iOS)
import Foundation
import Observation
import SeniCloud
import SeniCore
import SeniDesign
import SeniPresence
import SwiftUI
#if canImport(WidgetKit)
import WidgetKit
#endif

/// The live corner: the latest snapshot, kept fresh while the app is open (quiet polling +
/// pushes + pull to refresh), and every action the home screen offers. Actions update the
/// screen optimistically and roll back if the server says no.
@MainActor
@Observable
public final class CornerModel {
    public private(set) var snapshot: CornerSnapshot?
    public private(set) var isRefreshing = false
    /// A short sentence after a failed action (fades by itself).
    public var notice: String?
    /// Bumped when a nudge from someone else arrives while the app is open (drives the heart).
    public private(set) var receivedBeat = 0

    /// Shows the notification primer on home (set once, after onboarding, while iOS hasn't asked yet).
    public var asksForNotifications = false
    /// What "Bildirimleri aç" does (the system prompt + push registration).
    @ObservationIgnored public var onAllowNotifications: (() -> Void)?

    /// Called when the session is gone (signed out elsewhere, account deleted).
    @ObservationIgnored public var onSignedOut: (() -> Void)?
    /// Called after the user left the corner or deleted their account.
    @ObservationIgnored public var onLeft: (() -> Void)?

    @ObservationIgnored private let cloud: SeniCloud
    @ObservationIgnored private var poller: Task<Void, Never>?
    @ObservationIgnored private var lastSeenNudge: Date?

    public init(cloud: SeniCloud = .shared, cached: CornerSnapshot? = SnapshotCache.load()) {
        self.cloud = cloud
        self.snapshot = cached
        self.lastSeenNudge = cached?.lastNudge?.at
    }

    public var kind: ConnectionKind { snapshot?.kind ?? .love }

    #if DEBUG
    /// Screenshots and edge cases: a local snapshot, no network (`-seniFixture name`).
    @ObservationIgnored public private(set) var isFixture = false
    public func loadFixture(_ name: String) {
        guard let s = Fixtures.snapshot(name) else { return }
        isFixture = true
        snapshot = s
    }
    #else
    private let isFixture = false
    #endif

    // MARK: Refresh

    public func refresh() async {
        if isFixture { return }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let next = try await cloud.snapshot()
            if let nudge = next?.lastNudge, nudge.at > (lastSeenNudge ?? .distantPast),
               Date().timeIntervalSince(nudge.at) < 15 * 60 {
                receivedKind = nudge.kind
                receivedBeat += 1
            }
            lastSeenNudge = next?.lastNudge?.at ?? lastSeenNudge
            withAnimation(Motion.ease(0.6)) { snapshot = next }
            Self.reloadWidgets()
            if next == nil { onLeft?() }
        } catch CloudError.notSignedIn {
            onSignedOut?()
        } catch {
            // offline: keep showing the cached corner
        }
    }

    /// Polls every 20 s while the screen is visible (the push path makes it instant when it works).
    public func startLive() {
        guard poller == nil else { return }
        poller = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(for: .seconds(20))
            }
        }
    }

    public func stopLive() {
        poller?.cancel()
        poller = nil
    }

    // MARK: Actions

    /// The kind of the last nudge that arrived while the app was open ("beat" plays the heartbeat).
    public private(set) var receivedKind: String?

    /// "Özledim" / "Dürt" / "Herkesi çağır"; `heartbeat` = hold the heart ("kalp atışı").
    public func sendNudge(heartbeat: Bool = false) async {
        guard let s = snapshot, !s.isWaitingForOthers else { return }
        let kind = heartbeat ? "beat" : (s.kind == .love ? "miss" : (s.kind == .bff ? "poke" : "call"))
        if isFixture { return }
        do {
            try await cloud.sendNudge(s.id, kind: kind)
        } catch let error as CloudError {
            if error.code != "too_fast" { show(error.message) }
        } catch {}
    }

    public func setStatus(_ state: PresenceState) async {
        mutateMe { $0.status = CornerSnapshot.Status(state: state.rawValue, source: "manual", since: Date(), updatedAt: Date()) }
        if isFixture { return }
        // tell the on-device engine too, so the next automatic sync doesn't undo the choice
        #if os(iOS)
        PresenceEngine.shared.setManual(state)
        #endif
        do {
            try await cloud.setStatus(state, source: .manual)
        } catch let error as CloudError {
            show(error.message)
        } catch {}
        await refresh()
    }

    /// +1 / −1 on a "kim önde" tracker, for me.
    public func bump(_ trackerID: String, delta: Int = 1) async {
        guard let s = snapshot else { return }
        let key = s.me.uuidString.lowercased()
        mutate { snap in
            guard let i = snap.trackers.firstIndex(where: { $0.id == trackerID }) else { return }
            snap.trackers[i].counts[key] = max((snap.trackers[i].counts[key] ?? 0) + delta, 0)
        }
        if isFixture { return }
        do {
            try await cloud.bump(s.id, tracker: trackerID, delta: delta)
        } catch let error as CloudError {
            show(error.message)
            await refresh()
        } catch {}
        Self.reloadWidgets()
    }

    public func setReunion(_ date: Date?) async {
        guard let s = snapshot else { return }
        mutate { $0.reunion = date }
        if isFixture { return }
        try? await cloud.updateCorner(s.id, reunion: date, clearReunion: date == nil)
        await refresh()
    }

    public func setSince(_ date: Date) async {
        guard let s = snapshot else { return }
        mutate { $0.since = date }
        if isFixture { return }
        try? await cloud.updateCorner(s.id, since: date)
        await refresh()
    }

    public func setGroupName(_ name: String) async {
        guard let s = snapshot else { return }
        mutate { $0.name = name }
        if isFixture { return }
        try? await cloud.updateCorner(s.id, name: name)
        await refresh()
    }

    public func setMyName(_ name: String) async {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        mutateMe { $0.name = name }
        if isFixture { return }
        do { try await cloud.setMyName(name) } catch let error as CloudError { show(error.message) } catch {}
        await refresh()
    }

    public func setTrackers(_ trackers: [Tracker]) async {
        guard let s = snapshot else { return }
        if isFixture {
            mutate { snap in
                snap.trackers = trackers.map { t in
                    snap.trackers.first { $0.id == t.id } ?? .init(id: t.id, title: t.title, style: t.style, isCustom: t.isCustom)
                }
            }
            return
        }
        do { try await cloud.setTrackers(s.id, trackers) } catch let error as CloudError { show(error.message) } catch {}
        await refresh()
    }

    /// "Mesafe" tile, one tap: turn sharing on, ask for location if needed, upload a coarse fix.
    public func startSharingDistance() async {
        if isFixture { return }
        UserDefaults.standard.set(true, forKey: SharedSettings.shareDistanceKey)
        guard let fix = await PresenceEngine.shared.coarseLocation(askIfNeeded: true) else {
            show(String(localized: "Konum izni kapalı. Ayarlar'dan açınca mesafe görünür."))
            return
        }
        try? await cloud.setLocation(latitude: fix.latitude, longitude: fix.longitude)
        await refresh()
    }

    /// Settings toggle off: forget the shared position on the server right away.
    public func stopSharingDistance() async {
        UserDefaults.standard.set(false, forKey: SharedSettings.shareDistanceKey)
        if isFixture { return }
        try? await cloud.clearLocation()
        await refresh()
    }

    /// "Adım" tile, one tap: turn sharing on and upload today's steps.
    public func startSharingSteps() async {
        if isFixture { return }
        UserDefaults.standard.set(true, forKey: SharedSettings.shareStepsKey)
        guard let steps = await PresenceEngine.shared.stepsToday() else {
            show(String(localized: "Hareket izni kapalı. Ayarlar'dan açınca adımların görünür."))
            return
        }
        try? await cloud.setSteps(steps)
        await refresh()
    }

    public func leave() async -> Bool {
        guard let s = snapshot else { return false }
        do {
            try await cloud.leaveCorner(s.id)
            SnapshotCache.clear()
            snapshot = nil
            Self.reloadWidgets()
            onLeft?()
            return true
        } catch let error as CloudError {
            show(error.message)
            return false
        } catch { return false }
    }

    public func signOut() async {
        await cloud.signOut()
        snapshot = nil
        Self.reloadWidgets()
        onSignedOut?()
    }

    public func deleteAccount() async -> Bool {
        do {
            try await cloud.deleteAccount()
            snapshot = nil
            Self.reloadWidgets()
            onSignedOut?()
            return true
        } catch let error as CloudError {
            show(error.message)
            return false
        } catch { return false }
    }

    // MARK: Helpers

    private func mutate(_ change: (inout CornerSnapshot) -> Void) {
        guard var s = snapshot else { return }
        change(&s)
        withAnimation(Motion.ease(0.45)) { snapshot = s }
        if !isFixture { SnapshotCache.save(s) }
    }

    private func mutateMe(_ change: (inout CornerSnapshot.Member) -> Void) {
        mutate { snap in
            guard let i = snap.members.firstIndex(where: { $0.id == snap.me }) else { return }
            change(&snap.members[i])
        }
    }

    private func show(_ text: String) {
        withAnimation(Motion.ease(0.4)) { notice = text }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(3.5))
            withAnimation(Motion.ease(0.6)) { self?.notice = nil }
        }
    }

    public static func reloadWidgets() {
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
}
#endif
