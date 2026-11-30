import SeniCore
import SeniDesign
import SwiftUI

/// The opening screen. A mark writes itself in; below, a quiet question and the three
/// answers, all visible at once. Choosing one changes the whole page decisively:
/// the old mark dissolves, a soft burst of the new light blooms, the new mark writes
/// itself in, the underline slides to the chosen word and the light shifts color.
struct WhoStep: View {
    let model: OnboardingModel
    @Namespace private var underline
    @Environment(\.neonTint) private var tint

    private var kinds: [ConnectionKind] { ConnectionKind.allCases }
    private var chosen: ConnectionKind { model.draft.kind }
    /// The very first mark gets the slow opening write-in; later switches are quicker.
    @State private var hasSwitched = false
    /// Bumped on every switch. Used as the mark's identity so each switch gets a brand-new
    /// mark that writes itself in, even when tapping faster than the animations finish
    /// (keying by kind would revive a still-leaving copy that is already fully drawn).
    @State private var switchCount = 0
    /// True only for the app's first moment: the mark writes in slowly and alone, and the
    /// words arrive as the pen reaches the end of the thread.
    @State private var isOpening: Bool
    @State private var isSignInPending = false

    init(model: OnboardingModel) {
        self.model = model
        _isOpening = State(initialValue: !model.openingPlayed)
    }

    // MARK: Timing

    /// Words start rising while the pen is still writing the heart (opening write-in runs
    /// from 0.25 s to about 3.15 s). 2.35 s felt like waiting; 0.9 s felt rushed.
    private var wordsAt: Double { isOpening ? 1.6 : 0.55 }
    private var entrance: Entrance { .standard }

    var body: some View {
        // the wordmark's heart answers the big mark: it lights just after the sign has switched on
        StepScaffold(model: model, showsWordmark: true, wordmarkLightsAt: isOpening ? 3.25 : nil,
                     bottomDelay: isOpening ? wordsAt : 0.2, bottomEntrance: entrance) {
            VStack(alignment: .leading, spacing: 0) {
                mark
                    .parallax(-7)
                    .padding(.horizontal, -28)
                    .padding(.top, OnboardingLayout.markTop)
                Spacer(minLength: 20)
                question
                    .padding(.bottom, 20)
                    .parallax(2)
                    .rise(0, base: wordsAt, entrance)
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(kinds.enumerated()), id: \.element) { index, kind in
                        choice(kind).rise(index + 1, base: wordsAt, entrance)
                    }
                }
                .parallax(4)
                Spacer(minLength: 12)
            }
        } aside: {
            HStack(spacing: 18) {
                TextAction("Davet kodum var") {
                    withAnimation(Motion.ease(0.5)) { model.isJoining = true }
                }
                TextAction("Hesabım var") { isSignInPending = true }
            }
        } action: {
            GoButton(action: model.goNext)
        }
        .background {
            // a cinematic vignette on the backdrop (never over the controls): the corners fall off
            RadialGradient(colors: [.clear, .black.opacity(0.42)], center: UnitPoint(x: 0.5, y: 0.45),
                           startRadius: 220, endRadius: 560)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
        .onAppear { model.openingPlayed = true }
        .sheet(isPresented: $isSignInPending) {
            SignInSheet(model: model)
        }
    }

    // MARK: Question

    /// Its own layer: the question in Caslon's regular weight, the same family as the answers
    /// but clearly a voice above them.
    private var question: some View {
        Text("seni'yi kiminle kullanacaksın?")
            .font(Typography.serifRegular(19))
            .tracking(-0.1)
            .foregroundStyle(Palette.ink.opacity(0.72))
    }

    // MARK: Mark

    /// Only the chosen kind's mark is on stage. A new view per kind, so every switch
    /// plays the full exit → burst → write-in sequence.
    private var mark: some View {
        ZStack {
            LightBurst(trigger: chosen)
                .parallax(-6)
            markLayer(touch: true)
        }
        .aspectRatio(ThreadFigure.aspect, contentMode: .fit)
        .background(alignment: .top) {
            // the mark's light falling on the floor in front of it
            GeometryReader { geo in
                Ellipse()
                    .fill(tint.bloom.color)
                    .frame(width: geo.size.width * 0.62, height: 46)
                    .blur(radius: 30)
                    .opacity(0.2)
                    .position(x: geo.size.width * 0.42, y: geo.size.height * 0.985 - 6)
            }
            .allowsHitTesting(false)
        }
        .background(alignment: .top) {
            // the thread is a horizon: the mark shows faintly in a dark glass floor beneath it
            GeometryReader { geo in
                markLayer(touch: false)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .scaleEffect(x: 1, y: -1)
                    .offset(y: geo.size.height * 0.985 - 28)
                    .blur(radius: 2.5)
                    .opacity(0.17)
                    .mask(alignment: .top) {
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                            .frame(height: geo.size.height * 0.55)
                            .offset(y: geo.size.height * 0.985 - 28)
                    }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// The mark itself; also drawn upside down as its reflection, in step with the original.
    private func markLayer(touch: Bool) -> some View {
        ThreadMark(chosen.figure,
                   delay: isOpening && !hasSwitched ? 0.25 : 0.12,
                   duration: isOpening && !hasSwitched ? ThreadMark.openingDuration : 1.55,
                   respondsToTouch: touch)
            .id(switchCount)
            .transition(.asymmetric(
                insertion: .identity,
                removal: .modifier(active: Dissolve(amount: 1), identity: Dissolve(amount: 0))
            ))
    }

    // MARK: Choices

    private func choice(_ kind: ConnectionKind) -> some View {
        let isChosen = kind == chosen
        return Button {
            guard !isChosen else { return }
            hasSwitched = true
            switchCount += 1
            withAnimation(.smooth(duration: 0.55)) { model.choose(kind) }
        } label: {
            Text(OnboardingCopy.whoWord(kind))
                .displayStyle(46)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .overlay {
                    if isChosen {
                        // a glint of light crosses the word once when it's chosen
                        Glint(trigger: switchCount, delay: switchCount == 0 && isOpening ? wordsAt + 0.9 : 0.25)
                            .mask {
                                Text(OnboardingCopy.whoWord(kind))
                                    .displayStyle(46)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            .allowsHitTesting(false)
                    }
                }
                // the neon's warmth on its word
                .shadow(color: isChosen ? tint.glow.color.opacity(0.22) : .clear, radius: 16, y: 6)
                // depth of field: the chosen word is in focus, the others sit further back
                .opacity(isChosen ? 1 : 0.24)
                .blur(radius: isChosen ? 0 : 1.4)
                .scaleEffect(isChosen ? 1 : 0.9, anchor: .leading)
                .background(alignment: .leading) {
                    if isChosen {
                        // the light the neon underline throws up onto its word
                        Ellipse()
                            .fill(tint.bloom.color)
                            .frame(width: 260, height: 70)
                            .blur(radius: 38)
                            .opacity(0.2)
                            .offset(x: -10, y: 16)
                            .matchedGeometryEffect(id: "pool", in: underline)
                            .allowsHitTesting(false)
                    }
                }
                .padding(.bottom, 12)
                .overlay(alignment: .bottomLeading) {
                    if isChosen {
                        NeonUnderline()
                            .padding(.trailing, 8)
                            .padding(.bottom, 6)
                            .matchedGeometryEffect(id: "underline", in: underline)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .light), trigger: isChosen) { _, now in now }
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

/// Shared geometry so the mark sits in exactly the same place on the first two screens.
enum OnboardingLayout {
    /// The mark spans the full screen width (thread runs edge to edge).
    static let markTop: CGFloat = 0
}

/// The old mark leaves softly: fades, blurs and settles a little.
private struct Dissolve: ViewModifier {
    let amount: Double
    func body(content: Content) -> some View {
        content
            .opacity(1 - amount)
            .blur(radius: 10 * amount)
            .scaleEffect(1 - 0.05 * amount)
    }
}

/// A soft bloom of the new light behind the mark whenever the choice changes.
private struct LightBurst: View {
    let trigger: ConnectionKind
    @Environment(\.neonTint) private var tint

    private struct Frame { var scale: CGFloat = 0.5; var opacity: Double = 0 }

    var body: some View {
        Ellipse()
            .fill(tint.bloom.color)
            .frame(width: 210, height: 150)
            .blur(radius: 46)
            .keyframeAnimator(initialValue: Frame(), trigger: trigger) { content, f in
                content.scaleEffect(f.scale).opacity(f.opacity)
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    CubicKeyframe(0.55, duration: 0.01)
                    CubicKeyframe(1.35, duration: 1.1)
                }
                KeyframeTrack(\.opacity) {
                    LinearKeyframe(0, duration: 0.05)
                    CubicKeyframe(0.55, duration: 0.25)
                    CubicKeyframe(0, duration: 0.9)
                }
            }
            .offset(x: -40, y: -14)
            .allowsHitTesting(false)
    }
}

/// One soft band of light sweeping across, once per trigger.
private struct Glint: View {
    let trigger: Int
    let delay: Double
    @State private var phase: CGFloat = -0.4
    @Environment(\.neonTint) private var tint

    var body: some View {
        GeometryReader { geo in
            // the neon's own color: a sheen of the light, not a white flash
            LinearGradient(colors: [.clear, tint.mark.color.opacity(0.95), .clear],
                           startPoint: .leading, endPoint: .trailing)
                .frame(width: max(geo.size.width * 0.28, 60))
                .rotationEffect(.degrees(14))
                .offset(x: geo.size.width * phase)
                .frame(maxHeight: .infinity)
        }
        .task(id: trigger) {
            phase = -0.4
            try? await Task.sleep(for: .seconds(delay))
            withAnimation(.timingCurve(0.45, 0, 0.25, 1, duration: 1.15)) { phase = 1.15 }
        }
    }
}
