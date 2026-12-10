import SeniCloud
import SeniCore
import SeniDesign
import SwiftUI

/// Sign-up comes only after the user has invested and seen what they made.
/// v3 (Kaan 2026-12-09: "make it hit"): the point of signing up, shown. Two phones side by side:
/// theirs, already full of the other person, and the other's, asleep. A thread of light runs
/// from one to the other, and the second phone wakes with them on it. The title is every step's.
struct SaveStep: View {
    let model: OnboardingModel
    @State private var isSignedIn = false

    private var draft: OnboardingDraft { model.draft }

    var body: some View {
        StepScaffold(model: model, showsWordmark: true) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 8) {
                    GroupWord(text: String(localized: "Son bir adım."), size: 44, lit: false, delay: 0)
                    Text(verbatim: model.copy.saveSubtitle)
                        .font(Typography.body)
                        .foregroundStyle(Palette.mute)
                        .rise(0, base: 0.5)
                }
                Spacer(minLength: 24)
                promise
                    .rise(1, base: 0.9)
                Spacer(minLength: 24)
                VStack(spacing: 0) {
                    Group {
                        if isSignedIn {
                            PillButton(.filled, action: { Task { await model.createCorner() } }) {
                                Text("Devam et")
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
                    .overlay { Sheen(delay: 4.4).allowsHitTesting(false) }
                    .rise(2, base: 1.4)
                    if let error = model.errorText {
                        Text(verbatim: error)
                            .font(Typography.small)
                            .foregroundStyle(Palette.ink.opacity(0.85))
                            .multilineTextAlignment(.center)
                            .padding(.top, 12)
                            .transition(.opacity)
                    }
                    VStack(spacing: 8) {
                        Text("Devam ederek koşulları kabul edersin.\nTam konumun kimseyle paylaşılmaz.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Palette.mute.opacity(0.75))
                            .multilineTextAlignment(.center)
                            .lineSpacing(2)
                        LegalLinks()
                    }
                    .padding(.top, 14)
                    .rise(3, base: 1.4)
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, 6)
            }
            .animation(Motion.ease(0.4), value: model.errorText)
        } action: {
            EmptyView()
        }
        .task { isSignedIn = await SeniCloud.shared.isSignedIn }
    }

    /// The one sentence (v5, Kaan 2026-12-09: plain, one strong line; the drawn thread "looked
    /// like a joke"): what signing up gives, in their names.
    private var promise: some View {
        let other = draft.otherName.trimmed.isEmpty ? String(localized: "Onun") : TurkishSuffix.genitive(draft.otherName.trimmed)
        return (Text(verbatim: other + " ") + Text("telefonunda\nda ") +
                Text("sen").foregroundColor(model.tint.mark.color) + Text(" olacaksın."))
            .font(Typography.serif(36))
            .minimumScaleFactor(0.7)
            .lineLimit(2)
            .tracking(-0.6)
            .lineSpacing(2)
            .foregroundStyle(Palette.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One slow band of light across the button once everything has settled: "this is next".
private struct Sheen: View {
    let delay: Double
    @State private var x: CGFloat = -1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            LinearGradient(colors: [.clear, .white.opacity(0.55), .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: 90)
                .rotationEffect(.degrees(18))
                .offset(x: x * (geo.size.width + 180) - 90)
                .frame(maxHeight: .infinity)
        }
        .mask(Capsule())
        .blendMode(.overlay)
        .task {
            guard !reduceMotion else { return }
            try? await Task.sleep(for: .seconds(delay))
            withAnimation(.easeInOut(duration: 1.3)) { x = 1 }
        }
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

/// The first screen's sign, small, for the last screens: the whole heart as a glass tube,
/// centred, its ends inside the frame.
struct SignMark: View {
    let figure: ThreadFigure
    let writesIn: Bool

    var body: some View {
        ThreadMark(figure, writesIn: writesIn, delay: 0.2, duration: 1.6, width: 3.6,
                   span: .centered, tube: true, glints: false, hdr: true, vivid: true)
            .frame(width: 280, height: 280 / ThreadFigure.aspect)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }
}
