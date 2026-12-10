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
            // v7 (Kaan 2026-12-09): a sign-in screen, nothing more; one group in the middle,
            // not spread from top to bottom. The invite is only a small note.
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                // they have just subscribed: this only makes their account (Kaan 2026-12-09: no
                // persuading, no heart here)
                HStack(spacing: 6) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                    Text("Aboneliğin aktif")
                        .font(.system(size: 13, weight: .medium))
                }
                .foregroundStyle(model.tint.mark.color)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(model.tint.mark.color.opacity(0.12)))
                .rise(0, base: 0.2)
                VStack(spacing: 10) {
                    GroupWord(text: String(localized: "Son bir adım."), size: 44, lit: false, delay: 0.4)
                    Text(verbatim: model.copy.saveSubtitle)
                        .font(Typography.body)
                        .foregroundStyle(Palette.mute)
                        .multilineTextAlignment(.center)
                        .rise(0, base: 0.9)
                }
                .padding(.top, 18)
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
                .overlay { Sheen(delay: 3.0).allowsHitTesting(false) }
                .padding(.top, 34)
                .rise(1, base: 1.1)
                if let error = model.errorText {
                    Text(verbatim: error)
                        .font(Typography.small)
                        .foregroundStyle(Palette.ink.opacity(0.85))
                        .multilineTextAlignment(.center)
                        .padding(.top, 12)
                        .transition(.opacity)
                }
                Text(verbatim: inviteNote)
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.ink.opacity(0.6))
                    .multilineTextAlignment(.center)
                    .padding(.top, 14)
                    .rise(2, base: 1.1)
                Spacer(minLength: 0)
                VStack(spacing: 8) {
                    Text("Devam ederek koşulları kabul edersin.\nTam konumun kimseyle paylaşılmaz.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Palette.mute.opacity(0.75))
                        .multilineTextAlignment(.center)
                        .lineSpacing(2)
                    LegalLinks()
                }
                .padding(.bottom, 6)
                .rise(3, base: 1.1)
            }
            .frame(maxWidth: .infinity)
            .animation(Motion.ease(0.4), value: model.errorText)
        } action: {
            EmptyView()
        }
        .task { isSignedIn = await SeniCloud.shared.isSignedIn }
    }

    /// The invite, only mentioned.
    private var inviteNote: String {
        let other = draft.otherName.trimmed
        let name = other.isEmpty ? String(localized: "onu") : TurkishSuffix.accusative(other)
        return String(localized: "Giriş yapınca \(name) davet edeceğin kodu göreceksin.")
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
