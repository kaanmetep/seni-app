#if os(iOS)
import Foundation
import Observation
import SeniCloud
import SeniCore
import SeniDesign
import SeniPresence
import SwiftUI
import UserNotifications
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

    /// The permission guide, full screen over home: right after sign-up, from the 21:00
    /// "Evde misin?" reminder, or from the warning tile.
    public var setup: SetupRequest?
    /// Whether APNs gave this phone a token (nil = not known yet). Set by the app delegate.
    public var pushRegistered: Bool?
    /// Something that worked after setup broke (a permission taken back): a quiet tile on home.
    public var setupWarning: SetupIssue?
    /// Someone joined since the last snapshot: home shows their arrival once ("Ece geldi.").
    public var arrived: CornerSnapshot.Member?

    /// Called when the session is gone (signed out elsewhere, account deleted).
    @ObservationIgnored public var onSignedOut: (() -> Void)?
    /// Called after the user left the corner or deleted their account.
    @ObservationIgnored public var onLeft: (() -> Void)?

    @ObservationIgnored private let cloud: SeniCloud
    @ObservationIgnored private var poller: Task<Void, Never>?

    public init(cloud: SeniCloud = .shared, cached: CornerSnapshot? = SnapshotCache.load()) {
        self.cloud = cloud
        self.snapshot = cached
    }

    public var kind: ConnectionKind { snapshot?.kind ?? .love }

    #if DEBUG
    /// Screenshots and edge cases: a local snapshot, no network (`-seniFixture name`).
    @ObservationIgnored public internal(set) var isFixture = false
    public func loadFixture(_ name: String) {
        guard let s = Fixtures.snapshot(name) else { return }
        isFixture = true
        snapshot = s
    }
    #else
    private var isFixture = false
    #endif

    // MARK: Refresh

    public func refresh() async {
        if isFixture { return }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let next = try await cloud.snapshot()
            noticeArrivals(from: snapshot, to: next)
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

    /// Marks / unmarks today on a goal, for me.
    public func toggleGoalToday(_ trackerID: String) async {
        guard let s = snapshot else { return }
        let key = s.me.uuidString.lowercased()
        let today = Date()
        let day = GoalWeek.key(today)
        mutate { snap in
            guard let i = snap.trackers.firstIndex(where: { $0.id == trackerID }) else { return }
            var mine = snap.trackers[i].days[key] ?? []
            if let j = mine.firstIndex(of: day) { mine.remove(at: j) } else { mine.append(day) }
            snap.trackers[i].days[key] = mine
        }
        if isFixture { return }
        do {
            try await cloud.toggleGoalDay(s.id, tracker: trackerID, day: today)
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

    #if DEBUG
    /// Developer reset (Settings › Geliştirici, Debug builds only): deletes the account on the
    /// server like "Hesabımı sil", then forgets everything this phone kept (onboarding answers,
    /// first-launch animations, setup log, home point, pending reminders) and returns to the very
    /// first screen. iOS permissions survive; only deleting the app resets those.
    public func devResetEverything() async -> Bool {
        if !isFixture {
            do { try await cloud.deleteAccount() }
            catch CloudError.notSignedIn { /* already gone: still wipe the phone */ }
            catch let error as CloudError { show(error.message); return false }
            catch { show(String(localized: "Sunucuya ulaşılamadı.")); return false }
        }
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
        if let id = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: id) }
        snapshot = nil
        Self.reloadWidgets()
        onSignedOut?()   // AppModel: forgets the rest (presence, alarms, caches) and shows onboarding
        return true
    }
    #endif

    #if DEBUG
    // MARK: Developer previews (Settings › Geliştirici)

    /// Non-nil while home shows a local preview instead of the server: the banner's text.
    public private(set) var devPreview: String?
    @ObservationIgnored private var devReal: CornerSnapshot?
    @ObservationIgnored private var devWasFixture = false

    /// The other person as the preview uses them: the real partner, or a stand-in named after
    /// the one onboarding waited for.
    private func devPartner(_ s: CornerSnapshot) -> CornerSnapshot.Member {
        if let p = s.partner { return p }
        let name = DraftStore().load()?.otherName.trimmingCharacters(in: .whitespacesAndNewlines)
        let now = Date()
        return .init(id: UUID(), name: (name?.isEmpty == false ? name! : "Ece"), joinedAt: now,
                     status: .init(state: "home", source: "manual", since: now, updatedAt: now, battery: 0.64), km: 3.2)
    }

    private func devBegin(_ label: String) -> CornerSnapshot? {
        guard let s = devReal ?? snapshot else { return nil }
        if devReal == nil { devReal = s; devWasFixture = isFixture }
        stopLive()
        isFixture = true          // no server: refresh and actions stay local
        devPreview = label
        return s
    }

    /// "Partner davetle katıldı": home goes back to waiting for a moment, then they arrive,
    /// exactly as the real join plays on this phone.
    public func devSimulateJoin() async {
        guard let real = devBegin(String(localized: "Katılma önizlemesi")) else { return }
        let partner = devPartner(real)
        var before = real
        before.members.removeAll { $0.id != real.me }
        withAnimation(Motion.ease(0.5)) { snapshot = before }
        try? await Task.sleep(for: .seconds(2.2))
        var after = before
        after.members.append(.init(id: partner.id, name: partner.name, joinedAt: Date(), status: nil, km: nil))
        noticeArrivals(from: before, to: after)
        withAnimation(Motion.ease(0.6)) { snapshot = after }
    }

    /// The same corner seen from the other phone: `me` becomes them.
    public func devViewAsPartner() {
        guard let real = devBegin("") else { return }
        let partner = devPartner(real)
        var flipped = real
        if !flipped.members.contains(where: { $0.id == partner.id }) { flipped.members.append(partner) }
        // the distance lives on "the other one": hand it over to me
        if let i = flipped.members.firstIndex(where: { $0.id == real.me }) { flipped.members[i].km = partner.km }
        flipped.me = partner.id
        devPreview = String(localized: "\(TurkishSuffix.genitive(HomeCopy.first(partner.name))) gözünden")
        withAnimation(Motion.ease(0.6)) { snapshot = flipped }
    }

    /// Back to the real corner.
    public func devEndPreview() async {
        guard let real = devReal else { return }
        withAnimation(Motion.ease(0.5)) { snapshot = real }
        isFixture = devWasFixture
        devReal = nil
        devPreview = nil
        arrived = nil
        if !isFixture { startLive() }
    }
    #endif

    // MARK: Helpers

    /// A new member in the same corner = someone just joined through the invite.
    private func noticeArrivals(from old: CornerSnapshot?, to new: CornerSnapshot?) {
        guard let old, let new, old.id == new.id else { return }
        if let first = new.others.first(where: { m in !old.others.contains { $0.id == m.id } }) {
            arrived = first
        }
    }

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
