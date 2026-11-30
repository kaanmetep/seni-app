import Observation
import SeniCore
import SeniDesign
import SwiftUI

/// Owns the onboarding state. Every change to the draft is saved immediately,
/// so the app can be killed at any point without losing answers.
@MainActor
@Observable
public final class OnboardingModel {
    private(set) var step: OnboardingStep = .who
    /// Position of the chosen kind (0 = partner, 1 = friend, 2 = group). Changed inside an
    /// animation, so the neon tint flows from one color to the next. Not persisted.
    var wheelPosition: CGFloat = 0
    /// The slow opening (mark writes in first, then the words) plays once per launch.
    /// Coming back to the first screen later uses the quick version.
    var openingPlayed = false
    /// Same for the feature intro on the second screen.
    var heroPlayed = false
    /// Direction of the last move, for haptics/analytics later.
    private(set) var movedForward = true

    var draft: OnboardingDraft {
        didSet { store.save(draft) }
    }

    @ObservationIgnored private let store: DraftStore
    @ObservationIgnored private let onFinish: (OnboardingDraft) -> Void

    public init(store: DraftStore = DraftStore(), onFinish: @escaping (OnboardingDraft) -> Void) {
        self.store = store
        self.onFinish = onFinish
        self.draft = store.load() ?? OnboardingDraft()
        // Onboarding always opens on the first screen, and that screen always opens on
        // "Sevgilimle.", even if a previous session had picked something else.
        choose(.love)
        // drop selections of trackers that no longer exist (the catalog changes between builds)
        let valid = Set(trackerOptions.map(\.id))
        if !draft.trackerIDs.isSubset(of: valid) { draft.trackerIDs.formIntersection(valid) }
        if draft.trackerIDs.isEmpty { draft.trackerIDs = TrackerCatalog.defaultSelection(for: draft.kind) }
        self.wheelPosition = CGFloat(draft.kind.wheelIndex)
        #if DEBUG
        // Debug only: `-seniStep 4` launches straight onto a screen (for screenshots).
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-seniStep"), i + 1 < args.count,
           let raw = Int(args[i + 1]), let jump = OnboardingStep(rawValue: raw) {
            step = jump
            openingPlayed = true
            heroPlayed = jump.rawValue > OnboardingStep.hero.rawValue
            if draft.myName.trimmed.isEmpty { draft.myName = "Kaan" }
            if draft.otherName.trimmed.isEmpty { draft.otherName = "Ece" }
        }
        #endif
    }

    /// The light of the moment, in the chosen kind's color.
    var tint: NeonTint { ConnectionKind.tint(at: wheelPosition) }

    var copy: OnboardingCopy { OnboardingCopy(draft: draft) }

    // MARK: Navigation

    func goNext() {
        guard canContinue else { return }
        guard let next = step.next else { return finish() }
        movedForward = true
        withAnimation(Motion.ease(0.5)) { step = next }
    }

    func goBack() {
        guard let previous = step.previous else { return }
        movedForward = false
        withAnimation(Motion.ease(0.5)) { step = previous }
    }

    func finish() {
        draft.isFinished = true
        onFinish(draft)
    }

    var canContinue: Bool {
        switch step {
        case .trackers: !draft.trackerIDs.isEmpty
        case .about: !draft.myName.trimmed.isEmpty && !draft.otherName.trimmed.isEmpty
        default: true
        }
    }

    // MARK: Who

    func choose(_ kind: ConnectionKind) {
        guard kind != draft.kind else { return }
        draft.kind = kind
        wheelPosition = CGFloat(kind.wheelIndex)
        draft.trackerIDs = TrackerCatalog.defaultSelection(for: kind)
        draft.customTrackers = []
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

    func addCustomTracker(_ title: String) {
        let title = title.trimmed
        guard !title.isEmpty else { return }
        let tracker = Tracker.custom(title: title)
        draft.customTrackers.append(tracker)
        draft.trackerIDs.insert(tracker.id)
    }

    // MARK: About

    var daysTogether: Int { DayCount.days(from: draft.since) }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
