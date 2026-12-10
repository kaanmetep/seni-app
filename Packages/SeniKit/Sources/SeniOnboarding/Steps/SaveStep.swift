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
                Spacer(minLength: 10)
                Bond(figure: draft.kind.figure, me: draft.myName.trimmed, other: draft.otherName.trimmed,
                     since: draft.since)
                Spacer(minLength: 10)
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
                    .rise(2, base: 2.6)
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
                    .rise(3, base: 2.6)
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

/// The two of them, joined (v4, Kaan 2026-12-09: "no more phones and widgets, we showed them
/// fifty times; hit another way"): the seni thread comes in from one edge, writes the heart and
/// runs out the other. One name is written where it starts, the other where it ends. Under it,
/// the days they have had, counting up big.
private struct Bond: View {
    let figure: ThreadFigure
    let me: String
    let other: String
    let since: Date
    @State private var meIn = false
    @State private var otherIn = false
    @State private var days = 0
    @Environment(\.neonTint) private var tint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let start = 0.7
    private static let draw = 2.4
    private var total: Int { DayCount.days(from: since) }

    var body: some View {
        VStack(spacing: 0) {
            ThreadMark(figure, writesIn: !reduceMotion, delay: Self.start, duration: Self.draw, width: 3.4,
                       span: .standard, tube: true, glints: false, hdr: true, vivid: true)
                .aspectRatio(ThreadFigure.aspect, contentMode: .fit)
                .padding(.horizontal, -24)
            HStack(alignment: .firstTextBaseline) {
                name(me).opacity(meIn ? 1 : 0).offset(y: meIn ? 0 : 6)
                Spacer(minLength: 12)
                name(other).opacity(otherIn ? 1 : 0).offset(y: otherIn ? 0 : 6)
            }
            .padding(.top, 2)
            VStack(spacing: 2) {
                Text(verbatim: "\(days)")
                    .font(Typography.serif(64))
                    .tracking(-1.5)
                    .foregroundStyle(Palette.ink)
                    .contentTransition(.numericText(value: Double(days)))
                    .shadow(color: tint.glow.color.opacity(0.25), radius: 24)
                Text("gündür birlikte")
                    .font(Typography.body)
                    .foregroundStyle(Palette.mute)
            }
            .opacity(days > 0 ? 1 : 0)
            .padding(.top, 22)
            .frame(maxWidth: .infinity)
        }
        .sensoryFeedback(.impact(weight: .light, intensity: 0.7), trigger: otherIn)
        .task { await play() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(me) & \(other), \(total) gündür birlikte"))
    }

    private func name(_ text: String) -> some View {
        Text(verbatim: text)
            .font(Typography.serif(30))
            .tracking(-0.5)
            .foregroundStyle(Palette.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }

    private func play() async {
        if reduceMotion { meIn = true; otherIn = true; days = total; return }
        func wait(_ s: Double) async -> Bool { try? await Task.sleep(for: .seconds(s)); return !Task.isCancelled }
        // the first name as the pen sets off, the other as it runs out
        guard await wait(Self.start + 0.15) else { return }
        withAnimation(.easeOut(duration: 0.9)) { meIn = true }
        guard await wait(Self.draw - 0.45) else { return }
        withAnimation(.easeOut(duration: 0.9)) { otherIn = true }
        guard await wait(0.5) else { return }
        let steps = 22
        for i in 1...steps {
            let p = 1 - pow(1 - Double(i) / Double(steps), 3)
            withAnimation(.snappy(duration: 0.12)) { days = Int((Double(total) * p).rounded()) }
            guard await wait(0.04 + 0.025 * Double(i) / Double(steps)) else { return }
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
