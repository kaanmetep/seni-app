import SeniDesign
import SwiftUI

/// "Hesabım var": a quiet sheet with Sign in with Apple. With a corner on the account the app
/// opens straight into it; otherwise onboarding goes on and reuses the account later.
struct SignInSheet: View {
    let model: OnboardingModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.neonTint) private var tint

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Tekrar\nhoş geldin.")
                .displayStyle(40)
                .padding(.top, 34)
            Text("Her şey hesabında duruyor. Apple ile giriş yap, kaldığın yerden devam et.")
                .font(Typography.body)
                .foregroundStyle(Palette.mute)
                .lineSpacing(3)
                .padding(.top, 12)
            Spacer(minLength: 24)
            if let error = model.errorText {
                Text(verbatim: error)
                    .font(Typography.small)
                    .foregroundStyle(Palette.ink.opacity(0.85))
                    .padding(.bottom, 14)
            }
            AppleSignInButton(label: .signIn) { result in
                switch result {
                case .success:
                    Task {
                        await model.signedInFromWelcome()
                        if model.errorText != nil, !model.isWorking {
                            // no corner on this account: keep onboarding, close after a beat
                            try? await Task.sleep(for: .seconds(1.6))
                            dismiss()
                        }
                    }
                case .failure(let error):
                    model.errorText = error.message
                }
            }
            .disabled(model.isWorking)
            .padding(.bottom, 26)
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, alignment: .leading)
        .presentationDetents([.height(340)])
        .presentationBackground(Palette.surface)
        .preferredColorScheme(.dark)
        .onAppear { model.errorText = nil }
    }
}
