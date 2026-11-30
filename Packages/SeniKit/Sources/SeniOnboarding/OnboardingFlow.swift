import SeniCore
import SeniDesign
import SwiftUI

/// Entry point of the onboarding feature. The app shows this until the draft is finished.
public struct OnboardingFlow: View {
    @State private var model: OnboardingModel

    public init(store: DraftStore = DraftStore(), onFinish: @escaping (OnboardingDraft) -> Void) {
        _model = State(initialValue: OnboardingModel(store: store, onFinish: onFinish))
    }

    public var body: some View {
        ZStack {
            SeniBackground()
            if model.step == .who {
                LightMotes().transition(.opacity)
            }
            screen(for: model.step)
                .id(model.step)
                .transition(Motion.screen)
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
        case .save: SaveStep(model: model)
        case .invite: InviteStep(model: model)
        }
    }
}

#Preview {
    Typography.registerFonts()
    return OnboardingFlow(store: DraftStore(suiteName: "preview")) { _ in }
}
