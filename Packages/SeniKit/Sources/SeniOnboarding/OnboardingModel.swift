import Observation
import SeniCloud
import SeniCore
import SeniDesign
import SwiftUI

/// What onboarding needs from the app without depending on other features:
/// the paywall screen, and the subscription state.
public struct OnboardingServices {
    /// The paywall, shown as a step: (kind, onUnlocked, onBack). Call `onUnlocked` once the user
    /// has an active subscription.
    public var paywall: (_ kind: ConnectionKind, _ onUnlocked: @escaping () -> Void, _ onBack: @escaping () -> Void) -> AnyView
    public var isSubscribed: @MainActor () -> Bool
    /// Expiry of the active subscription, written to the corner so it covers everyone.
    public var subscriptionExpiry: @MainActor () -> Date?

    public init(paywall: @escaping (_ kind: ConnectionKind, _ onUnlocked: @escaping () -> Void, _ onBack: @escaping () -> Void) -> AnyView,
                isSubscribed: @escaping @MainActor () -> Bool,
                subscriptionExpiry: @escaping @MainActor () -> Date?) {
        self.paywall = paywall
        self.isSubscribed = isSubscribed
        self.subscriptionExpiry = subscriptionExpiry
    }

    /// No paywall (previews, tests).
    public static let free = OnboardingServices(paywall: { _, done, _ in AnyView(Button("Devam", action: done)) },
                                                isSubscribed: { true }, subscriptionExpiry: { nil })
}

/// Owns the onboarding state. Every change to the draft is saved immediately,
/// so the app can be killed at any point without losing answers.
@MainActor
@Observable
public final class OnboardingModel {
    private(set) var step: OnboardingStep = .who
    /// The slow opening (mark writes in first, then the words) plays once per launch.
    /// Coming back to the first screen later uses the quick version.
    var openingPlayed = false
    /// Same for the feature intro on the second screen.
    var heroPlayed = false
    /// The three group names have been introduced (coming back skips straight to the choices).
    var groupsPlayed = false
    /// The preview's phone has woken and unlocked once; coming back, it is simply there.
    var previewPlayed = false
    /// The group whose choices are open on the groups screen.
    var activeGroup: TrackerGroup = .now
    /// Direction of the last move, for haptics/analytics later.
    private(set) var movedForward = true

    var draft: OnboardingDraft {
        didSet { store.save(draft) }
    }

    /// A server call is running (buttons show progress and ignore taps).
    var isWorking = false
    /// A sentence to show the user after a failed server call.
    var errorText: String?
    /// The real invite code, once the corner exists on the server.
    var inviteCode: String?
    /// The "Davet kodum var" flow is on screen instead of the steps.
    var isJoining = false
    /// A key that arrived through a link (seni://j/KEY), to prefill the join screen.
    var pendingJoinCode: String?

    @ObservationIgnored let services: OnboardingServices
    @ObservationIgnored private let store: DraftStore
    @ObservationIgnored private let onFinish: (OnboardingDraft) -> Void

    public init(store: DraftStore = DraftStore(), services: OnboardingServices = .free,
                onFinish: @escaping (OnboardingDraft) -> Void) {
        self.store = store
        self.services = services
        self.onFinish = onFinish
        self.draft = store.load() ?? OnboardingDraft()
        // couples only in v1 (an old draft may still say a friend mode)
        draft.kind = .love
        // drop selections of trackers that no longer exist (the catalog changes between builds)
        let valid = Set(trackerOptions.map(\.id))
        if !draft.trackerIDs.isSubset(of: valid) { draft.trackerIDs.formIntersection(valid) }
        #if DEBUG
        // Debug only: `-seniStep 4` launches straight onto a screen (for screenshots).
        let args = ProcessInfo.processInfo.arguments
        let asked = args.firstIndex(of: "-seniStep").flatMap { i in i + 1 < args.count ? Int(args[i + 1]) : nil }
        if let raw = asked ?? Self.devStart?.rawValue, raw > 0, let jump = OnboardingStep(rawValue: raw) {
            step = jump
            openingPlayed = true
            heroPlayed = true
            groupsPlayed = jump.rawValue > OnboardingStep.groups.rawValue
            previewPlayed = jump.rawValue > OnboardingStep.preview.rawValue
            if jump == .groups, let g = args.firstIndex(of: "-seniGroup"), g + 1 < args.count,
               let raw = Int(args[g + 1]), let group = TrackerGroup(rawValue: raw) {
                groupsPlayed = true
                activeGroup = group
            }
            // `-seniLive sleep,battery` / `-seniTrackers together,gym,poop`: preview a given pick
            if let l = args.firstIndex(of: "-seniLive"), l + 1 < args.count {
                draft.chosenLive = Set(args[l + 1].split(separator: ",").compactMap { LiveShare(rawValue: String($0)) })
            }
            if let t = args.firstIndex(of: "-seniTrackers"), t + 1 < args.count {
                draft.trackerIDs = Set(args[t + 1].split(separator: ",").map(String.init))
            }
            if draft.myName.trimmed.isEmpty { draft.myName = "Kaan" }
            if draft.otherName.trimmed.isEmpty { draft.otherName = "Ece" }
        }
        #endif
    }

    #if DEBUG
    /// Dev builds open straight onto this screen on every launch (Kaan 2026-12-09: working on
    /// the preview). Set to nil to start from the welcome again; `-seniStep 0` overrides it.
    static let devStart: OnboardingStep? = .invite
    /// The app opens onboarding even when signed in, while a dev start screen is set.
    public static var devOpensOnboarding: Bool { devStart != nil }
    #endif

    /// The light of the moment, in the chosen kind's color.
    var tint: NeonTint { draft.kind.tint }

    var copy: OnboardingCopy { OnboardingCopy(draft: draft) }

    // MARK: Navigation

    func goNext() {
        guard canContinue else { return }
        guard var next = step.next else { return finish() }
        // already subscribed (e.g. came back after a purchase): the paywall has nothing to ask
        if next == .paywall, services.isSubscribed() { next = .save }
        movedForward = true
        errorText = nil
        withAnimation(Motion.ease(0.5)) { step = next }
    }

    #if DEBUG
    /// Dev only: straight to a screen with sample names, skipping the films (Kaan 2026-12-09).
    func debugJump(to target: OnboardingStep) {
        openingPlayed = true; heroPlayed = true; groupsPlayed = true
        if draft.myName.trimmed.isEmpty { draft.myName = "Kaan" }
        if draft.otherName.trimmed.isEmpty { draft.otherName = "Ece" }
        movedForward = true
        errorText = nil
        withAnimation(Motion.ease(0.5)) { step = target }
    }
    #endif

    func goBack() {
        guard var previous = step.previous else { return }
        if previous == .paywall, services.isSubscribed() { previous = .preview }
        movedForward = false
        errorText = nil
        withAnimation(Motion.ease(0.5)) { step = previous }
    }

    func show(_ target: OnboardingStep) {
        errorText = nil
        withAnimation(Motion.ease(0.5)) { step = target }
    }

    func finish() {
        draft.isFinished = true
        // what was picked under "Şu an." is set up on home, right after this
        if let live = draft.liveShares { LiveShare.store(live) }
        onFinish(draft)
    }

    var canContinue: Bool {
        switch step {
        case .about: !draft.myName.trimmed.isEmpty && !draft.otherName.trimmed.isEmpty
        default: true
        }
    }

    // MARK: Trackers

    var trackerOptions: [Tracker] {
        TrackerCatalog.suggestions(for: draft.kind) + draft.customTrackers
    }

    func toggle(_ tracker: Tracker) {
        if draft.trackerIDs.contains(tracker.id) {
            draft.trackerIDs.remove(tracker.id)
        } else {
            draft.trackerIDs.insert(tracker.id)
        }
    }

    /// Offered in the catalog later (Settings), but not on the onboarding slides
    /// (Kaan 2026-12-09: the leagues slide is two rows, the essentials).
    static let laterOnly: Set<Tracker.ID> = ["morning", "coffee"]

    func options(in group: TrackerGroup) -> [Tracker] {
        TrackerCatalog.suggestions(for: draft.kind, in: group).filter { !Self.laterOnly.contains($0.id) }
            + draft.customTrackers.filter { $0.group == group }
    }

    func selectedCount(in group: TrackerGroup) -> Int {
        options(in: group).filter { draft.trackerIDs.contains($0.id) }.count
    }

    func addCustomTracker(_ title: String, in group: TrackerGroup = .leagues) {
        let title = title.trimmed
        guard !title.isEmpty else { return }
        let tracker = Tracker.custom(title: title, in: group)
        draft.customTrackers.append(tracker)
        draft.trackerIDs.insert(tracker.id)
    }

    // MARK: About

    var daysTogether: Int { DayCount.days(from: draft.since) }

    // MARK: Save (server)

    /// After Sign in with Apple: create the corner from the draft and go to the invite.
    /// An account that already has a corner (reinstall, second phone) goes straight in.
    func createCorner() async {
        guard !isWorking else { return }
        isWorking = true
        errorText = nil
        defer { isWorking = false }
        let cloud = SeniCloud.shared
        do {
            if let existing = try await cloud.snapshot() {
                inviteCode = existing.inviteCode
                await pushPremium(existing.id)
                return finish()
            }
            let corner = try await cloud.createCorner(
                kind: draft.kind, myName: draft.myName.trimmed, since: draft.since,
                name: nil, reunion: nil,
                trackers: draft.selectedTrackers)
            await pushPremium(corner)
            inviteCode = try await cloud.snapshot()?.inviteCode
            show(.invite)
        } catch let error as CloudError {
            errorText = error.message
        } catch {
            errorText = CloudError.offline.message
        }
    }

    private func pushPremium(_ corner: UUID) async {
        guard let until = services.subscriptionExpiry(), until > Date() else { return }
        try? await SeniCloud.shared.setPremium(corner, until: until)
    }

    /// "Hesabım var": signed in on the first screen. With a corner, the app opens; without one,
    /// onboarding simply continues (the account is reused at the save step).
    func signedInFromWelcome() async {
        isWorking = true
        defer { isWorking = false }
        do {
            if let existing = try await SeniCloud.shared.snapshot() {
                inviteCode = existing.inviteCode
                return finish()
            }
            errorText = String(localized: "Bu hesapla henüz kimseye bağlanmadın. Hadi birlikte kuralım.")
        } catch let error as CloudError {
            errorText = error.message
        } catch {
            errorText = CloudError.offline.message
        }
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
