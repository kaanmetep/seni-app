import SeniCloud
import SeniDesign
import SwiftUI

/// Sign-up comes only after the user has invested and seen their corner: Sign in with Apple,
/// then the corner is created on the server and the invite follows.
struct SaveStep: View {
    let model: OnboardingModel
    @State private var isSignedIn = false

    var body: some View {
        StepScaffold(model: model, showsWordmark: true) {
            VStack(alignment: .leading, spacing: 0) {
                ThreadMark(model.draft.kind.figure, delay: 0.2, duration: 1.6, width: 3.6)
                    .padding(.horizontal, -28)
                    .padding(.top, 10)
                    .rise(0)
                Spacer()
                Title("Köşeni\nkaydet.", size: 52)
                    .rise(1)
                Subtitle(verbatim: model.copy.saveSubtitle)
                    .padding(.top, 14)
                    .frame(maxWidth: 300, alignment: .leading)
                    .rise(2)
                Group {
                    if isSignedIn {
                        PillButton(.filled, action: { Task { await model.createCorner() } }) {
                            Text("Köşemi kur")
                        }
                    } else {
                        AppleSignInButton { result in
                            switch result {
                            case .success:
                                isSignedIn = true
                                Task { await model.createCorner() }
                            case .failure(let error):
                                model.errorText = error.message
                            }
                        }
                    }
                }
                .disabled(model.isWorking)
                .overlay {
                    if model.isWorking {
                        Capsule().fill(Palette.background.opacity(0.55))
                        ProgressView().tint(Palette.ink)
                    }
                }
                .padding(.top, 44)
                .rise(3)
                if let error = model.errorText {
                    Text(verbatim: error)
                        .font(Typography.small)
                        .foregroundStyle(Palette.ink.opacity(0.85))
                        .padding(.top, 14)
                        .transition(.opacity)
                }
                Text("Devam ederek Kullanım Koşulları'nı ve Gizlilik Politikası'nı kabul edersin. Tam konumun hiçbir zaman kimseyle paylaşılmaz.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Palette.mute.opacity(0.75))
                    .lineSpacing(2)
                    .padding(.top, 22)
                    .rise(4)
                LegalLinks()
                    .padding(.top, 10)
                    .rise(4)
                Spacer().frame(height: 20)
            }
            .animation(Motion.ease(0.4), value: model.errorText)
        } action: {
            EmptyView()
        }
        .task { isSignedIn = await SeniCloud.shared.isSignedIn }
    }
}

/// "Koşullar · Gizlilik", quiet underlined links.
struct LegalLinks: View {
    var body: some View {
        HStack(spacing: 14) {
            Link("Koşullar", destination: Legal.terms)
            Text(verbatim: "·").foregroundStyle(Palette.faint)
            Link("Gizlilik", destination: Legal.privacy)
        }
        .font(.system(size: 11.5, weight: .medium))
        .foregroundStyle(Palette.mute)
        .tint(Palette.mute)
    }
}

enum Legal {
    static let terms = URL(string: "https://getseni.app/terms")!
    static let privacy = URL(string: "https://getseni.app/privacy")!
}
