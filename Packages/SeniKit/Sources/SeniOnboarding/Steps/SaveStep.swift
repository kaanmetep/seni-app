import SeniCloud
import SeniCore
import SeniDesign
import SwiftUI

/// Sign-up comes only after the user has invested and seen what they made. Kaan 2026-12-09: the
/// old screen (heart, big title, a boxed summary with chips) read like a form. Now it reads like
/// the first page of something the two of them share: their names, set like a title page, a
/// thread drawn between them with the days under it, what they picked as a quiet row of
/// drawings, and only then the one button.
struct SaveStep: View {
    let model: OnboardingModel
    @State private var isSignedIn = false

    private var draft: OnboardingDraft { model.draft }

    var body: some View {
        StepScaffold(model: model, showsWordmark: true) {
            VStack(spacing: 0) {
                Spacer(minLength: 12)
                Text("Son bir adım")
                    .font(.system(size: 11, weight: .medium))
                    .textCase(.uppercase)
                    .tracking(2.6)
                    .foregroundStyle(Palette.mute)
                    .rise(0)
                NamesPage(me: draft.myName.trimmed, other: draft.otherName.trimmed, since: draft.since)
                    .padding(.top, 26)
                Spacer(minLength: 20)
                if !draft.selectedTrackers.isEmpty {
                    PickedRow(trackers: Array(draft.selectedTrackers.prefix(5)))
                }
                Spacer(minLength: 20)
                Text(verbatim: model.copy.saveSubtitle)
                    .font(Typography.body)
                    .foregroundStyle(Palette.mute)
                    .multilineTextAlignment(.center)
                    .rise(0, base: 3.2)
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
                .overlay { Sheen(delay: 4.2).allowsHitTesting(false) }
                .padding(.top, 16)
                .rise(1, base: 3.2)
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
                .padding(.top, 16)
                .rise(2, base: 3.2)
                Spacer().frame(height: 10)
            }
            .frame(maxWidth: .infinity)
            .animation(Motion.ease(0.4), value: model.errorText)
        } action: {
            EmptyView()
        }
        .task { isSignedIn = await SeniCloud.shared.isSignedIn }
    }
}

/// The two names set like a title page, and the moment played slowly (Kaan 2026-12-09: "biraz
/// elegant, güzel efektler"). Everything is one gesture, as if being written:
///   0.3  "Kaan" comes in like ink, left to right, out of a soft blur
///   1.0  the ampersand lights like neon: a flicker, a haptic, then a slow breath
///   1.3  "Ece" inks in the same way
///   2.0  the thread draws out from the middle; a spark runs along it now and then
///   2.4  the days count up to today's number
/// A faint light breathes behind the names, the only glow on the screen.
private struct NamesPage: View {
    let me: String
    let other: String
    let since: Date
    @State private var meIn: CGFloat = 0
    @State private var otherIn: CGFloat = 0
    @State private var amp: Double = 0
    @State private var drawn = false
    @State private var days = 0
    @Environment(\.neonTint) private var tint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var total: Int { DayCount.days(from: since) }

    var body: some View {
        VStack(spacing: 0) {
            name(me).modifier(Ink(progress: meIn))
            if !other.isEmpty {
                Text(verbatim: "&")
                    .font(Typography.serif(38))
                    .foregroundStyle(tint.mark.color)
                    .opacity(amp)
                    .shadow(color: tint.glow.color.opacity(0.7 * amp), radius: 14)
                    .modifier(Breath(on: amp >= 1))
                    .padding(.vertical, -4)
                name(other).modifier(Ink(progress: otherIn))
            }
            Thread(drawn: drawn)
                .padding(.top, 22)
            Text(verbatim: String(localized: "\(days) gündür birlikte"))
                .font(.system(size: 14).monospacedDigit())
                .foregroundStyle(Palette.mute)
                .contentTransition(.numericText(value: Double(days)))
                .opacity(drawn ? 1 : 0)
                .padding(.top, 14)
        }
        .background {
            // the one light: soft, behind the names, breathing very slowly
            TimelineView(.animation(minimumInterval: 1 / 30)) { ctx in
                let t = ctx.date.timeIntervalSinceReferenceDate
                Ellipse()
                    .fill(RadialGradient(stops: [.init(color: tint.bloom.color.opacity(0.10 + 0.03 * sin(t * 0.9)), location: 0),
                                                 .init(color: tint.bloom.color.opacity(0.04), location: 0.45),
                                                 .init(color: .clear, location: 1)],
                                         center: .center, startRadius: 0, endRadius: 240))
                    .frame(width: 520, height: 420)
                    .opacity(amp)
            }
            .allowsHitTesting(false)
        }
        .sensoryFeedback(.impact(weight: .light, intensity: 0.7), trigger: amp >= 1)
        .task { await play() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(me) & \(other), \(total) gündür birlikte"))
    }

    private func play() async {
        if reduceMotion {
            meIn = 1; otherIn = 1; amp = 1; drawn = true; days = total
            return
        }
        func wait(_ s: Double) async -> Bool { try? await Task.sleep(for: .seconds(s)); return !Task.isCancelled }
        guard await wait(0.3) else { return }
        withAnimation(.easeOut(duration: 1.1)) { meIn = 1 }
        guard await wait(0.7) else { return }
        // neon: two quick flickers, then on
        for (v, d) in [(0.55, 0.05), (0.1, 0.07), (0.8, 0.05), (0.3, 0.09)] {
            withAnimation(.linear(duration: d)) { amp = v }
            guard await wait(d + 0.03) else { return }
        }
        withAnimation(.easeOut(duration: 0.5)) { amp = 1 }
        guard await wait(0.15) else { return }
        withAnimation(.easeOut(duration: 1.1)) { otherIn = 1 }
        guard await wait(0.8) else { return }
        withAnimation(.spring(duration: 1.4, bounce: 0)) { drawn = true }
        guard await wait(0.4) else { return }
        // count up, quick then settling
        let steps = 18
        for i in 1...steps {
            let p = 1 - pow(1 - Double(i) / Double(steps), 3)
            withAnimation(.snappy(duration: 0.12)) { days = Int((Double(total) * p).rounded()) }
            guard await wait(0.045 + 0.02 * Double(i) / Double(steps)) else { return }
        }
    }

    private func name(_ text: String) -> some View {
        Text(verbatim: text)
            .font(Typography.serif(62))
            .tracking(-1.6)
            .foregroundStyle(Palette.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }
}

/// Ink arriving left to right: a soft edge sweeps across, the letters come out of a small blur
/// and settle up into place.
private struct Ink: ViewModifier, Animatable {
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let edge: CGFloat = 0.45
        let x = progress * (1 + edge)
        content
            .blur(radius: 7 * (1 - progress))
            .offset(y: 8 * (1 - progress))
            .mask {
                LinearGradient(stops: [.init(color: .black, location: x - edge),
                                       .init(color: .clear, location: x)],
                               startPoint: .leading, endPoint: .trailing)
                    .padding(.horizontal, -12)
            }
    }
}

/// A slow breath once it's lit.
private struct Breath: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !on)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            content.scaleEffect(on ? 1 + 0.025 * sin(t * 1.4) : 1)
        }
    }
}

/// The line between the names and the days: draws out from the middle, then every few seconds a
/// small spark runs along it, left to right.
private struct Thread: View {
    let drawn: Bool
    @Environment(\.neonTint) private var tint
    private let width: CGFloat = 200

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: !drawn)) { ctx in
            let period = 4.5, run = 1.6
            let t = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period)
            let p = min(t / run, 1)
            let eased = p < 0.5 ? 2 * p * p : 1 - pow(-2 * p + 2, 2) / 2
            ZStack {
                Capsule()
                    .fill(LinearGradient(colors: [tint.mark.color.opacity(0), tint.mark.color, tint.mark.color.opacity(0)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: drawn ? width : 0, height: 1.5)
                    .shadow(color: tint.glow.color, radius: 6)
                if drawn {
                    Circle()
                        .fill(RadialGradient(colors: [.white, tint.mark.color.opacity(0.6), .clear],
                                             center: .center, startRadius: 0, endRadius: 9))
                        .frame(width: 18, height: 18)
                        .offset(x: (eased - 0.5) * width * 0.9)
                        .opacity(p >= 1 ? 0 : sin(.pi * p) * 0.95)
                }
            }
            .frame(width: width, height: 18)
        }
    }
}

/// What they picked: the drawings light one by one, left to right, after the names.
private struct PickedRow: View {
    let trackers: [Tracker]
    @State private var lit = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 26) {
            ForEach(Array(trackers.enumerated()), id: \.element.id) { i, t in
                TrackerArt(for: t, isLit: i < lit)
                    .frame(width: 44, height: 30)
                    .opacity(i < lit ? 0.9 : 0.0)
                    .offset(y: i < lit ? 0 : 6)
                    .animation(.spring(duration: 0.7, bounce: 0), value: lit)
            }
        }
        .task {
            if reduceMotion { lit = trackers.count; return }
            try? await Task.sleep(for: .seconds(3.0))
            for i in 1...max(trackers.count, 1) {
                lit = i
                try? await Task.sleep(for: .seconds(0.14))
            }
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
