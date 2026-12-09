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
struct WelcomeStep: View {
    let model: OnboardingModel
    @Environment(\.neonTint) private var tint
    @State private var isOpening: Bool
    @State private var isSignInPending = false
    @State private var isReturningPending = false
    /// The tube's light on the wall (0…1); comes up as the pen finishes.
    @State private var wallGlow: Double = 0
    /// The room is dark until the sign switches on.
    @State private var isRoomLit = false

    init(model: OnboardingModel) {
        self.model = model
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
        static var widgets: Double { dock + dockDuration - 0.7 }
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
        static var bottom: Double { subtitle + 0.55 }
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

    /// The seni icon's place on the home screen, relative to the sign's center (first column,
    /// second row, under the top widgets), its size, and how much of it the heart fills (as in
    /// the real app icon).
    static var iconSize: CGFloat { 57 * (isCompact ? 0.8 : 1) }
    static var iconAt: CGVector { CGVector(dx: -123 * (isCompact ? 0.8 : 1), dy: 98 * (isCompact ? 0.8 : 1)) }
    /// The sign's scale at the icon: the heart (30% of the mark's width) fills 56% of the icon.
    private static var iconScale: CGFloat { iconSize * 0.56 / (0.302 * markWidth) }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var cameraScale: CGFloat { reduceMotion ? 1 : 1 + WallCollage.zoom * CGFloat(1 - camera) }

    /// The title arrives a touch slower and softer than everything else: the title card.
    private var titleEntrance: Entrance { Entrance(duration: 1.25, distance: 12, blur: 9, stagger: 0) }

    private var wordsEntrance: Entrance { Entrance(duration: 1.0, distance: 10, blur: 4, stagger: 0.09) }

    var body: some View {
        StepScaffold(model: model, showsWordmark: false, wordmarkLightsAt: nil, // the phone's status bar sits there now
                     wordmarkDelay: isOpening ? Opening.wordmark : 0,
                     bottomDelay: isOpening ? Opening.bottom : 0.2, bottomEntrance: wordsEntrance) {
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
                                        appearAt: isOpening ? Opening.widgets : nil, turnAt: turnsAt)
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
            TextAction("Davet kodum ya da hesabım var") { isReturningPending = true }
        } action: {
            GoButton(action: model.goNext)
        }
        .onAppear { model.openingPlayed = true }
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
                Text("Sevgilin,")
                    .displayStyle(Self.isCompact ? 38 : 46)
                    .rise(0, base: isOpening ? Opening.title : 0.15, titleEntrance)
                // fixed again (Kaan 2026-12-08: the turning word is gone, "ekranında" it is);
                // the word itself carries the sign's light, faintly (see `litWord`)
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(verbatim: "hep ")
                    litWord("ekranında")
                }
                    .font(Typography.serifRegular(Self.isCompact ? 38 : 46))
                    .tracking(-0.9)
                    .foregroundStyle(Palette.ink.opacity(0.9))
                    .rise(0, base: isOpening ? Opening.titleEnd : 0.2, titleEntrance)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityElement(children: .combine)
            Text("Evde mi, yolda mı, uyudu mu.\nKaçıncı gününüz, kavuşmaya kaç gün var.\nAranızdaki her küçük şey, bir bakışta.")
                .font(Typography.body)
                .foregroundStyle(Palette.mute)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .rise(0, base: isOpening ? Opening.subtitle : 0.25, wordsEntrance)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
        .task {
            guard isOpening, wordOnAt == nil else { return }
            try? await Task.sleep(for: .seconds(Opening.wordOn))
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
                    camera: camera, dock: dock)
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
    private static let revealOrder = [0, 1, 3, 2]
    /// One at a time (Kaan): the next starts only once the last has settled, after a hair of rest.
    /// v4 (Kaan: "too quick, careless"): a rhythm instead of one speed. The first is drawn
    /// slowest (it teaches the eye what is happening), the two small ones quicker, the goals
    /// last and longest: their days are checked off one by one, the finale.
    /// Per piece index (medium, days, goal, ring), in seconds.
    ///
    /// v5 (Kaan): contents strictly in reading order (the house came between "Evde" and "2 saattir",
    /// the eye went right and back), and the first two show what they can do once drawn: the
    /// status is written "Evde", softly erased and rewritten "İşte"; the number counts up to the
    /// days together, then is erased and becomes the distance. Timings in seconds (see `Reveal`).
    /// Per piece index (medium, days, goal, ring): the pen's time round the edge, and the whole.
    static let penTimes: [Double] = [0.8, 0.6, 0.95, 0.65]
    static let revealDurations: [Double] = [5.9, 4.8, 7.75, 1.9]
    /// What each shows once drawn (its contents index): the status ends on "İşte", the number on
    /// km, the goals on "Kitap okuma".
    private static let revealEndsOn = [2, 1, 1, 0]
    /// v6 (Kaan: a real eraser, sweet and elegant): each erase is a pass of a small pink pencil
    /// eraser rubbing along the line (see `Erased`). Per piece index: (start s after the edge
    /// closes, length s), in reading order.
    static let erasePasses: [[(Double, Double)]] = [
        [(2.1, 0.55), (2.6, 0.45), (2.95, 0.5)],     // Evde, 2 saattir, the house
        [(1.55, 0.45), (1.95, 0.5), (2.4, 0.35)],    // Birlikte, 412, gün
        [(2.9, 0.5), (3.4, 0.45), (3.85, 0.45)],     // the title, your week, hers
        [],
    ]
    /// Goals: the first week's first day and the beat between days, then the second's (Kaan:
    /// they went by too fast).
    static let goalDays: [(base: Double, step: Double)] = [(0.7, 0.13), (4.85, 0.11)]
    /// The pen lifts from one and goes to the next.
    static let revealRest = 0.18
    static var revealTotal: Double {
        revealOrder.map { revealDurations[$0] }.reduce(0, +) + revealRest * Double(revealOrder.count - 1)
    }
    /// Which piece turns next: spread around the heart, never two neighbours in a row.
    private static let turnOrder = [1, 2, 0, 3]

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
        // row 1, clear of the island (Kaan: it touched the notch)
        Piece(kind: .medium, x: -58, y: -128, w: 186, r: 0, depth: 0.3),
        Piece(kind: .days, x: 109, y: -128, w: 84, r: 0, depth: 0.2),
        // row 2; sharp, a little brighter: goals have to read at a glance (Kaan)
        Piece(kind: .goal, x: -61, y: -10, w: 180, r: 0, depth: 0.1, lift: 1.2),
        Piece(kind: .ring, x: 109, y: -16, w: 58, r: 0, depth: 0.15),
        // row 3 is the seni icon, under the widgets (Kaan; WelcomeStep.iconAt)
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

    init(light: Double, compact: Bool, appearAt: Double?, turnAt: Double) {
        self.light = light; self.compact = compact; self.appearAt = appearAt; self.turnAt = turnAt
        _reveal = State(initialValue: Array(repeating: appearAt == nil ? 1 : 0, count: Self.pieces.count))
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
                      reveal: reduceMotion ? 1 : reveal[i],
                      timing: (Self.revealDurations[i], Self.penTimes[i]))
                    .rotationEffect(.degrees(p.r))
                    .blur(radius: p.depth > 0.7 ? 1.6 * p.depth : 0)
                    // Reduce Motion: no light running round, a plain fade
                    .opacity(reduceMotion ? reveal[i] * light : light)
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
        for i in Self.revealOrder {
            guard !Task.isCancelled else { return }
            let duration = Self.revealDurations[i]
            if Self.frozenTurn == nil, !reduceMotion {
                var quiet = Transaction()
                quiet.disablesAnimations = true
                withTransaction(quiet) { turns[i] = Self.revealEndsOn[i] }
            }
            withAnimation(reduceMotion ? .easeOut(duration: 0.7) : .linear(duration: duration)) {
                reveal[i] = 1
            }
            if !reduceMotion { Task { await feel(i, duration: duration) } }
            try? await Task.sleep(for: .seconds(duration + Self.revealRest))
        }
    }

    /// What the hand feels while a widget is drawn: a soft tick as its edge closes, and on the
    /// goals a faint tick for every day checked off, in time with the dots.
    private func feel(_ i: Int, duration: Double) async {
        let closes = Reveal.touchDown + Self.penTimes[i]
        var beats: [(Double, Bool)] = [(closes, true)]
        if Self.pieces[i].kind == .goal {
            for (pass, g) in [Self.goals[0], Self.goals[1]].enumerated() {
                let timing = Self.goalDays[pass]
                for (row, days) in [g.me, g.her].enumerated() {
                    for (d, on) in days.enumerated() where on {
                        beats.append((closes + timing.base + Double(row * 7 + d) * timing.step + 0.05, false))
                    }
                }
            }
        }
        // the eraser rubbing: three faint ticks a pass
        for (a, len) in Self.erasePasses[i] {
            for k in 0..<3 { beats.append((closes + a + len * (0.2 + 0.3 * Double(k)), false)) }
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
    private static let numbers: [(label: String, value: String, unit: String)] = [
        ("Birlikte", "412", "gün"),
        ("Aranızda", "1.240", "km"),
        ("Birlikte", "413", "gün"),
        ("Ece bugün", "8.412", "adım"),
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
            let first = Self.statuses[0], then = Self.statuses[2]
            Ghost(width: w, height: w * 0.47, radius: w * 0.11, toHeart: toHeart, glint: falloff,
                  presence: presence, reveal: reveal, timing: timing) { r in
                // strictly in reading order: the left column top to bottom, then the picture.
                // Then the trick: "Evde" is erased the way it was written and "İşte" written in.
                let statusFont = Typography.serif(21 * k), metaFont = Font.system(size: 9 * k)
                HStack(alignment: .bottom, spacing: w * 0.06) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ece").font(.system(size: 10 * k, weight: .medium))
                            .modifier(Written(t: r.at(0, 0.35)))
                        Spacer(minLength: 0)
                        if r.done {
                            RollText(s.status).font(statusFont)
                            RollText(s.meta, delay: 0.1).font(metaFont).opacity(0.7)
                        } else {
                            ZStack(alignment: .leading) {
                                Text(first.status).modifier(Written(t: r.at(0.25, 0.5))).modifier(Erased(t: r.pass(0, 0)))
                                Text(then.status).modifier(Written(t: r.at(3.5, 0.5)))
                            }
                            .font(statusFont)
                            ZStack(alignment: .leading) {
                                Text(first.meta).modifier(Written(t: r.at(0.6, 0.4))).modifier(Erased(t: r.pass(0, 1)))
                                Text(then.meta).modifier(Written(t: r.at(3.85, 0.45)))
                            }
                            .font(metaFont).opacity(0.7)
                        }
                    }
                    Spacer(minLength: 0)
                    Group {
                        if r.done {
                            s.icon.view
                                .id(s.icon)
                                .transition(.opacity)
                        } else {
                            ZStack {
                                first.icon.view(drawn: r.at(0.9, 0.9)).modifier(Erased(t: r.pass(0, 2)))
                                then.icon.view(drawn: r.at(4.1, 0.7)).modifier(Written(t: r.at(4.1, 0.7)))
                            }
                        }
                    }
                    .frame(width: w * 0.3, height: w * 0.22)
                    // (no greying: it turned the road icon's pink heart and its glow into a
                    // dirty grey patch; the heart stays pink like the goal tile's dots)
                }
                .animation(Self.turnAnimation, value: turn)
            }
        case .days:
            let n = Self.pick(Self.numbers, turn)
            let first = Self.numbers[0], then = Self.numbers[1]
            // a roomier margin than the others: the real small widget breathes (Kaan: text hugged the edge)
            Ghost(width: w, height: w, radius: w * 0.235, toHeart: toHeart, glint: falloff, inset: 0.2,
                  presence: presence, reveal: reveal, timing: timing) { r in
                // the label, the number counting up to the days together, "gün"; then all three
                // erased in reading order and the distance written and counted the same way
                let labelFont = Font.system(size: 9 * k, weight: .medium)
                let unitFont = Font.system(size: 8.5 * k)
                VStack(alignment: .leading, spacing: 0) {
                    if r.done {
                        RollText(n.label).font(labelFont)
                    } else {
                        ZStack(alignment: .leading) {
                            Text(first.label).modifier(Written(t: r.at(0, 0.35))).modifier(Erased(t: r.pass(1, 0)))
                            Text(then.label).modifier(Written(t: r.at(2.85, 0.4)))
                        }
                        .font(labelFont)
                    }
                    Spacer(minLength: 0)
                    // 4-digit values ("1.240", "8.412") must keep air to the right edge
                    // one fixed size per value, chosen by its final length (Kaan: it jumped while
                    // counting: minimumScaleFactor rescaled the text on every new width)
                    let valueFont = { (v: String) in Typography.serif((v.count >= 5 ? 16.5 : 20) * k) }
                    Group {
                        if r.done {
                            RollText(n.value, delay: 0.08).font(valueFont(n.value))
                        } else {
                            ZStack(alignment: .leading) {
                                Text(Reveal.counting(first.value, r.counted(0.25, 0.8))).monospacedDigit()
                                    .font(valueFont(first.value))
                                    .opacity(r.at(0.25, 0.15))
                                    .modifier(Erased(t: r.pass(1, 1)))
                                Text(Reveal.counting(then.value, r.counted(3.1, 0.8))).monospacedDigit()
                                    .font(valueFont(then.value))
                                    .opacity(r.at(3.1, 0.15))
                            }
                        }
                    }
                    .lineLimit(1).fixedSize()
                    Group {
                        if r.done {
                            RollText(n.unit, delay: 0.16)
                        } else {
                            ZStack(alignment: .leading) {
                                Text(first.unit).modifier(Written(t: r.at(0.75, 0.3))).modifier(Erased(t: r.pass(1, 2)))
                                Text(then.unit).modifier(Written(t: r.at(3.6, 0.3)))
                            }
                        }
                    }
                    .font(unitFont).opacity(0.7)
                }
            }
        case .goal:
            let g = Self.pick(Self.goals, turn)
            let first = Self.goals[0], then = Self.goals[1]
            Ghost(width: w, height: w * 0.6, radius: w * 0.12, toHeart: toHeart, glint: falloff,
                  presence: presence, reveal: reveal, timing: timing) { r in
                // in reading order: the title, "bu hafta", then each row left to right, the
                // days checked off one by one and its count running up with them. Then the
                // eraser takes the title and both weeks, and another goal is written the same way.
                let titleFont = Typography.serif(14 * k)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline) {
                        // one line, always ("Erken kalkmak" broke "bu hafta" in two, Kaan)
                        Group {
                            if r.done {
                                RollText(g.title)
                            } else {
                                ZStack(alignment: .leading) {
                                    Text(first.title).modifier(Written(t: r.at(0, 0.4))).modifier(Erased(t: r.pass(2, 0)))
                                    Text(then.title).modifier(Written(t: r.at(4.4, 0.4)))
                                }
                            }
                        }
                        .font(titleFont)
                        .lineLimit(1).minimumScaleFactor(0.85)
                        Spacer(minLength: 6 * k)
                        Text("bu hafta").font(.system(size: 8 * k)).opacity(0.6)
                            .fixedSize()
                            .modifier(Written(t: r.at(0.3, 0.3)))
                    }
                    Spacer(minLength: 0)
                    VStack(spacing: 7 * k) {
                        if r.done {
                            weekRow("Sen", g.me, k: k, row: 0, reveal: r, pass: 0)
                            weekRow("Ece", g.her, k: k, row: 1, reveal: r, pass: 0)
                        } else {
                            ZStack {
                                weekRow("Sen", first.me, k: k, row: 0, reveal: r, pass: 0, erase: r.pass(2, 1))
                                weekRow("Sen", then.me, k: k, row: 0, reveal: r, pass: 1)
                            }
                            ZStack {
                                weekRow("Ece", first.her, k: k, row: 1, reveal: r, pass: 0, erase: r.pass(2, 2))
                                weekRow("Ece", then.her, k: k, row: 1, reveal: r, pass: 1)
                            }
                        }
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
                    ring.trim(from: 0, to: r.draw)
                        .stroke(Palette.ink.opacity(0.4), style: StrokeStyle(lineWidth: line, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .opacity(r.draw > 0.001 ? 1 : 0)
                    ring.trim(from: 0, to: d.fill * r.counted(0, 0.85))
                        .stroke(Palette.ink, style: StrokeStyle(lineWidth: line, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .opacity(r.counted(0, 0.85) > 0.001 ? 1 : 0)
                    VStack(spacing: -1) {
                        Group {
                            if r.p < 1 {
                                // counts with the gauge
                                Text(Reveal.counting(d.days, r.counted(0, 0.85))).monospacedDigit()
                                    .opacity(r.at(0, 0.15))
                            } else {
                                RollText(d.days)
                            }
                        }
                        .font(Typography.serif(17 * k))
                        Text("gün").font(.system(size: 7.5 * k))
                            .modifier(Written(t: r.at(0.5, 0.35)))
                    }
                }
                .frame(width: w, height: w)
                .overlay {
                    if r.nib > 0 {
                        let a = (-90 + 360 * r.draw) * .pi / 180
                        let rad = w / 2 - line / 2
                        Nib().position(x: w / 2 + rad * cos(a), y: w / 2 + rad * sin(a)).opacity(r.nib)
                    }
                }
                Text("Kavuşmaya").font(.system(size: 9 * k, weight: .medium))
                    .fixedSize()
                    .modifier(Written(t: r.at(0.65, 0.35)))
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
    private func weekRow(_ name: String, _ days: [Bool], k: CGFloat, row: Int, reveal r: Reveal,
                         pass: Int, erase: Double = 0) -> some View {
        let checked = days.filter { $0 }.count
        let drawing = !r.done
        let timing = Self.goalDays[pass]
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
        .modifier(Erased(t: drawing ? erase : 0))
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
    static func light(_ i: Int, of n: Int, at t: Double) -> Double {
        guard t >= 0 else { return 0 }
        if t >= settled { return 1 }
        let onAt = 0.05 + Double(i) * 0.07 + noise(i, 1) * 0.12
        var v = smooth(onAt, onAt + 0.32, t)
        // a breath on the way up, for some letters
        if noise(i, 2) > 0.45 {
            v *= 1 - 0.55 * dip(t, at: onAt + 0.14 + noise(i, 3) * 0.08, width: 0.045)
        }
        // the tired letter's last flutter
        if i == bad {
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

    func body(content: Content) -> some View {
        if let fixed {
            content.opacity(fixed)
        } else if #available(iOS 18, macOS 15, *) {
            content.textRenderer(CrackleRenderer(t: t))
        } else {
            let mean = (0..<max(letters, 1)).map { Crackle.light($0, of: letters, at: t) }.reduce(0, +) / Double(max(letters, 1))
            content.opacity(mean)
        }
    }
}

@available(iOS 18, macOS 15, *)
private struct CrackleRenderer: TextRenderer {
    let t: Double
    func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
        var i = 0
        let n = layout.flatMap { $0 }.reduce(0) { $0 + $1.count }
        for line in layout {
            for run in line {
                for glyph in run {
                    var c = ctx
                    c.opacity = Crackle.light(i, of: n, at: t)
                    c.draw(glyph)
                    i += 1
                }
            }
        }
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
    /// Eraser pass `n` of piece `piece` (see `WallCollage.erasePasses`), 0…1, linear: the eraser
    /// paces itself.
    func pass(_ piece: Int, _ n: Int) -> Double {
        guard !done else { return 1 }
        let (a, len) = WallCollage.erasePasses[piece][n]
        return Self.seg(t, closes + a, closes + a + len)
    }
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

/// Erased with a small pink pencil eraser (Kaan: like really rubbing it out, sweet and elegant):
/// it comes onto the line at the left, rubs back and forth as it travels right, the line going
/// under it, and a few crumbs tumble off behind it and fade. `t` 0…1 is the pass.
struct Erased: ViewModifier {
    let t: Double

    func body(content: Content) -> some View {
        if t <= 0 {
            content
        } else if t >= 1 {
            content.opacity(0)
        } else {
            // travel: slow on, steady, slow off; the rub rides on top of it
            let travel = Reveal.sine(t)
            let rub = sin(t * .pi * 12)
            content
                .mask(
                    GeometryReader { g in
                        let span = g.size.width + 12
                        let edge = -6 + span * travel
                        HStack(spacing: 0) {
                            Color.clear.frame(width: max(0, edge))
                            LinearGradient(colors: [.clear, .white], startPoint: .leading, endPoint: .trailing)
                                .frame(width: 6)
                            Color.white
                        }
                        .frame(width: g.size.width + 24, alignment: .leading)
                        .offset(x: -6)
                    }
                    .padding(.vertical, -6)
                )
                .overlay {
                    GeometryReader { g in
                        let span = g.size.width + 12
                        let x = -6 + span * travel + 2.5 * rub
                        let y = g.size.height * (0.5 + 0.16 * sin(t * .pi * 7))
                        ZStack {
                            ForEach(0..<6, id: \.self) { i in
                                Crumb(t: t, born: 0.1 + Double(i) * 0.14, seed: i,
                                      x: -6 + span * Reveal.sine(0.1 + Double(i) * 0.14),
                                      y: g.size.height * 0.75)
                            }
                            EraserTip(height: min(max(g.size.height * 0.95, 11), 17))
                                .rotationEffect(.degrees(22 + 6 * rub))
                                .position(x: x, y: y)
                                .opacity(min(Reveal.seg(t, 0, 0.08), 1 - Reveal.seg(t, 0.9, 1)))
                        }
                    }
                }
        }
    }
}

/// The end of a pencil: a pink rubber tip in a thin metal band.
private struct EraserTip: View {
    let height: CGFloat
    @Environment(\.neonTint) private var tint

    var body: some View {
        let w = height * 0.62
        VStack(spacing: 0) {
            UnevenRoundedRectangle(topLeadingRadius: w * 0.42, bottomLeadingRadius: 1,
                                   bottomTrailingRadius: 1, topTrailingRadius: w * 0.42, style: .continuous)
                .fill(LinearGradient(colors: [tint.mark.color, tint.glow.color.opacity(0.85)],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(width: w, height: height * 0.62)
            Rectangle()
                .fill(LinearGradient(colors: [Palette.ink.opacity(0.75), Palette.ink.opacity(0.4)],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(width: w * 1.04, height: height * 0.38)
                .overlay(Rectangle().fill(Color.black.opacity(0.25)).frame(height: 0.6), alignment: .center)
        }
        // it hangs from the top of the pencil: the rubber end is down, on the line
        .rotationEffect(.degrees(180))
        .shadow(color: tint.glow.color.opacity(0.35), radius: 4)
        .allowsHitTesting(false)
    }
}

/// A crumb rubbed off: drops a few points, drifts, and fades.
private struct Crumb: View {
    let t: Double, born: Double, seed: Int, x: CGFloat, y: CGFloat
    var body: some View {
        let age = Reveal.seg(t, born, born + 0.32)
        let drift = CGFloat([-3, 2, -1.5, 3, -2.5, 1][seed % 6])
        Circle()
            .fill(Palette.ink.opacity(0.55))
            .frame(width: [1.6, 1.2, 1.9, 1.3, 1.5, 1.1][seed % 6])
            .position(x: x + drift * age, y: y + 7 * age * age + 1)
            .opacity(age > 0 && age < 1 ? (1 - age) * 0.9 : 0)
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

/// The edge as the pen draws it: a fine ink line from `start`, `drawn` of the way round, with
/// the nib at its end.
private struct PenLine: View {
    @Environment(\.neonTint) private var tint
    let path: Path
    let start: Double
    let drawn: Double
    let nib: Double
    let fade: Double

    var body: some View {
        let end = start + drawn
        let e = end - floor(end)
        let tip = path.trimmedPath(from: max(0, e - 0.002), to: max(e, 0.002)).boundingRect
        let tail = min(drawn, 0.16)
        ZStack {
            ForEach(Array(Reveal.spans(start, end).enumerated()), id: \.offset) { _, s in
                path.trimmedPath(from: s.0, to: s.1)
                    .stroke(Palette.ink.opacity(0.8), style: StrokeStyle(lineWidth: 1, lineCap: .round))
            }
            .opacity(fade)
            // the fresh ink still warm behind the nib: pink light cooling along the tail
            // (three steps, each shorter and brighter toward the tip)
            ForEach(0..<3, id: \.self) { step in
                let len = tail * [1.0, 0.55, 0.22][step]
                ForEach(Array(Reveal.spans(end - len, end).enumerated()), id: \.offset) { _, s in
                    path.trimmedPath(from: s.0, to: s.1)
                        .stroke(tint.glow.color.opacity([0.25, 0.4, 0.6][step]),
                                style: StrokeStyle(lineWidth: [1.6, 2.2, 2.6][step], lineCap: .round))
                        .blur(radius: [1.5, 2, 2.5][step])
                }
            }
            .opacity(nib)
            if nib > 0 {
                Nib().position(x: tip.midX, y: tip.midY).opacity(nib)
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
        let edgeRect = CGRect(x: 0.5, y: 0.5, width: width - 1, height: height - 1)
        content(r)
            .foregroundStyle(Palette.ink)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(min(width, height) * inset)
            .frame(width: width, height: height)
            // glass, not a hollow outline: a little denser at the top, where the light falls
            .background(shape.fill(LinearGradient(colors: [Palette.ink.opacity(0.06), Palette.ink.opacity(0.025)],
                                                  startPoint: .top, endPoint: .bottom))
                .opacity(r.glass))
            .overlay(
                shape.strokeBorder(
                    LinearGradient(stops: [
                        .init(color: tint.mark.color, location: 0),
                        .init(color: tint.glow.color.opacity(0.55 + 0.45 * glint), location: 0.2),
                        .init(color: Palette.ink.opacity(0.45), location: 0.5),
                        .init(color: Palette.ink.opacity(0.3), location: 1),
                    ], startPoint: lit, endPoint: dark),
                    lineWidth: 1)
                .opacity(r.edge)
            )
            // a hairline of light along the top edge of the glass
            .overlay(
                shape.inset(by: 0.5).stroke(
                    LinearGradient(stops: [.init(color: Palette.ink.opacity(0.14), location: 0),
                                           .init(color: .clear, location: 0.35)],
                                   startPoint: .top, endPoint: .bottom),
                    lineWidth: 0.6)
                .opacity(r.edge)
            )
            .opacity(presence)
            // the edge breathes once as the pen closes it
            .overlay {
                if r.breath > 0.01, reveal < 1 {
                    shape.stroke(tint.glow.color.opacity(0.45 * r.breath), lineWidth: 3).blur(radius: 4)
                }
            }
            // the pen, at its own strength: it is the one thing to follow
            .overlay {
                if reveal > 0, reveal < 1 {
                    PenLine(path: RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: edgeRect),
                            start: Reveal.topLeft(width: width, height: height, radius: radius),
                            drawn: r.draw, nib: r.nib, fade: max(0.55, presence) * (1 - r.edge))
                }
            }
    }
}
