import SeniDesign
import SwiftUI

/// Sign-up comes only after the user has invested and seen their corner.
/// TODO(auth): wire Sign in with Apple + Google to the backend; both currently just continue.
struct SaveStep: View {
    let model: OnboardingModel

    var body: some View {
        StepScaffold(model: model) {
            VStack(alignment: .leading, spacing: 0) {
                Spacer()
                Title("Köşeni\nkaydet.")
                    .rise(1)
                Subtitle(verbatim: model.copy.saveSubtitle)
                    .padding(.top, 14)
                    .frame(maxWidth: 290, alignment: .leading)
                    .rise(2)
                VStack(spacing: 10) {
                    PillButton(.filled, action: model.goNext) {
                        Label {
                            Text("Apple ile devam et")
                        } icon: {
                            Image(systemName: "apple.logo")
                        }
                    }
                    PillButton(.outline, action: model.goNext) {
                        Text("Google ile devam et")
                    }
                }
                .padding(.top, 44)
                .rise(3)
                Text("Devam ederek Koşullar'ı ve Gizlilik'i kabul edersin. Konumun, sen açmadıkça kimseyle paylaşılmaz.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Palette.mute.opacity(0.75))
                    .lineSpacing(2)
                    .padding(.top, 22)
                    .rise(4)
                Spacer().frame(height: 20)
            }
        } action: {
            EmptyView()
        }
    }
}
