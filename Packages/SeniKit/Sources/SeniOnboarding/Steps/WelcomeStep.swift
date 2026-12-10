import SeniCore
import SeniDesign
import SwiftUI

/// The first screen (v1, couples only, 2026-12-08). There is nothing to choose any more, so the
/// screen is a single gesture: the heart is written in the dark, the sign switches on and lights
/// the wall, then one sentence says what seni is. Nothing else asks for attention.
///
/// Layout: the sign hangs in the open upper part of the page, edge to edge; the words sit low and
/// left like a caption under a picture; the bottom row is the way in.
///
/// The old who-screen (Sevgilimle. / Arkadaşımla. / Arkadaş grubumla., the mark rewriting itself
/// as heart / rings / loops) is archived in docs/friend-modes/ for when those modes return.
/// The first screen, and a way past its opening (Kaan 2026-12-09): from about a second after
/// the first widget starts being written, one tap anywhere goes straight to the finished
/// screen. Plain, and plainly a skip (Kaan 2026-12-09: a soft dissolve into a screen that
/// settled in by itself was too much; a dip to dark was too quick). Fast-forward to the end:
/// the finished screen, whole and still (heart lit, widgets lit, words in place), is laid over
/// the opening in one slow, even crossfade (1.5 s; Kaan: a touch slower than 1.1). What is already there stays where it is; what had
/// not come yet appears in place, all at once. One tick.
struct WelcomeScreen: View {
    let model: OnboardingModel
    @State private var take = 0
    @State private var skipped = false

    var body: some View {
        ZStack {
            WelcomeStep(model: model, onSkip: skip, finished: skipped)
                .id(take)
                .transition(.opacity.animation(.easeInOut(duration: 1.5)))
        }
    }

    private func skip() {
        Haptics.tick()
        withAnimation(.easeInOut(duration: 1.5)) {
            skipped = true
            take += 1
        }
    }
}

struct WelcomeStep: View {
    let model: OnboardingModel
    var onSkip: (() -> Void)?
    /// Arrived by a skip: everything is simply there, nothing settles in.
    let finished: Bool
    /// One tap skips the rest of the opening (see `WelcomeScreen`): open from about a second
    /// into the first widget's writing until the way in arrives.
    @State private var skippable = false
    @Environment(\.neonTint) private var tint
    @State private var isOpening: Bool
    @State private var isSignInPending = false
    @State private var isReturningPending = false
    /// The tube's light on the wall (0…1); comes up as the pen finishes.
    @State private var wallGlow: Double = 0
    /// The room is dark until the sign switches on.
    @State private var isRoomLit = false
    /// The widgets are all drawn: the words follow from here, so finishing them sooner brings
    /// the title sooner (no empty wait).
    @State private var widgetsDone = false
    private var wordsReady: Bool { !isOpening || widgetsDone }
    /// Seconds after the widgets are done (opening) or after appearing (coming back).
    private func after(_ opening: Double, else back: Double) -> Double {
        isOpening ? opening - Opening.widgetsDone : (finished ? 0 : back)
    }

    init(model: OnboardingModel, onSkip: (() -> Void)? = nil, finished: Bool = false) {
        self.model = model
        self.onSkip = onSkip
        self.finished = finished
        _wallGlow = State(initialValue: finished ? 1 : 0)
        _isRoomLit = State(initialValue: finished)
        _isOpening = State(initialValue: !model.openingPlayed)
        _camera = State(initialValue: model.openingPlayed ? 1 : 0)
        _dock = State(initialValue: model.openingPlayed ? 1 : 0)
        _wallOut = State(initialValue: model.openingPlayed)
    }

    private var figure: ThreadFigure { model.draft.kind.figure }

    /// The opening, directed like a film's opening shot (2026-12-08, v2). Principles: one focus at
    /// a time (staging: only one thing moves, or a group moving as one), slow in / slow out, a
    /// held beat after every arrival, and one continuous move that ties it together instead of
    /// many small events. The move is a pull-back reveal: start close on a detail with no
    /// context, then draw back so the context itself is the surprise.
    ///  1. close on the wall: the pen writes the heart alone in the dark, big (timing tuned by Kaan);
    ///  2. the sign switches on and lights the wall (from 0.8 s before the pen lifts, Kaan);
    ///     a held breath on the lit heart;
    ///  3. the camera draws back, slowly starting, long soft landing: the heart settles to its
    ///     place and the world around it comes out of the dark, nearest pieces first, each
    ///     drifting by its depth (see `WallCollage`); the wordmark arrives as the frame settles;
    ///  4. the title in two beats, "Sevgilin," then "hep ekranında.";
    ///  5. the subtitle; last, the way in.
    /// Nothing on the cards changes while anything is still arriving (Kaan): they come in already
    /// full, and their contents only start to turn once the whole screen is there.
    /// Coming back to this screen, everything is simply there.
    private enum Opening {
        static let mark = 0.35
        static var penLifts: Double { mark + ThreadMark.openingDuration }
        static var pullBack: Double { penLifts + 0.4 }
        static let pullDuration = 3.2
        static var settled: Double { pullBack + pullDuration }
        static var wordmark: Double { pullBack + 2.0 }
        /// The heart goes home once the phone is in frame: the camera's soft landing, then this.
        static var dock: Double { pullBack + 2.5 }
        static let dockDuration = 2.8
        /// Strictly one thing at a time (Kaan 2026-12-09: the focus kept sliding): the heart lands
        /// first, then the widgets switch on one after another, each finished before the next
        /// (see `WallCollage.arrive`), and only then the title.
        /// The flight's long soft landing looks done ~1 s early; waiting for its very end left
        /// an empty phone on screen.
        static var widgets: Double { dock + dockDuration - 0.85 }
        static var widgetsDone: Double {
            widgets + WallCollage.revealTotal
        }
        /// The title after a held breath on the finished home screen.
        static var title: Double { widgetsDone + 0.45 }
        /// "hep ekranında." after "Sevgilin," lands (Kaan: a little longer between them).
        static var titleEnd: Double { title + 0.8 }
        /// "ekranında" starts to crackle on once "hep" has landed.
        static var wordOn: Double { titleEnd + 0.95 }
        /// The rest waits until the word has lit (Kaan: they came almost together).
        static var subtitle: Double { wordOn + Crackle.settled + 0.6 }
        /// The buttons come with the subtitle, as one (Kaan 2026-12-09).
        static var bottom: Double { subtitle }
    }

    /// One change every this many seconds: the title first, the wall half a period later, so two
    /// things never move at once.
    static let titleEvery = 4.0
    /// When the title's word first turns: a breath after the way in has landed.
    private var titleTurnsAt: Double { isOpening ? Opening.bottom + 1.0 : 1.6 }
    /// When the cards' contents start to turn: halfway between two title changes.
    private var turnsAt: Double { titleTurnsAt + Self.titleEvery / 2 }

    /// The camera, 0 (close on the heart) … 1 (settled).
    @State private var camera: Double = 1
    /// The sign becoming the app's icon on the phone's home screen, 0 (the sign) … 1 (the icon).
    /// It rides the same pull-back, a beat behind it (Kaan: the heart can shrink right down and
    /// become a small icon on the phone).
    @State private var dock: Double = 1
    /// The sign's light on the wall goes out as the heart lifts off (it would linger as a
    /// blurred ghost of the big heart otherwise).
    @State private var wallOut = false
    /// When "ekranında" started to crackle on; done once it has settled.
    @State private var wordOnAt: Date?
    @State private var crackleDone = false
    /// When the title started to switch on (the widgets done); and once it all holds.
    @State private var titleAt: Date?
    @State private var titleSettled = false

    /// The seni icon's place on the home screen, relative to the sign's center (first column,
    /// second row, under the top widgets), its size, and how much of it the heart fills (as in
    /// the real app icon).
    static var iconSize: CGFloat { 57 * (isCompact ? 0.8 : 1) }
    /// A little air between the goals and the icon (Kaan 2026-12-09: it sat tight under them).
    static var iconAt: CGVector { CGVector(dx: -123 * (isCompact ? 0.8 : 1), dy: 110 * (isCompact ? 0.8 : 1)) }
    /// The sign's scale at the icon: the heart (30% of the mark's width) fills 56% of the icon.
    private static var iconScale: CGFloat { iconSize * 0.56 / (0.302 * markWidth) }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var cameraScale: CGFloat { reduceMotion ? 1 : 1 + WallCollage.zoom * CGFloat(1 - camera) }

    /// The title arrives a touch slower and softer than everything else: the title card.
    private var titleEntrance: Entrance {
        finished ? Self.inPlace : Entrance(duration: 1.25, distance: 12, blur: 9, stagger: 0)
    }

    private var wordsEntrance: Entrance {
        finished ? Self.inPlace : Entrance(duration: 1.0, distance: 10, blur: 4, stagger: 0.09)
    }
    /// For the scaffold's own bottom entrance: none (this screen times its bottom row itself).
    private static let inPlace = Entrance(duration: 0.01, distance: 0, blur: 0, stagger: 0)

    var body: some View {
        StepScaffold(model: model, showsWordmark: false, wordmarkLightsAt: nil, // the phone's status bar sits there now
                     wordmarkDelay: isOpening ? Opening.wordmark : 0,
                     bottomDelay: 0, bottomEntrance: Self.inPlace) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    sign
                    Spacer(minLength: 0)
                }
                .background {
                    WallLight(isLit: isRoomLit || !isOpening, textured: false) { wallSource }
                        .padding(.horizontal, -28)
                        .padding(.vertical, -40)
                        // soft light: scaling it as a picture costs nothing
                        .scaleEffect(cameraScale)
                }
                .background {
                    // what can be on their screen, drawn faintly on the same wall
                    Group {
                        if WallDecor.current == .icons {
                            WallSketches(light: wallGlow, compact: Self.isCompact).parallax(-2)
                        } else {
                            // the widgets come out one by one as the heart leaves the middle for
                            // its icon, which lands last, under them
                            WallCollage(light: wallGlow, compact: Self.isCompact,
                                        appearAt: isOpening ? Opening.widgets : nil, turnAt: turnsAt,
                                        onDone: { widgetsDone = true })
                        }
                    }
                        .padding(.horizontal, -28)
                        // faint, soft pieces: scaled as a picture too
                        .scaleEffect(cameraScale)
                }
                // the camera: close on the heart at first, then the slow pull-back. The sign itself
                // is drawn at its real size on every frame (see `sign`): scaled up as a picture the
                // thin glass and its glow went soft (Kaan: "looks low quality" while big).
                // the pull-back ends on a phone: its screen is the wall, the pieces are widgets on
                // it (Kaan: they read as screens inside an app). The phone is part of the world:
                // while the camera is close it is far outside the frame, and its edges come in
                // with the same one move.
                .mask { PhoneBody(compact: Self.isCompact, filled: true).scaleEffect(cameraScale) }
                .overlay { PhoneBody(compact: Self.isCompact, filled: false).scaleEffect(cameraScale) }
                // the sign and its wall sit a little high, so the title has air above it (Kaan)
                .offset(y: Self.isCompact ? -10 : -18)
                .task {
                    guard isOpening, camera < 1 else { return }
                    try? await Task.sleep(for: .seconds(Opening.pullBack))
                    // slow to start, long soft landing
                    withAnimation(reduceMotion ? .easeInOut(duration: 1.6)
                                  : .timingCurve(0.55, 0, 0.15, 1, duration: Opening.pullDuration)) {
                        camera = 1
                    }
                    // then the heart goes home (see DockingSign)
                    try? await Task.sleep(for: .seconds(Opening.dock - Opening.pullBack))
                    // even in, even out: the trip is the focus, so it reads at one steady pace
                    withAnimation(reduceMotion ? .easeInOut(duration: 1.2)
                                  : .timingCurve(0.6, 0, 0.3, 1, duration: Opening.dockDuration)) {
                        dock = 1
                    }
                    withAnimation(.easeOut(duration: 0.7)) { wallOut = true }
                }
                words
                    .padding(.bottom, Self.isCompact ? 18 : 30)
            }

        } aside: {
            // the bottom row waits for the words too (its own entrance, so it can wait)
            Group {
                if wordsReady {
                    TextAction("Davet kodum ya da hesabım var") { isReturningPending = true }
                        .rise(0, base: after(Opening.bottom, else: 0.25), wordsEntrance)
                } else {
                    TextAction("Davet kodum ya da hesabım var") {}.hidden()
                }
            }
        } action: {
            ZStack {
                if wordsReady {
                    GoButton(action: model.goNext)
                        .rise(0, base: after(Opening.bottom, else: 0.25), wordsEntrance)
                } else {
                    GoButton {}.hidden()
                }
            }
        }
        .onAppear { model.openingPlayed = true }
        .contentShape(Rectangle())
        .simultaneousGesture(TapGesture().onEnded {
            guard skippable, let onSkip else { return }
            skippable = false
            onSkip()
        })
        .task {
            guard isOpening, onSkip != nil else { return }
            // the first widget surfaces, its writing starts `writeAfter` later, then a second
            let open = Opening.widgets + WallCollage.writeAfter + 1.0
            try? await Task.sleep(for: .seconds(open))
            guard !Task.isCancelled else { return }
            skippable = true
            try? await Task.sleep(for: .seconds(Opening.bottom - open))
            skippable = false
        }
        .confirmationDialog("", isPresented: $isReturningPending, titleVisibility: .hidden) {
            Button("Davet kodum var") {
                withAnimation(Motion.ease(0.5)) { model.isJoining = true }
            }
            Button("Hesabım var") { isSignInPending = true }
            Button("Vazgeç", role: .cancel) {}
        }
        .sheet(isPresented: $isSignInPending) { SignInSheet(model: model) }
    }

    // MARK: Words

    /// A caption under the sign: who it is for, in two weights of the same serif, and one plain
    /// line about where it lives. Read top to bottom once, a line at a time.
    private var words: some View {
        VStack(alignment: .leading, spacing: Self.isCompact ? 12 : 16) {
            VStack(alignment: .leading, spacing: 0) {
                // the title switches on letter by letter like "ekranında" (Kaan 2026-12-09), in
                // plain ink: the pink light stays that word's own
                titleWord("Sevgilin,", at: Opening.title)
                    .displayStyle(Self.isCompact ? 38 : 46)
                    .later(wordsReady) { $0.rise(0, base: after(Opening.title, else: 0.15), crackles ? Self.inPlace : titleEntrance) }
                // fixed again (Kaan 2026-12-08: the turning word is gone, "ekranında" it is);
                // the word itself carries the sign's light, faintly (see `litWord`)
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    titleWord("hep ", at: Opening.titleEnd)
                    litWord("ekranında")
                }
                    .font(Typography.serifRegular(Self.isCompact ? 38 : 46))
                    .tracking(-0.9)
                    .foregroundStyle(Palette.ink.opacity(0.9))
                    .later(wordsReady) { $0.rise(0, base: after(Opening.titleEnd, else: 0.2), crackles ? Self.inPlace : titleEntrance) }
            }
            .task(id: widgetsDone) {
                if crackles, widgetsDone, titleAt == nil { titleAt = .now }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityElement(children: .combine)
            Text("Evde mi, yolda mı, uyudu mu.\nKaçıncı gününüz, kavuşmaya kaç gün var.\nAranızdaki her küçük şey, her an ekranında.")
                .font(Typography.body)
                .foregroundStyle(Palette.mute)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .later(wordsReady) { $0.rise(0, base: after(Opening.subtitle, else: 0.25), wordsEntrance) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The title's words switch on as the sign's did (opening only; coming back, or with
    /// Reduce Motion, they rise in as before).
    private var crackles: Bool { isOpening && !reduceMotion }

    /// "Sevgilin," and "hep": the same letter-by-letter switch-on as "ekranında" (see `Crackle`),
    /// from `start` on the opening's clock, without its pink light or its tired letter.
    @ViewBuilder
    private func titleWord(_ word: String, at start: Double) -> some View {
        if crackles {
            TimelineView(.animation(paused: titleAt == nil || titleSettled)) { context in
                let t = titleAt.map { context.date.timeIntervalSince($0) - (start - Opening.widgetsDone) } ?? -1
                Text(verbatim: word)
                    .modifier(CrackleText(t: t, fixed: nil, letters: word.count, tired: false))
                    .onChange(of: start == Opening.titleEnd && t >= Crackle.settled + 0.3) { _, done in
                        if done { titleSettled = true }
                    }
            }
        } else {
            Text(verbatim: word)
        }
    }

    /// "ekranında", a neon word (Kaan: the nostalgic crackle of a faulty sign, and its own
    /// entrance, apart from "hep"). Dark until "hep" has landed; then it crackles on letter by
    /// letter (see `Crackle`), in the sign's palest pink laid over cream at 70% with a faint
    /// breath of its light behind, and holds. The period follows once the word is lit.
    private func litWord(_ word: String) -> some View {
        TimelineView(.animation(paused: wordOnAt == nil || crackleDone)) { context in
            let t = wordOnAt.map { context.date.timeIntervalSince($0) } ?? (isOpening ? -1 : 9)
            let lit = !isOpening || reduceMotion ? (wordOnAt != nil || !isOpening ? 1.0 : 0.0) : nil
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                ZStack {
                    Text(word)
                    Text(word).foregroundStyle(tint.mark.color.opacity(0.7))
                }
                .modifier(CrackleText(t: t, fixed: lit, letters: word.count))
                .shadow(color: tint.bloom.color.opacity(0.3), radius: 14)
                Text(verbatim: ".")
                    .opacity(lit ?? min(1, max(0, (t - Crackle.settled) / 0.4)))
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.8) : nil, value: wordOnAt != nil)
            .onChange(of: t >= Crackle.settled + 0.5) { _, done in if done { crackleDone = true } }
        }
        .task(id: widgetsDone) {
            guard isOpening, widgetsDone, wordOnAt == nil else { return }
            try? await Task.sleep(for: .seconds(Opening.wordOn - Opening.widgetsDone))
            guard !Task.isCancelled else { return }
            wordOnAt = .now
        }
    }

    // MARK: The sign

    /// iPhone SE / 8-size screens: everything tightens a little.
    static var isCompact: Bool {
        #if os(iOS)
        UIScreen.main.bounds.height < 700
        #else
        false
        #endif
    }

    /// Frame of the centered thread; the heart itself is about a third of it.
    private static var markWidth: CGFloat { isCompact ? 330 : 420 }
    private static var markHeight: CGFloat { markWidth / ThreadFigure.aspect }
    /// The heart's drawing is a little below the middle of its 900 × 420 design space.
    private static var dy: CGFloat { (210 - 246) / 420 * markHeight }

    private var sign: some View {
        DockingSign(figure: figure, isOpening: isOpening, reduceMotion: reduceMotion,
                    lit: finished, camera: camera, dock: dock)
    }

    /// The sign, drawn fresh on every frame of the camera's pull-back and of its trip home
    /// (both values are animated; see `animatableData`), so it can follow a curve, stay sharp
    /// at any size, and have the window close around it.
    ///
    /// Going home (Kaan: "make the effect much nicer"): the heart lifts off the wall along a
    /// soft arc down to its place on the home screen, shrinking as it goes; a window closes in
    /// around it, reeling the thread's ends in, and that window is what becomes the icon's tile.
    /// One shape, one move: nothing pops in.
    private struct DockingSign: View, Animatable {
        let figure: ThreadFigure
        let isOpening: Bool
        let reduceMotion: Bool
        /// Already on (after a skip): not written again.
        let lit: Bool
        var camera: Double
        var dock: Double

        var animatableData: AnimatablePair<Double, Double> {
            get { AnimatablePair(camera, dock) }
            set { camera = newValue.first; dock = newValue.second }
        }

        private static func ease(_ a: Double, _ b: Double, _ x: Double) -> CGFloat {
            let t = min(max((x - a) / (b - a), 0), 1)
            return CGFloat(t * t * (3 - 2 * t))
        }

        var body: some View {
            let e = CGFloat(dock)
            let cam: CGFloat = reduceMotion ? 1 : 1 + WallCollage.zoom * CGFloat(1 - camera)
            let z = cam * (1 + (WelcomeStep.iconScale - 1) * e)
            let width = WelcomeStep.markWidth * z, height = WelcomeStep.markHeight * z
            // the arc: first down, then sideways into the slot
            let to = WelcomeStep.iconAt
            let c = CGPoint(x: to.dx * 0.12, y: to.dy * 1.05)
            let x = 2 * (1 - e) * e * c.x + e * e * to.dx
            let y = 2 * (1 - e) * e * c.y + e * e * to.dy
            // the closing window, from the whole wall to the tile
            let k = Self.ease(0.1, 0.9, dock)
            let tile = WelcomeStep.iconSize
            let winW = width * 1.2 + (tile - width * 1.2) * k
            let winH = height * 2 + (tile - height * 2) * k
            let radius = tile * 0.225 * k
            let window = RoundedRectangle(cornerRadius: radius, style: .continuous)
            let glass = Double(Self.ease(0.45, 1, dock))

            // an overlay on a fixed-height spacer, so the thread can run past both screen edges
            // without widening the page
            return Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .overlay {
                    ZStack {
                        // the tile: the window itself, its glass darkening as it closes
                        window.fill(Color(red: 0.07, green: 0.05, blue: 0.06))
                            .overlay(window.strokeBorder(Palette.ink.opacity(0.18), lineWidth: 0.8))
                            .frame(width: winW, height: winH)
                            .opacity(glass)
                        ThreadMark(figure,
                                   writesIn: !lit,
                                   isActive: !lit,
                                   delay: isOpening ? Opening.mark : 0.1,
                                   duration: isOpening ? ThreadMark.openingDuration : 1.55,
                                   width: 4.2,
                                   // nothing happens on touch here (Kaan)
                                   respondsToTouch: false,
                                   span: .centered,
                                   tube: true,
                                   glints: false,
                                   zoom: z,
                                   // the glass's white-hot middle brighter than white on HDR screens
                                   hdr: true,
                                   vivid: true,
                                   // switches on a tick sooner after the heart is drawn (Kaan
                                   // 2026-12-09: "bi tik"; was 0.3)
                                   switchOnLead: isOpening ? 0.45 : 0.3)
                            .frame(width: width, height: height)
                            .offset(y: WelcomeStep.dy * z)
                            // the thread's ends are reeled in by the closing window; its edge
                            // soft while it moves, crisp once it is the tile
                            .mask {
                                window.fill(.white)
                                    .frame(width: winW, height: winH)
                                    .blur(radius: 10 * (1 - k))
                            }
                    }
                    .frame(width: width, height: height)
                    .overlay {
                        Text(verbatim: "seni")
                            .font(.system(size: 10 * (WelcomeStep.isCompact ? 0.8 : 1), weight: .medium))
                            .foregroundStyle(Palette.ink.opacity(0.6))
                            .offset(y: tile / 2 + 11 + 4 * (1 - Self.ease(0.8, 1, dock)))
                            .opacity(Double(Self.ease(0.8, 1, dock)))
                    }
                    .offset(x: x, y: y)
                }
                .parallax(-4)
                .accessibilityHidden(true)
        }
    }

    private var wallSource: some View {
        ZStack {
            ThreadStroke(figure, progress: 1, width: 46, span: .centered, uniform: true)
                .fill(tint.bloom.saturated(1.45).color.opacity(0.07))
                .blur(radius: 30)
            ThreadStroke(figure, progress: 1, width: 13, span: .centered, uniform: true)
                .fill(tint.bloom.saturated(1.45).color.opacity(0.26))
                .blur(radius: 7)
        }
            .frame(width: Self.markWidth, height: Self.markHeight)
            .offset(y: Self.dy)
            .opacity(wallOut ? 0 : wallGlow)
            .task {
                guard !finished else { return }
                let done = isOpening ? Opening.penLifts : 0.1 + 1.55
                // the wall warms up 0.95 s before the pen lifts (Kaan; was 0.8, moved with the
                // sign's switch-on 2026-12-09)
                try? await Task.sleep(for: .seconds(max(0, done - 0.95)))
                guard !Task.isCancelled else { return }
                isRoomLit = true
                withAnimation(.easeOut(duration: 1.4)) { wallGlow = 1 }
            }
    }
}

/// Faint line drawings on the wall around the sign: the things they can put on their screens
/// (days together, the countdown, the distance, sleep, steps, a league, good morning).
/// Built not to compete with the heart:
///  - they are lit *by the sign*: they come up with its light on the wall (not as a new event)
///    and grow fainter with distance from it, so the eye lands on the heart and finds them in
///    the periphery;
///  - plain ink, never pink (the color belongs to the heart); slightly soft, and they move less
///    with the phone's tilt than the sign, so they read as behind it;
///  - nothing moves or blinks; a loose, uneven ring that keeps off the heart, its thread and the words.
private struct WallSketches: View {
    /// The sign's light on the wall, 0…1.
    let light: Double
    let compact: Bool

    /// Offsets from the heart's center (points, regular screens) and widths.
    private static let pieces: [(motif: TrackerArt.Motif, x: CGFloat, y: CGFloat, w: CGFloat)] = [
        (.calendar, -118, -150, 66),
        (.moon, 112, -172, 58),
        (.hourglass, -150, -38, 52),
        (.pins, 150, -58, 62),
        (.footsteps, -128, 128, 60),
        (.swirl, 122, 140, 56),
        (.morning, -14, -208, 52),
    ]

    var body: some View {
        GeometryReader { geo in
            let c = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let k: CGFloat = compact ? 0.8 : 1
            ForEach(Array(Self.pieces.enumerated()), id: \.offset) { _, piece in
                let dx = piece.x * k, dy = piece.y * k
                // light falls off with distance from the tube
                let falloff = max(0, 1 - hypot(dx, dy) / 330)
                TrackerArt(piece.motif, isLit: false)
                    .frame(width: piece.w * k)
                    .blur(radius: 0.5)
                    .opacity((0.05 + 0.13 * falloff) * light)
                    .position(x: c.x + dx, y: c.y + dy)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}


/// Which wall decor to show (2026-12-08). Debug: `-seniWall icons|collage`.
/// (A neat 2×2 grid of ghost widgets was tried and rejected: "too orderly".)
enum WallDecor: String {
    case icons, collage

    static var current: WallDecor {
        #if DEBUG
        if let raw = UserDefaults.standard.string(forKey: "seniWall"), let d = WallDecor(rawValue: raw) { return d }
        #endif
        return .collage
    }
}

/// Order inside chaos: pieces of a phone (widgets, a notification, lock-screen bits) scattered
/// around the sign at different sizes, depths and angles, some running off the screen's edge, like
/// a home screen that came apart around the heart. One hand (hairline ink), one light.
///
/// First launch, the pieces are not *added*, they are *revealed* (2026-12-08, v2 after Kaan found
/// one-by-one popping cards cheap and distracting): the opening starts close on the heart, and
/// one slow camera pull-back (see `WelcomeStep.Opening`) discovers the world around it. Each
/// piece comes out of the dark and into focus as the frame widens, nearest first, and drifts in
/// by its own depth (near pieces travel more than far ones, so the space reads as real). No piece
/// moves on its own, nothing crosses the heart, so the eye never has two things to follow.
/// They arrive already full; only once everything on the screen is there do their contents
/// start to turn now and then (`RollText`), one piece at a time.
///
/// Settled, they stay out of the heart's way: only the sign lights them (their heart-facing edge
/// catches its pink, the rest fades with distance), near pieces are out of focus, far ones small
/// and dim, each layer drifts with the phone's tilt by its depth.
/// The phone the opening pulls back to: a thin outline with the island at the top, fading out
/// toward the title. `filled` is its screen, used as the scene's mask.
private struct PhoneBody: View {
    let compact: Bool
    let filled: Bool
    /// Size and place around the heart (the scene's center), in points.
    static let width: CGFloat = 356
    static let top: CGFloat = -236
    static let height: CGFloat = 640

    var body: some View {
        let k: CGFloat = compact ? 0.8 : 1
        let shape = RoundedRectangle(cornerRadius: 54 * k, style: .continuous)
        let size = CGSize(width: Self.width * k, height: Self.height * k)
        Group {
            if filled {
                shape.fill(Color.white).frame(width: size.width, height: size.height)
            } else {
                ZStack(alignment: .top) {
                    shape.strokeBorder(Palette.ink.opacity(0.32), lineWidth: 1.1)
                    Capsule().strokeBorder(Palette.ink.opacity(0.22), lineWidth: 1)
                        .frame(width: 92 * k, height: 27 * k)
                        .padding(.top, 13 * k)
                    HStack {
                        // the real time, the way the status bar shows it (no AM/PM) (Kaan)
                        TimelineView(.everyMinute) { ctx in
                            Text(ctx.date, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
                                .monospacedDigit()
                        }
                        .font(.system(size: 13 * k, weight: .semibold))
                        Spacer()
                        HStack(spacing: 4 * k) {
                            Image(systemName: "cellularbars")
                            Image(systemName: "wifi")
                            Image(systemName: "battery.75percent")
                        }
                        .font(.system(size: 11 * k, weight: .semibold))
                    }
                    .foregroundStyle(Palette.ink.opacity(0.4))
                    .padding(.horizontal, 30 * k)
                    .padding(.top, 19 * k)
                }
                .frame(width: size.width, height: size.height)
                // the phone runs on under the words: its sides fade out before the title
                .mask(LinearGradient(stops: [.init(color: .white, location: 0),
                                             .init(color: .white, location: 0.6),
                                             .init(color: .clear, location: 0.72)],
                                     startPoint: .top, endPoint: .bottom))
            }
        }
        .offset(y: (Self.top + Self.height / 2) * k)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct WallCollage: View {
    let light: Double
    let compact: Bool
    /// When the widgets start to arrive, one by one; nil: they are simply there.
    let appearAt: Double?
    /// When the contents start to turn.
    let turnAt: Double
    /// Called once the last widget is drawn.
    var onDone: (() -> Void)? = nil

    /// How far in the camera starts (scale of the whole wall).
    static let zoom: CGFloat = 0.5
    /// One piece changes, then the wall rests this long before the next.
    private static let turnEvery = WelcomeStep.titleEvery
    /// The home screen arrives the way a real one does after unlocking (the motion people already
    /// read as "my home screen", Kaan: the one-by-one pop read as an app, not a phone): all of it
    /// as one, each widget a little large and further out, gathering in to its place. Pieces
    /// nearer the middle lead by a hair, so it is one breath, not four events.
    ///
    /// 2026-12-09 (Kaan: one by one, strictly in turn). v1 ran a point of pink light round each
    /// edge like a fuse: rejected, it read as a loading border (backup: scratchpad
    /// WelcomeStep.fuse.swift). v2 washed light over a finished card: rejected, "the card just
    /// appears, it needs drawing" (backup: WelcomeStep.light.swift). v3, the opening's own pen
    /// (see `Reveal`): a soft nib draws each widget's edge in one unhurried stroke from its top
    /// left corner, like a hand, then its contents are written in reading order. One small
    /// moving point on screen at a time, so the eye simply follows it.
    /// Reading order (top left, top right, the ring), the goals last: the main feature gets the
    /// final beat. They start only after the heart has landed on its icon.
    /// v16 (Kaan 2026-12-09): the status card, then the goals right under it, each surfacing and
    /// then its contents written in slowly; then the two counters ("Birlikte", "Kavuşmaya")
    /// simply surface.
    /// v17 (Kaan 2026-12-09): the wide goals first, at the top; then the status card under it,
    /// then the one counter beside that. Nothing else.
    private static let revealOrder = [2, 0, 1]
    /// The cards whose contents are written in (the rest surface already filled).
    /// v18 (Kaan 2026-12-09: no writing after all): none; every widget switches on (see `SwitchOn`).
    private static let written: Set<Int> = []
    /// One at a time (Kaan): the next starts only once the last has settled, after a hair of rest.
    /// v4 (Kaan: "too quick, careless"): a rhythm instead of one speed. The first is drawn
    /// slowest (it teaches the eye what is happening), the two small ones quicker, the goals
    /// last and longest: their days are checked off one by one, the finale.
    /// Per piece index (medium, days, goal, ring), in seconds.
    ///
    /// v5 (Kaan): contents strictly in reading order (the house came between "Evde" and "2 saattir",
    /// the eye went right and back), and the first two show what they can do once drawn: the
    /// status was erased and rewritten (dropped 2026-12-09, Kaan: no erasing at all). Timings in
    /// seconds (see `Reveal`).
    /// Per piece index (medium, days, goal, ring): the pen's time round the edge, and the whole.
    /// v10 (Kaan: too long a wait): tighter, and only the status card plays its trick; the
    /// goals are written once.
    /// No pen round the edge any more: this is the beat before the writing starts.
    static let penTimes: [Double] = [0.35, 0.55, 0.35, 0.55]
    static let revealDurations: [Double] = [2.3, 1.75, 3.2, 1.6]
    /// A written card's writing starts this long after it begins to surface.
    static let writeAfter = 0.35
    /// What each shows once drawn (its contents index): the status ends on "İşte".
    private static let revealEndsOn = [0, 0, 0, 0]
    /// Goals: the first day's beat after the edge closes, and the beat between days (Kaan: 0.07
    /// went by too fast).
    static let goalDays = (base: 0.95, step: 0.1)
    /// The pen lifts from one and goes to the next.
    static let revealRest = 0.15
    /// v14 (Kaan 2026-12-09: drawing them took too long, "pick an entrance that fits here"):
    /// no more drawing. Each widget surfaces the way a screen's content comes into focus: out
    /// of a soft blur, a hair small and low, settling into place on a gentle spring, a soft
    /// tick as it lands. Still one by one, in reading order, but overlapping a little, so the
    /// four read as one breath. (The drawn version: scratchpad WelcomeStep.v13-drawn.swift.)
    /// v15 (Kaan: too quick, no order of focus): strictly one at a time. Each settles fully
    /// before the next begins, so the eye has one place to be.
    /// v18: each switches on over `switchOn` s; the next waits until it has settled.
    static let switchOn = 1.1
    static let arriveEvery = 1.2
    static let arriveSettle = 1.1
    static var revealTotal: Double {
        revealOrder.reduce(0) { sum, i in
            sum + (written.contains(i) ? writeAfter + revealDurations[i] + revealRest : arriveEvery)
        } - arriveEvery + arriveSettle
    }
    /// Which piece turns next: spread around the heart, never two neighbours in a row.
    private static let turnOrder = [1, 2, 0]

    enum Kind {
        case medium, notification, days, ring, goal, inline
    }

    /// x, y: center relative to the heart (points); w: width; r: degrees; depth 0 (far) … 1 (near);
    /// lift: extra presence for a piece that must read (goals: one of the main features, Kaan).
    private struct Piece {
        let kind: Kind; let x, y, w, r, depth: CGFloat; var lift: CGFloat = 1
    }

    /// A home screen (Kaan 2026-12-08: the tilted pieces read as screens inside an app, not as
    /// widgets): straight widgets, on the screen of the phone the camera pulls back to.
    /// Only real home-screen things: no notification, no lock-screen line.
    private static let pieces: [Piece] = [
        // row 2 (Kaan 2026-12-09: the wide goals on top, then "Evde" and one thing beside it,
        // nothing else): the status card and the days together
        Piece(kind: .medium, x: -58, y: 9.8, w: 186, r: 0, depth: 0.3),
        Piece(kind: .days, x: 109, y: 9.8, w: 84, r: 0, depth: 0.2),
        // row 1, clear of the island (Kaan: it touched the notch); sharp, a little brighter:
        // goals have to read at a glance. Wide, the width of the row (Kaan: "the wide one is
        // great, put it here too")
        Piece(kind: .goal, x: 0, y: -110.7, w: 302, r: 0, depth: 0.1, lift: 1.2),
        // row 3 is the seni icon on the left (WelcomeStep.iconAt)
    ]

    /// How visible a piece is in full light: fades with distance from the sign, a little with depth.
    /// 2026-12-09 (Kaan: too dark, find the middle): was 0.13 + 0.22 (≈0.25–0.3, goals 0.58);
    /// now ≈0.6, goals ≈0.8. Still under the title and the heart, but they read as widgets.
    private static func presence(_ p: Piece, falloff: CGFloat) -> Double {
        let lit: CGFloat = 0.46 + 0.22 * falloff
        let focus: CGFloat = 0.85 + 0.2 * (1 - p.depth)
        return Double(min(1, lit * focus * p.lift))
    }

    @Environment(\.neonTint) private var tint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// How many times each piece has turned.
    @State private var turns = Array(repeating: WallCollage.frozenTurn ?? 0, count: WallCollage.pieces.count)
    /// Each widget's entrance, 0 (dark) … 1 (on); animated linearly, eased inside `Reveal`.
    @State private var reveal: [Double]
    /// Each widget has surfaced (see `arriveEvery`).
    @State private var shown: [Bool]
    /// Each widget's switch-on, 0 … 1 (see `SwitchOn`).
    @State private var lit: [Double]


    init(light: Double, compact: Bool, appearAt: Double?, turnAt: Double,
         onDone: (() -> Void)? = nil) {
        self.light = light; self.compact = compact; self.appearAt = appearAt; self.turnAt = turnAt
        self.onDone = onDone
        _reveal = State(initialValue: (0..<Self.pieces.count).map { appearAt != nil && Self.written.contains($0) ? 0 : 1 })
        _shown = State(initialValue: Array(repeating: appearAt == nil, count: Self.pieces.count))
        _lit = State(initialValue: Array(repeating: appearAt == nil ? 1 : 0, count: Self.pieces.count))
    }

    /// DEBUG: `-seniCardTurn N` opens every card on its Nth content and stops the turning, to
    /// check each variant still fits.
    private static var frozenTurn: Int? {
        #if DEBUG
        UserDefaults.standard.object(forKey: "seniCardTurn") != nil
            ? UserDefaults.standard.integer(forKey: "seniCardTurn") : nil
        #else
        nil
        #endif
    }


    var body: some View {
        GeometryReader { geo in
            let c = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let k: CGFloat = compact ? 0.8 : 1
            ForEach(Array(Self.pieces.enumerated()), id: \.offset) { i, p in
                let dx = p.x * k, dy = p.y * k
                let falloff = max(0, 1 - hypot(dx, dy) / 360)
                // the direction the heart's light comes from, as seen from this piece
                let toHeart = CGVector(dx: -dx, dy: -dy)
                piece(p, turn: turns[i], k: k, toHeart: toHeart, falloff: falloff,
                      presence: Self.presence(p, falloff: falloff),
                      reveal: reveal[i],
                      timing: (Self.revealDurations[i], Self.penTimes[i]))
                    .rotationEffect(.degrees(p.r))
                    .blur(radius: p.depth > 0.7 ? 1.6 * p.depth : 0)
                    // switching on like the sign (Reduce Motion: a fade)
                    .modifier(SwitchOn(p: reduceMotion ? (shown[i] ? 1 : 0) : lit[i]))
                    .opacity(light)
                    .position(x: c.x + dx, y: c.y + dy)
                    .parallax(-1 - 5 * p.depth)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task { await arrive() }
        .task { await conduct() }
    }

    /// The widgets switching on one by one, each with a soft tick as its circuit closes.
    private func arrive() async {
        guard let appearAt else { return }
        try? await Task.sleep(for: .seconds(appearAt))
        for (n, i) in Self.revealOrder.enumerated() {
            guard !Task.isCancelled else { return }
            let last = n == Self.revealOrder.count - 1
            withAnimation(reduceMotion ? .easeOut(duration: 0.6) : nil) { shown[i] = true }
            if !reduceMotion {
                withAnimation(.linear(duration: Self.switchOn)) { lit[i] = 1 }
                // a soft tick as it catches (see `SwitchOn`)
                Task {
                    try? await Task.sleep(for: .seconds(Self.switchOn * 0.33))
                    Haptics.tick()
                }
            }
            if Self.written.contains(i) {
                // then its contents, written in reading order
                try? await Task.sleep(for: .seconds(Self.writeAfter))
                guard !Task.isCancelled else { return }
                let duration = reduceMotion ? 0.6 : Self.revealDurations[i]
                withAnimation(reduceMotion ? .easeOut(duration: duration) : .linear(duration: duration)) { reveal[i] = 1 }
                async let felt: Void = reduceMotion ? () : feel(i, duration: duration)
                try? await Task.sleep(for: .seconds(duration))
                await felt
                guard !Task.isCancelled else { return }
                try? await Task.sleep(for: .seconds(last ? Self.arriveSettle : Self.revealRest))
            } else {
                try? await Task.sleep(for: .seconds(last ? Self.arriveSettle : Self.arriveEvery))
            }
        }
        guard !Task.isCancelled else { return }
        onDone?()
    }

    /// What the hand feels while a widget is drawn: a soft tick as its edge closes, and on the
    /// goals a faint tick for every day checked off, in time with the dots.
    private func feel(_ i: Int, duration: Double) async {
        let closes = Reveal.touchDown + Self.penTimes[i]
        var beats: [(Double, Bool)] = [(closes, true)]
        if Self.pieces[i].kind == .goal {
            let g = Self.goals[0], timing = Self.goalDays
            for (row, days) in [g.me, g.her].enumerated() {
                for (d, on) in days.enumerated() where on {
                    beats.append((closes + timing.base + Double(row * 7 + d) * timing.step + 0.05, false))
                }
            }
        }
        var elapsed = 0.0
        for (t, strong) in beats.sorted(by: { $0.0 < $1.0 }) {
            if t > elapsed { try? await Task.sleep(for: .seconds(t - elapsed)); elapsed = t }
            guard !Task.isCancelled else { return }
            strong ? Haptics.spark() : Haptics.tick()
        }
    }

    /// Once the whole screen is there, the slow turning of contents, forever.
    private func conduct() async {
        guard Self.frozenTurn == nil else { return }
        try? await Task.sleep(for: .seconds(turnAt))
        var n = 0
        while !Task.isCancelled {
            turns[Self.turnOrder[n % Self.turnOrder.count]] += 1
            n += 1
            try? await Task.sleep(for: .seconds(Self.turnEvery))
        }
    }

    // MARK: Contents (real things the app shows; no "özledim", that feature is gone)

    private static let statuses: [(status: String, meta: String, icon: StatusIcon)] = [
        ("Evde", "2 saattir", .home),
        ("Yolda", "eve 12 dk", .onTheWay),
        ("İşte", "9:10'dan beri", .working),
        ("Uyuyor", "23:40'tan beri", .sleeping),
    ]
    private static let notifications = [
        "Ece eve vardı.",
        "Ece'nin şarjı %15'e düştü.",
        "Ece Spor gününü işaretledi.",
        "Ece yola çıktı · eve 12 dk",
    ]
    /// The small one beside the status: a league (Kaan 2026-12-09: the day counts are for the
    /// lock screen; here, who's ahead).
    private static let numbers: [(label: String, value: String, unit: String)] = [
        // not the toilet league here (Kaan 2026-12-09)
        ("Bulaşık ligi", "5 · 3", "Ece önde"),
        ("Ne yesek", "4 · 6", "sen öndesin"),
        ("Bulaşık ligi", "6 · 3", "Ece önde"),
        ("Geç kalma", "2 · 1", "Ece önde"),
    ]
    /// Days until they meet, and how full the ring is.
    private static let countdown: [(days: String, fill: CGFloat)] = [
        ("12", 0.62), ("11", 0.66), ("10", 0.69), ("9", 0.72),
    ]
    /// This week, Monday to today (Friday); the weekend is still ahead.
    private static let goals: [(title: String, me: [Bool], her: [Bool])] = [
        ("Spor günleri", [true, false, true, true, false], [true, true, false, true, true]),
        ("Kitap okuma", [true, true, true, true, true], [false, true, false, true, false]),
        ("Erken kalkmak", [true, false, false, true, false], [true, true, true, false, true]),
    ]
    private static let lockLines: [(symbol: String, text: String)] = [
        ("moon.fill", "Ece uyuyor · alarm 7:30"),
        ("house.fill", "Ece evde · şarj %82"),
        ("car.fill", "Ece yolda · eve 12 dk"),
    ]

    private static func pick<T>(_ list: [T], _ turn: Int) -> T { list[turn % list.count] }

    /// Contents turn with a soft roll; anything that isn't text crossfades.
    private static let turnAnimation = Animation.easeInOut(duration: 0.6)

    @ViewBuilder
    private func piece(_ p: Piece, turn: Int, k: CGFloat, toHeart: CGVector, falloff: CGFloat,
                       presence: Double, reveal: Double, timing: (Double, Double)) -> some View {
        let w = p.w * k
        switch p.kind {
        case .medium:
            let s = Self.pick(Self.statuses, turn)
            Ghost(width: w, height: w * 0.47, radius: w * 0.11, toHeart: toHeart, glint: falloff,
                  presence: presence, reveal: reveal, timing: timing) { r in
                // strictly in reading order: the left column top to bottom, then the picture
                HStack(alignment: .bottom, spacing: w * 0.06) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ece").font(.system(size: 10 * k, weight: .medium))
                            .modifier(Written(t: r.at(0, 0.35)))
                        Spacer(minLength: 0)
                        RollText(s.status).font(Typography.serif(21 * k))
                            .modifier(Written(t: r.at(0.25, 0.45)))
                        RollText(s.meta, delay: 0.1).font(.system(size: 9 * k)).opacity(0.7)
                            .modifier(Written(t: r.at(0.55, 0.35)))
                    }
                    Spacer(minLength: 0)
                    s.icon.view(drawn: r.at(0.8, 0.7))
                        .id(s.icon)
                        .transition(.opacity)
                        .frame(width: w * 0.3, height: w * 0.22)
                        // (no greying: it turned the road icon's pink heart and its glow into a
                        // dirty grey patch; the heart stays pink like the goal tile's dots)
                }
                .animation(Self.turnAnimation, value: turn)
            }
        case .days:
            let n = Self.pick(Self.numbers, turn)
            // a roomier margin than the others: the real small widget breathes (Kaan: text hugged the edge)
            Ghost(width: w, height: w, radius: w * 0.235, toHeart: toHeart, glint: falloff, inset: 0.2,
                  presence: presence, reveal: reveal, timing: timing) { r in
                // the label, the number counting up to the days together, "gün"; nothing erased
                // here (Kaan: only the first version)
                // one fixed size per value, chosen by its final length (it jumped while counting:
                // minimumScaleFactor rescaled the text on every new width)
                let valueFont = Typography.serif((n.value.count >= 6 ? 16.5 : 20) * k)
                VStack(alignment: .leading, spacing: 0) {
                    RollText(n.label).font(.system(size: 9 * k, weight: .medium))
                        .modifier(Written(t: r.at(0, 0.35)))
                    Spacer(minLength: 0)
                    Group {
                        if r.done {
                            RollText(n.value, delay: 0.08)
                        } else {
                            Text(Reveal.counting(n.value, r.counted(0.2, 0.65))).monospacedDigit()
                                .opacity(r.at(0.2, 0.15))
                        }
                    }
                    .font(valueFont)
                    .lineLimit(1).fixedSize()
                    RollText(n.unit, delay: 0.16).font(.system(size: 8.5 * k)).opacity(0.7)
                        .modifier(Written(t: r.at(0.6, 0.3)))
                }
            }
        case .goal:
            let g = Self.pick(Self.goals, turn)
            // taller since the day letters came (Kaan: the days sat too close to the title)
            Ghost(width: w, height: 122 * k, radius: 20.5 * k, toHeart: toHeart, glint: falloff,
                  presence: presence, reveal: reveal, timing: timing) { r in
                // in reading order: the title, "bu hafta", then each row left to right, the
                // days checked off one by one and its count running up with them
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline) {
                        // one line, always ("Erken kalkmak" broke "bu hafta" in two, Kaan)
                        RollText(g.title).font(Typography.serif(14 * k))
                            .lineLimit(1).minimumScaleFactor(0.85)
                            .modifier(Written(t: r.at(0, 0.4)))
                        Spacer(minLength: 6 * k)
                        Text("bu hafta").font(.system(size: 8 * k)).opacity(0.6)
                            .fixedSize()
                            .modifier(Written(t: r.at(0.3, 0.3)))
                    }
                    Spacer(minLength: 0)
                    VStack(spacing: 7 * k) {
                        dayLetters(k: k, reveal: r)
                            .padding(.bottom, -3 * k)
                        weekRow("Sen", g.me, k: k, row: 0, reveal: r)
                        weekRow("Ece", g.her, k: k, row: 1, reveal: r)
                    }
                }
                .animation(Self.turnAnimation, value: turn)
            }
        case .notification:
            Ghost(width: w, height: w * 0.25, radius: w * 0.09, toHeart: toHeart, glint: falloff,
                  presence: presence, reveal: reveal, timing: timing) { r in
                HStack(spacing: 8 * k) {
                    // the app's icon: the heart
                    RoundedRectangle(cornerRadius: 5 * k, style: .continuous)
                        .strokeBorder(Palette.ink, lineWidth: 0.8)
                        .frame(width: 20 * k, height: 20 * k)
                        .overlay(Image(systemName: "heart").font(.system(size: 8.5 * k, weight: .medium)))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("seni").font(.system(size: 9.5 * k, weight: .semibold))
                        RollText(Self.pick(Self.notifications, turn)).font(.system(size: 9.5 * k))
                    }
                    Spacer(minLength: 0)
                    Text("şimdi").font(.system(size: 8.5 * k)).opacity(0.7)
                }
            }
        case .ring:
            // a lock-screen circle, labelled so it says what it counts: days until they meet
            // its entrance: the pen draws the circle from the top, the gauge then runs up to
            // the count, and the number is written in. The circle is inset so its stroke stays
            // inside its frame (it was clipped on the right).
            let d = Self.pick(Self.countdown, turn)
            let line = 3 * k
            let ring = Circle().inset(by: line / 2)
            Drawn(reveal: reveal, timing: timing) { r in
            VStack(spacing: 5 * k) {
                ZStack {
                    // the track, from the left like the boxes: two arcs part and meet at the right
                    ring.trim(from: 0.5 - 0.5 * r.draw, to: 0.5 + 0.5 * r.draw)
                        .stroke(Palette.ink.opacity(0.4), style: StrokeStyle(lineWidth: line, lineCap: .round))
                        .opacity(r.draw > 0.001 ? 1 : 0)
                    ring.trim(from: 0, to: d.fill * r.counted(0, 0.7))
                        .stroke(Palette.ink, style: StrokeStyle(lineWidth: line, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .opacity(r.counted(0, 0.7) > 0.001 ? 1 : 0)
                    VStack(spacing: -1) {
                        Group {
                            if r.p < 1 {
                                // counts with the gauge
                                Text(Reveal.counting(d.days, r.counted(0, 0.7))).monospacedDigit()
                                    .opacity(r.at(0, 0.15))
                            } else {
                                RollText(d.days)
                            }
                        }
                        .font(Typography.serif(17 * k))
                        Text("gün").font(.system(size: 7.5 * k))
                            .modifier(Written(t: r.at(0.4, 0.3)))
                    }
                }
                .frame(width: w, height: w)
                .overlay {
                    if r.nib > 0 {
                        let rad = w / 2 - line / 2
                        ForEach([1.0, -1.0], id: \.self) { dir in
                            let a = (180 + dir * 180 * r.draw) * .pi / 180
                            Nib().position(x: w / 2 + rad * cos(a), y: w / 2 + rad * sin(a)).opacity(r.nib)
                        }
                    }
                }
                Text("Kavuşmaya").font(.system(size: 9 * k, weight: .medium))
                    .fixedSize()
                    .modifier(Written(t: r.at(0.5, 0.3)))
            }
            }
            .foregroundStyle(Palette.ink)
            .opacity(presence)
            .animation(Self.turnAnimation, value: turn)
        case .inline:
            // a lock-screen line above the clock
            let l = Self.pick(Self.lockLines, turn)
            HStack(spacing: 5 * k) {
                Image(systemName: l.symbol).font(.system(size: 10 * k))
                    .id(l.symbol)
                    .transition(.opacity)
                RollText(l.text).font(.system(size: 11 * k, weight: .medium))
                Spacer(minLength: 0)
            }
            .foregroundStyle(Palette.ink)
            .frame(width: w)
            .animation(Self.turnAnimation, value: turn)
        }
    }

    /// One person's week, like the real goal tile: name, five days so far + the weekend ahead, count.
    /// Done days are lit pink, the way the real tile lights them (the one place the wall borrows
    /// the sign's color besides the edges, so the feature reads).
    /// The days' first letters over the dots, like the real tile (Kaan); today (Friday) a little
    /// stronger. Written in after "bu hafta", before the rows.
    private func dayLetters(k: CGFloat, reveal r: Reveal) -> some View {
        HStack(spacing: 7 * k) {
            Color.clear.frame(width: 22 * k, height: 1)
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { d in
                    Text(verbatim: ["P", "S", "Ç", "P", "C", "C", "P"][d])
                        .font(.system(size: 7 * k, weight: d == 4 ? .bold : .medium))
                        .foregroundStyle(Palette.ink.opacity(d == 4 ? 0.8 : 0.4))
                        .frame(maxWidth: .infinity)
                }
            }
            .modifier(Written(t: r.at(0.5, 0.4)))
            Color.clear.frame(width: 12 * k, height: 1)
        }
    }

    private func weekRow(_ name: String, _ days: [Bool], k: CGFloat, row: Int, reveal r: Reveal) -> some View {
        let checked = days.filter { $0 }.count
        let drawing = !r.done
        let timing = Self.goalDays
        // seconds into the entrance when day d is checked
        let beat = { (d: Int) in r.closes + timing.base + Double(row * 7 + d) * timing.step }
        return HStack(spacing: 7 * k) {
            Text(name).font(.system(size: 9.5 * k, weight: .medium))
                .frame(width: 22 * k, alignment: .leading)
                .modifier(Written(t: drawing ? Reveal.sine(Reveal.seg(r.t, beat(0) - 0.35, beat(0))) : 1))
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { d in
                    let on = d < days.count && days[d]
                    let future = d >= days.count
                    // each day pops in on its beat; a checked one lands with a little bloom
                    let pop = Reveal.seg(r.t, beat(d), beat(d) + 0.2)
                    let bloom = on ? Reveal.bump(r.t, at: beat(d) + 0.13, width: 0.1) : 0
                    Circle()
                        .fill(tint.mark.color.opacity(on ? 1 : 0))
                        .overlay(Circle().strokeBorder(Palette.ink.opacity(on ? 0 : (future ? 0.25 : 0.55)), lineWidth: 0.8))
                        .shadow(color: tint.glow.color.opacity(on ? 0.6 + 0.4 * bloom : 0), radius: 3 * k + 5 * k * bloom)
                        .frame(width: future ? 4.5 * k : 9 * k, height: future ? 4.5 * k : 9 * k)
                        .scaleEffect(drawing ? 0.35 + 0.65 * Reveal.outBack(pop) : 1)
                        .opacity(drawing ? min(1, pop * 2.5) : 1)
                        .frame(maxWidth: .infinity)
                }
            }
            Group {
                if drawing {
                    // counts up as the days are checked
                    let n = (0..<days.count).filter { days[$0] && r.t >= beat($0) + 0.1 }.count
                    Text("\(n)").monospacedDigit()
                        .opacity(Reveal.seg(r.t, beat(0), beat(0) + 0.15))
                } else {
                    RollText("\(checked)", delay: Double(row) * 0.12)
                }
            }
                .font(Typography.serif(15 * k))
                .frame(width: 12 * k, alignment: .trailing)
        }
    }
}

/// An old neon sign warming up, letter by letter: each letter comes up softly a little after the
/// one before, some catch their breath once, one tired letter flutters last. Deterministic.
enum Crackle {
    /// By now every letter holds.
    static let settled = 1.3
    /// The tired letter (0-based).
    private static let bad = 5

    private static func noise(_ a: Int, _ b: Int) -> Double {
        var x = UInt64(truncatingIfNeeded: a &* 73856093 ^ b &* 19349663 ^ 0x5bd1e995)
        x ^= x >> 13; x &*= 0x5bd1e9955bd1e995; x ^= x >> 15
        return Double(x % 10_000) / 10_000
    }

    private static func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
        let t = min(max((x - a) / (b - a), 0), 1)
        return t * t * (3 - 2 * t)
    }

    /// A soft dip in the light: 0 far from `at`, 1 at it.
    private static func dip(_ t: Double, at: Double, width: Double) -> Double {
        let x = (t - at) / width
        return exp(-x * x)
    }

    /// How lit letter `i` of `n` is at `t` seconds after the switch-on (0…1).
    /// Elegant version (Kaan: calmer, smoother): no hard steps. Each letter comes up softly, a
    /// little after the one before it; some catch their breath once on the way (a soft dip);
    /// the tired letter gives one last small flutter after the rest. All curves, no cuts.
    static func light(_ i: Int, of n: Int, at t: Double, tired: Bool = true) -> Double {
        guard t >= 0 else { return 0 }
        if t >= settled { return 1 }
        // plain (Kaan 2026-12-09: "Sevgilin," and "hep" just write on, letter by letter, at
        // the same pace; the flicker is "ekranında"'s own)
        if !tired { return smooth(0.05 + Double(i) * 0.07, 0.05 + Double(i) * 0.07 + 0.32, t) }
        let onAt = 0.05 + Double(i) * 0.07 + noise(i, 1) * 0.12
        var v = smooth(onAt, onAt + 0.32, t)
        // a breath on the way up, for some letters
        if noise(i, 2) > 0.45 {
            v *= 1 - 0.55 * dip(t, at: onAt + 0.14 + noise(i, 3) * 0.08, width: 0.045)
        }
        // the tired letter's last flutter
        if tired, i == bad {
            v *= 1 - 0.6 * dip(t, at: 0.98, width: 0.05) - 0.3 * dip(t, at: 1.1, width: 0.035)
        }
        return max(0, v)
    }
}

/// Draws a word with `Crackle` light per letter (iOS 18+); on iOS 17 the whole word follows
/// the mean light.
private struct CrackleText: ViewModifier {
    let t: Double
    /// Set to skip the crackle (coming back, Reduce Motion): just this light.
    let fixed: Double?
    let letters: Int
    /// The neon's flicker: breaths on the way up and one tired letter ("ekranında" only);
    /// off, the letters just come up one after another.
    var tired = true

    func body(content: Content) -> some View {
        if let fixed {
            content.opacity(fixed)
        } else if #available(iOS 18, macOS 15, *) {
            content.textRenderer(CrackleRenderer(t: t, tired: tired))
        } else {
            let mean = (0..<max(letters, 1)).map { Crackle.light($0, of: letters, at: t, tired: tired) }.reduce(0, +) / Double(max(letters, 1))
            content.opacity(mean)
        }
    }
}

@available(iOS 18, macOS 15, *)
private struct CrackleRenderer: TextRenderer {
    let t: Double
    let tired: Bool
    func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
        var i = 0
        let n = layout.flatMap { $0 }.reduce(0) { $0 + $1.count }
        for line in layout {
            for run in line {
                for glyph in run {
                    var c = ctx
                    c.opacity = Crackle.light(i, of: n, at: t, tired: tired)
                    c.draw(glyph)
                    i += 1
                }
            }
        }
    }
}

/// A widget on the phone switching on, in the sign's language (Kaan 2026-12-09: no writing;
/// "an entrance that fits right here"): out of the dark it comes up most of the way, catches
/// once the way a neon tube does (a soft dip, not a flicker), and comes on fully, settling from
/// a hair small; a breath of the sign's pink round it as it catches, cooling as it settles.
/// One at a time, in order (see `WallCollage.revealOrder`).
private struct SwitchOn: ViewModifier, Animatable {
    var p: Double
    var animatableData: Double { get { p } set { p = newValue } }
    @Environment(\.neonTint) private var tint

    private static func s(_ a: Double, _ b: Double, _ x: Double) -> Double {
        let t = min(max((x - a) / (b - a), 0), 1)
        return t * t * (3 - 2 * t)
    }

    private static func bump(_ x: Double, at: Double, width: Double) -> Double {
        let d = (x - at) / width
        return exp(-d * d)
    }

    func body(content: Content) -> some View {
        let light = p >= 1 ? 1 : max(0, min(1, 0.7 * Self.s(0, 0.22, p)
                                                - 0.38 * Self.bump(p, at: 0.3, width: 0.05)
                                                + 0.3 * Self.s(0.34, 0.72, p)))
        let glow = p >= 1 ? 0 : Self.s(0.05, 0.3, p) * (1 - Self.s(0.42, 1, p))
        content
            .shadow(color: tint.glow.color.opacity(0.55 * glow), radius: 16)
            .scaleEffect(0.965 + 0.035 * Self.s(0, 0.75, p))
            .opacity(light)
    }
}

/// A widget being drawn (see `WallCollage.revealOrder`), on one 0…1 timeline, with the same
/// pen that wrote the heart:
///  - `draw`: a soft nib draws the edge in one stroke from the top left corner, clockwise,
///    speeding up and slowing down like a hand (sine in-out);
///  - `edge`, `glass`: as the stroke closes, the pen's line becomes the settled edge (its pink
///    side toward the heart) and the glass fills in behind it;
///  - `write`: the contents are written in reading order, top left to bottom right, under a
///    soft-edged front, as the pen would.
struct Reveal {
    let p: Double
    /// The whole entrance and the pen's time round the edge, in seconds.
    let duration: Double
    let pen: Double
    init(_ p: Double, duration: Double = 1, pen: Double = 0.6) {
        self.p = p; self.duration = duration; self.pen = pen
    }

    static func seg(_ x: Double, _ a: Double, _ b: Double) -> Double { min(max((x - a) / (b - a), 0), 1) }
    static func sine(_ t: Double) -> Double { (1 - cos(.pi * t)) / 2 }
    static func outCubic(_ t: Double) -> Double { 1 - pow(1 - t, 3) }
    static func outBack(_ t: Double) -> Double { let c = 1.7, q = t - 1; return 1 + (c + 1) * q * q * q + c * q * q }
    static func bump(_ x: Double, at: Double, width: Double) -> Double { let d = (x - at) / width; return exp(-d * d) }

    /// Seconds into the entrance.
    var t: Double { p * duration }
    var done: Bool { p >= 1 }
    /// The pen touches down (its nib blooms where it will start), draws, and lifts.
    static let touchDown = 0.15
    /// When the edge closes (a soft tick, a breath of light along it).
    var closes: Double { Self.touchDown + pen }

    var draw: Double { Self.sine(Self.seg(t, Self.touchDown, closes)) }
    var nib: Double { p <= 0 || p >= 1 ? 0 : min(Self.seg(t, 0, 0.1), 1 - Self.seg(t, closes - 0.04, closes + 0.14)) }
    var edge: Double { Self.sine(Self.seg(t, closes - 0.05, closes + 0.45)) }
    var glass: Double { Self.sine(Self.seg(t, closes - 0.08, closes + 0.55)) }
    /// The edge breathing once as it closes.
    var breath: Double { Self.bump(t, at: closes + 0.05, width: 0.12) }
    /// Something written in (or erased) over `length` seconds, from `at` seconds after the edge closes.
    func at(_ a: Double, _ length: Double) -> Double { done ? 1 : Self.sine(Self.seg(t, closes + a, closes + a + length)) }
    /// A number counting, the same way.
    func counted(_ a: Double, _ length: Double) -> Double { done ? 1 : Self.outCubic(Self.seg(t, closes + a, closes + a + length)) }

    /// Goals: when day `day` of row `row` is checked, seconds after the edge closes (a steady beat).
    static func dot(row: Int, day: Int) -> Double { 0.6 + Double(row * 7 + day) * 0.07 }

    /// `value` counted `t` of the way up from 0, keeping its look ("1.240" stays dotted).
    static func counting(_ value: String, _ t: Double) -> String {
        let digits = value.filter(\.isNumber)
        guard let target = Int(digits) else { return value }
        let n = Int((Double(target) * t).rounded())
        guard value.contains(".") else { return "\(n)" }
        var out = "", chars = Array(String(n))
        while chars.count > 3 { out = "." + String(chars.suffix(3)) + out; chars.removeLast(3) }
        return String(chars) + out
    }

    /// The parts of [from, to] on a closed path (shares may run past 1).
    static func spans(_ from: Double, _ to: Double) -> [(Double, Double)] {
        guard to > from else { return [] }
        if to - from >= 1 { return [(0, 1)] }
        let a = from - floor(from), b = a + (to - from)
        return b <= 1 ? [(a, b)] : [(a, 1), (0, b - 1)]
    }

    /// Where the top left corner's end is on a rounded rectangle's path (SwiftUI starts it at
    /// the middle of the right edge and runs clockwise: right, bottom, left, top).
    static func topLeft(width w: CGFloat, height h: CGFloat, radius r: CGFloat) -> Double {
        // corners as quarter circles: close enough for where a pen sets down
        let arc = .pi / 2 * r
        let straightW = w - 2 * r, straightH = h - 2 * r
        let perimeter = 2 * (straightW + straightH) + 4 * arc
        let before = straightH / 2 + arc + straightW + arc + straightH + arc
        return Double(before / perimeter)
    }
}

/// Hands its contents the entrance at every frame of its animation.
struct Drawn<Content: View>: View, Animatable {
    var reveal: Double
    var timing: (Double, Double) = (1, 0.6)
    @ViewBuilder let content: (Reveal) -> Content
    var animatableData: Double {
        get { reveal }
        set { reveal = newValue }
    }
    var body: some View { content(Reveal(reveal, duration: timing.0, pen: timing.1)) }
}

/// Contents written in reading order under a soft-edged front (top left → bottom right).
struct Written: ViewModifier {
    let t: Double

    func body(content: Content) -> some View {
        if t >= 1 {
            content
        } else {
            let feather = 0.35
            let f = -feather + (1 + feather) * t
            content.mask(
                LinearGradient(stops: [.init(color: .white, location: 0), .init(color: .clear, location: 1)],
                               startPoint: UnitPoint(x: f - feather, y: (f - feather) * 0.35),
                               endPoint: UnitPoint(x: f, y: f * 0.35))
                    // a mask a little larger than the view, so nothing on its edge is clipped
                    .padding(-4)
            )
        }
    }
}

/// The pen's tip: a small point of warm light, the sign's pink faintly around it.
struct Nib: View {
    @Environment(\.neonTint) private var tint
    var body: some View {
        ZStack {
            Circle().fill(tint.glow.color.opacity(0.35)).frame(width: 16, height: 16).blur(radius: 6)
            Circle().fill(tint.mark.color.opacity(0.7)).frame(width: 6, height: 6).blur(radius: 2)
            Circle().fill(Color.white.opacity(0.95)).frame(width: 2.6, height: 2.6)
        }
        .allowsHitTesting(false)
    }
}

/// The edge as the pen draws it, in reading order (Kaan): two nibs set down at the middle of the
/// left edge and part, one over the top, one along the bottom, and meet at the right. `path`
/// must start at the middle of the right edge and run clockwise (as SwiftUI's rounded rectangle
/// and circle do), so the left middle is at 0.5.
struct PenLine: View {
    @Environment(\.neonTint) private var tint
    let path: Path
    let drawn: Double
    let nib: Double
    let fade: Double

    var body: some View {
        let half = 0.5 * drawn
        let tail = min(half, 0.09)
        ZStack {
            path.trimmedPath(from: 0.5 - half, to: 0.5 + half)
                .stroke(Palette.ink.opacity(0.8), style: StrokeStyle(lineWidth: 1, lineCap: .round))
                .opacity(fade)
            // the fresh ink still warm behind each nib: pink light cooling along the tail
            ForEach(0..<3, id: \.self) { step in
                let len = tail * [1.0, 0.55, 0.22][step]
                let style = StrokeStyle(lineWidth: [1.6, 2.2, 2.6][step], lineCap: .round)
                let color = tint.glow.color.opacity([0.25, 0.4, 0.6][step])
                Group {
                    path.trimmedPath(from: 0.5 + half - len, to: 0.5 + half).stroke(color, style: style)
                    path.trimmedPath(from: 0.5 - half, to: 0.5 - half + len).stroke(color, style: style)
                }
                .blur(radius: [1.5, 2, 2.5][step])
            }
            .opacity(nib)
            if nib > 0 {
                ForEach([0.5 + half, 0.5 - half], id: \.self) { at in
                    let tip = path.trimmedPath(from: max(0, at - 0.002), to: min(1, max(at, 0.002))).boundingRect
                    Nib().position(x: tip.midX, y: tip.midY).opacity(nib)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// A piece of a phone drawn in one hairline, its content in ink; the edge facing the heart
/// catches the neon's pink.
private struct Ghost<Content: View>: View, Animatable {
    let width: CGFloat
    let height: CGFloat
    let radius: CGFloat
    let toHeart: CGVector
    let glint: CGFloat
    /// Inner margin as a share of the shorter side.
    var inset: CGFloat = 0.14
    /// How visible it is once on: the sign's light reaching it (see `WallCollage.presence`).
    var presence: Double = 1
    /// Its entrance, 0 (dark) … 1 (on); see `Reveal`.
    var reveal: Double = 1
    /// The whole entrance and the pen's time round the edge, in seconds (see `Reveal`).
    var timing: (Double, Double) = (1, 0.6)
    /// Its contents, given the entrance at this frame (so they can be written in step).
    @ViewBuilder let content: (Reveal) -> Content

    var animatableData: Double {
        get { reveal }
        set { reveal = newValue }
    }
    @Environment(\.neonTint) private var tint

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let len = max(hypot(toHeart.dx, toHeart.dy), 1)
        let ux = toHeart.dx / len, uy = toHeart.dy / len
        // gradient across the piece, pink on the side nearest the heart
        let lit = UnitPoint(x: 0.5 + ux * 0.5, y: 0.5 + uy * 0.5)
        let dark = UnitPoint(x: 0.5 - ux * 0.5, y: 0.5 - uy * 0.5)
        let r = Reveal(reveal, duration: timing.0, pen: timing.1)
        content(r)
            .foregroundStyle(Palette.ink)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(min(width, height) * inset)
            .frame(width: width, height: height)
            // glass, not a hollow outline: a little denser at the top, where the light falls
            .background(shape.fill(LinearGradient(colors: [Palette.ink.opacity(0.06), Palette.ink.opacity(0.025)],
                                                  startPoint: .top, endPoint: .bottom)))
            .overlay(
                shape.strokeBorder(
                    LinearGradient(stops: [
                        .init(color: tint.mark.color, location: 0),
                        .init(color: tint.glow.color.opacity(0.55 + 0.45 * glint), location: 0.2),
                        .init(color: Palette.ink.opacity(0.45), location: 0.5),
                        .init(color: Palette.ink.opacity(0.3), location: 1),
                    ], startPoint: lit, endPoint: dark),
                    lineWidth: 1)
            )
            // a hairline of light along the top edge of the glass
            .overlay(
                shape.inset(by: 0.5).stroke(
                    LinearGradient(stops: [.init(color: Palette.ink.opacity(0.14), location: 0),
                                           .init(color: .clear, location: 0.35)],
                                   startPoint: .top, endPoint: .bottom),
                    lineWidth: 0.6)
            )
            .opacity(presence)
    }
}

private extension View {
    /// Hidden (keeping its place) until `ready`, then shown with `entrance` (which starts on
    /// appearing, so it starts then).
    @ViewBuilder
    func later<V: View>(_ ready: Bool, _ entrance: (Self) -> V) -> some View {
        if ready { entrance(self) } else { self.hidden() }
    }
}
