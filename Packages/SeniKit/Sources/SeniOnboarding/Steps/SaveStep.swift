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
                LockedKey(other: draft.otherName.trimmed, length: draft.inviteCode.count)
                    .padding(.horizontal, -8)
                    .rise(1, base: 0.6)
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
}

/// v6 (Kaan 2026-12-09: "from first principles, keep it plain but add something"): what
/// signing up makes is the key the other person joins with. Here it is, the very tile the next
/// screen shows, still locked: its characters are hidden points that set in one by one, a lit
/// padlock beside them. After sign-in the next screen opens it.
private struct LockedKey: View {
    let other: String
    let length: Int
    @State private var shown = 0
    @State private var sweep: CGFloat = -0.3
    @Environment(\.neonTint) private var tint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var count: Int { max(length, 8) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TileCaption(other.isEmpty ? String(localized: "Anahtar") : String(localized: "\(other) için anahtar"))
            HStack(alignment: .center) {
                HStack(spacing: 0) {
                    ForEach(0..<count, id: \.self) { i in
                        Circle()
                            .fill(Palette.ink.opacity(0.55))
                            .frame(width: 7, height: 7)
                            .frame(width: 22, height: 44)
                            .opacity(i < shown ? 1 : 0)
                            .scaleEffect(i < shown ? 1 : 0.3)
                        if i == count / 2 - 1 { Color.clear.frame(width: 14, height: 1) }
                    }
                }
                .overlay {
                    // now and then a soft light passes over the hidden key
                    GeometryReader { geo in
                        LinearGradient(colors: [.clear, tint.mark.color.opacity(0.55), .clear],
                                       startPoint: .leading, endPoint: .trailing)
                            .frame(width: 60)
                            .offset(x: sweep * geo.size.width)
                    }
                    .mask {
                        HStack(spacing: 0) {
                            ForEach(0..<count, id: \.self) { i in
                                Circle().frame(width: 7, height: 7).frame(width: 22, height: 44)
                                if i == count / 2 - 1 { Color.clear.frame(width: 14, height: 1) }
                            }
                        }
                    }
                }
                Spacer(minLength: 10)
                Image(systemName: "lock.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tint.mark.color)
                    .shadow(color: tint.glow.color.opacity(0.7), radius: 6)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(tint.mark.color.opacity(0.12)))
            }
            .padding(.top, 4)
            Text("Giriş yaptığın an açılır.")
                .font(.system(size: 13))
                .foregroundStyle(Palette.mute)
                .padding(.top, 6)
        }
        .tile(padding: 18, glow: 0.75, glowAt: .topTrailing)
        .fixedSize(horizontal: false, vertical: true)
        .task { await play() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Anahtar, giriş yaptığın an açılır"))
    }

    private func play() async {
        if reduceMotion { shown = count; return }
        try? await Task.sleep(for: .seconds(1.1))
        for i in 1...count {
            guard !Task.isCancelled else { return }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { shown = i }
            try? await Task.sleep(for: .seconds(0.07))
        }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1.6))
            sweep = -0.3
            withAnimation(.easeInOut(duration: 1.4)) { sweep = 1.1 }
            try? await Task.sleep(for: .seconds(2.6))
        }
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
