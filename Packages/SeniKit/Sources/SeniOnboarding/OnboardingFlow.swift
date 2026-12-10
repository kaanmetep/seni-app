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
            // on the first screen the mark is the light; the leak from below only competed with it.
            // The same everywhere else (Kaan 2026-12-08): the glow pulled the eye to an empty
            // corner, away from what the screen is about
            SeniBackground(strength: model.isJoining ? 1 : 0)
                .animation(Motion.ease(0.8), value: model.step)
            if model.isJoining {
                JoinFlow(model: model)
                    .transition(Motion.screen)
            } else {
                screen(for: model.step)
                    .id(model.step)
                    .transition(Motion.screen)
            }
            Grain()
            #if DEBUG
            if model.step == .who && !model.isJoining {
                // small, at the very bottom by the home indicator (Kaan: out of the way)
                Button("dev › son bir adım") { model.debugJump(to: .save) }
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(Color.yellow.opacity(0.55))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .ignoresSafeArea(edges: .bottom)
            }
            #endif
        }
        .environment(\.neonTint, model.tint)
        .preferredColorScheme(.dark)
        .sensoryFeedback(.selection, trigger: model.step)
    }

    @ViewBuilder
    private func screen(for step: OnboardingStep) -> some View {
        switch step {
        case .who:
            WelcomeScreen(model: model)
        case .groups: GroupsStep(model: model)
        case .preview: PreviewStep(model: model)
        case .paywall: model.services.paywall(model.draft.kind, { model.goNext() }, { model.goBack() })
        case .about: AboutStep(model: model)
        case .save: SaveStep(model: model)
        case .invite: InviteStep(model: model)
        }
    }
}

#Preview {
    Typography.registerFonts()
    return OnboardingFlow(store: DraftStore(suiteName: "preview")) { _ in }
}
