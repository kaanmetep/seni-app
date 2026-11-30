import SeniCore
import SeniDesign
import SwiftUI

/// Entry point of the onboarding feature. The app shows this until the user is in a corner
/// (created one, or joined one with an invite key).
public struct OnboardingFlow: View {
    @State private var model: OnboardingModel

    public init(store: DraftStore = DraftStore(), services: OnboardingServices = .free,
                startJoinCode: String? = nil, onFinish: @escaping (OnboardingDraft) -> Void) {
        let model = OnboardingModel(store: store, services: services, onFinish: onFinish)
        if let startJoinCode {
            model.isJoining = true
            model.pendingJoinCode = startJoinCode
        }
        _model = State(initialValue: model)
    }

    public var body: some View {
        ZStack {
            SeniBackground()
            if model.step == .who, !model.isJoining {
                LightMotes().transition(.opacity)
            }
            if model.isJoining {
                JoinFlow(model: model)
                    .transition(Motion.screen)
            } else {
                screen(for: model.step)
                    .id(model.step)
                    .transition(Motion.screen)
            }
            Grain()
        }
        .environment(\.neonTint, model.tint)
        .preferredColorScheme(.dark)
        .sensoryFeedback(.selection, trigger: model.step)
    }

    @ViewBuilder
    private func screen(for step: OnboardingStep) -> some View {
        switch step {
        case .who: WhoStep(model: model)
        case .hero: HeroStep(model: model)
        case .trackers: TrackersStep(model: model)
        case .about: AboutStep(model: model)
        case .preview: PreviewStep(model: model)
        case .paywall: model.services.paywall(model.draft.kind, { model.goNext() }, { model.goBack() })
        case .save: SaveStep(model: model)
        case .invite: InviteStep(model: model)
        }
    }
}

#Preview {
    Typography.registerFonts()
    return OnboardingFlow(store: DraftStore(suiteName: "preview")) { _ in }
}
