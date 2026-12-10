import SwiftUI
import SeniCore
import SeniDesign

// The groups' backdrops: quiet hairline drawings, far below the text in weight.
//
// On each slide one line landscape stands across the bottom of the screen (a horizon with the
// group's things on it) and draws itself in, as if with a pen, once the choices have arrived.
// A thing the person has chosen is lit softly in the tint; one they leave out goes dim.
// On the intro each name gets a small piece of its landscape in the empty side of its stair.

/// The slide backdrop for one group.
struct GroupDecor: View {
    let group: TrackerGroup
    /// What is chosen on this slide: tracker ids, or `LiveShare` raw values for "Şu an.".
    let chosen: Set<String>
    /// When the first stroke starts, after the slide opens.
    var start: Double = 1.7

    @State private var drawn = false
    @Environment(\.neonTint) private var tint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            ForEach(Array(Scene.pieces(group).enumerated()), id: \.offset) { order, piece in
                stroke(Sketch(draw: piece.draw, horizon: Scene.horizon(group), shrink: Scene.shrink(group)),
                       order: order, keys: piece.keys)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { drawn = true }
    }

    private func stroke(_ shape: Sketch, order: Int, keys: Set<String>?) -> some View {
        let on = keys.map { !$0.isDisjoint(with: chosen) } ?? false
        return shape
            .trim(from: 0, to: drawn ? 1 : 0)
            .stroke(on ? tint.glow.color.opacity(0.24) : Palette.ink.opacity(keys == nil ? 0.08 : 0.05),
                    style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round))
            .shadow(color: tint.glow.color.opacity(on ? 0.3 : 0), radius: 7)
            .animation(reduceMotion ? nil : .easeInOut(duration: order == 0 ? 1.6 : 1.9)
                .delay(start + Double(order) * 0.32), value: drawn)
            .animation(Motion.ease(0.7), value: on)
    }
}

/// The intro's drawing for a group, at the head of its row: the first piece of its landscape
/// (house, calendar, sunrise, podium) on a short stretch of ground. It pens itself in, and as
/// the stroke closes a glint of the tint runs through it and fades. Lit = the open group.
struct GroupGlyph: View {
    let group: TrackerGroup
    /// nil = already there.
    let delay: Double?
    let lit: Bool

    @State private var drawn = false
    @State private var glint = false
    @Environment(\.neonTint) private var tint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let frame = Scene.motifs(group)[0]
        let shape = Sketch(draw: frame.draw, viewport: frame.viewport).trim(from: 0, to: drawn ? 1 : 0)
        ZStack {
            shape.stroke(lit ? tint.glow.color.opacity(0.9) : Palette.ink.opacity(0.5),
                         style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
            // the glint: the same lines in the tint, glowing, for a moment
            shape.stroke(tint.glow.color, style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
                .shadow(color: tint.glow.color.opacity(0.9), radius: 6)
                .opacity(glint ? 1 : 0)
        }
        .shadow(color: tint.glow.color.opacity(lit ? 0.6 : 0), radius: 8)
        .animation(Motion.ease(0.8), value: lit)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            guard let delay, !reduceMotion else { drawn = true; return }
            try? await Task.sleep(for: .seconds(delay))
            withAnimation(.easeInOut(duration: 1.1)) { drawn = true }
            try? await Task.sleep(for: .seconds(0.75))
            withAnimation(.easeOut(duration: 0.3)) { glint = true }
            try? await Task.sleep(for: .seconds(0.35))
            withAnimation(Motion.ease(1.2)) { glint = false }
        }
    }
}

// MARK: The intro's backdrop

/// Where the intro's names and rows are (for `IntroBackdrop`).
struct IntroAnchors: PreferenceKey {
    static let defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

/// Behind the groups' intro (Kaan, 2026-12-09: the page was bare; "while Şu an comes, its
/// things draw themselves in the background, more with every group, until the whole page is
/// drawn — quiet lines, the focus stays on the names").
///
/// As each name writes itself in, a few more of its things are drawn beside it, to the right of
/// the name, in hairlines far below the text in weight: the moon, the alarm clock and the
/// battery beside "Şu an.", the map pins and the hourglass beside "Sayılar.", and so on. Each
/// is drawn by a pen whose fresh ink is the tint and cools to ink behind it. When the four are
/// there, one thread runs across the empty foot of the page and becomes the heart, the app's
/// own mark: everything they follow, tied up in one line. The heart takes one slow breath of
/// pink and keeps a little of it: the page's one place of colour at rest.
struct IntroBackdrop: View {
    let anchors: [String: Anchor<CGRect>]
    let proxy: GeometryProxy
    let figure: ThreadFigure
    /// When each group's things start drawing; nil = already drawn.
    let starts: [TrackerGroup: Double]?
    /// When the thread at the foot starts; nil = already drawn.
    let finaleAt: Double?

    var body: some View {
        let size = proxy.size
        ZStack(alignment: .topLeading) {
            ForEach(TrackerGroup.allCases) { group in
                if let name = anchors["name-\(group.rawValue)"].map({ proxy[$0] }) {
                    ForEach(Array(Self.layout(group, beside: name, width: size.width).enumerated()), id: \.offset) { order, item in
                        InkDrawing(shape: Sketch(draw: item.frame.draw, viewport: item.frame.viewport),
                                   delay: starts.map { ($0[group] ?? 0) + Double(order) * 0.45 })
                            .frame(width: item.rect.width, height: item.rect.height)
                            .position(x: item.rect.midX, y: item.rect.midY)
                    }
                }
            }
            if let last = anchors["row-\(TrackerGroup.leagues.rawValue)"].map({ proxy[$0] }) {
                // in the clear air between the last row and the bottom row (never behind the button)
                let top = last.maxY + 8
                let height = min(max(0, size.height - 6 - top), 150)
                if height > 44 {
                    FootThread(figure: figure, delay: finaleAt)
                        .frame(width: size.width + 56, height: height)
                        .position(x: size.width / 2, y: top + height / 2)
                }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Which of a group's things go beside its name (the row already has the first one on its
    /// left), and their share of the room.
    private static func picks(_ group: TrackerGroup) -> [(index: Int, share: CGFloat)] {
        switch group {
        case .now: [(1, 0.3), (2, 0.36), (3, 0.34)]
        case .numbers: [(1, 0.66), (2, 0.34)]
        case .goals: [(2, 1)]
        case .leagues: [(1, 0.34), (2, 0.3), (3, 0.36)]
        }
    }

    /// The things beside a name: from a little after the name to the text's right edge, standing on
    /// one line a little under the name's baseline, none taller than the name.
    private static func layout(_ group: TrackerGroup, beside name: CGRect, width: CGFloat)
        -> [(frame: Scene.Frame, rect: CGRect)] {
        let motifs = Scene.motifs(group)
        // inside the page's margin, like the text (bleeding off the edge looked misaligned)
        let x0 = name.maxX + 26, x1 = width - 2
        guard x1 - x0 > 40 else { return [] }
        let ground = name.maxY - 6
        let tallest = name.height * 0.78
        var x = x0
        var out: [(Scene.Frame, CGRect)] = []
        for pick in picks(group) where pick.index < motifs.count {
            let frame = motifs[pick.index]
            let room = (x1 - x0) * pick.share
            let aspect = frame.viewport.height / frame.viewport.width
            let w = min(room * 0.86, tallest / aspect), h = w * aspect
            out.append((frame, CGRect(x: x + (room - w) / 2, y: ground - h, width: w, height: h)))
            x += room
        }
        return out
    }
}

/// A hairline drawing penned in: ink at a whisper behind the text, the stretch just drawn in
/// the tint, cooling as the pen moves on.
private struct InkDrawing<S: Shape>: View {
    let shape: S
    let delay: Double?
    @State private var t: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Inked(shape: shape, t: t)
            .task {
                guard let delay, !reduceMotion else { t = 1; return }
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 1.5)) { t = 1 }
            }
    }

    private struct Inked: View, Animatable {
        let shape: S
        var t: Double
        var animatableData: Double { get { t } set { t = newValue } }
        @Environment(\.neonTint) private var tint

        var body: some View {
            let style = StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round)
            ZStack {
                shape.trim(from: 0, to: t).stroke(Palette.ink.opacity(0.17), style: style)
                if t > 0, t < 1 {
                    shape.trim(from: max(0, t - 0.14), to: t)
                        .stroke(tint.glow.color.opacity(0.55), style: style)
                        .shadow(color: tint.glow.color.opacity(0.5), radius: 3)
                }
            }
        }
    }
}

/// The thread across the foot of the page, the heart in its middle: drawn left to right like
/// the opening's sign, then one slow breath of the tint, and a little of it stays.
private struct FootThread: View {
    let figure: ThreadFigure
    let delay: Double?
    @State private var t: Double = 0
    @State private var warmth: Double = 0
    @Environment(\.neonTint) private var tint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Thread(figure: figure, t: t, warmth: warmth, tint: tint)
            .task {
                guard let delay, !reduceMotion else { t = 1; warmth = 0.35; return }
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled else { return }
                withAnimation(.timingCurve(0.45, 0.05, 0.3, 1, duration: 2.8)) { t = 1 }
                try? await Task.sleep(for: .seconds(2.6))
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 1.1)) { warmth = 1 }
                try? await Task.sleep(for: .seconds(1.1))
                withAnimation(.easeInOut(duration: 2.2)) { warmth = 0.35 }
            }
    }

    private struct Thread: View, Animatable {
        let figure: ThreadFigure
        var t: Double
        var warmth: Double
        let tint: NeonTint
        var animatableData: AnimatablePair<Double, Double> {
            get { AnimatablePair(t, warmth) }
            set { t = newValue.first; warmth = newValue.second }
        }

        var body: some View {
            ZStack {
                ThreadSegment(figure, to: t, width: 1.3).fill(Palette.ink.opacity(0.2))
                // the warmth: the same line in the tint, glowing
                ThreadSegment(figure, to: t, width: 1.5)
                    .fill(tint.glow.color)
                    .shadow(color: tint.glow.color.opacity(0.8), radius: 6)
                    .opacity(0.7 * warmth)
                if t > 0, t < 1 {
                    ThreadSegment(figure, from: t - 0.06, to: t, width: 1.6)
                        .fill(tint.glow.color.opacity(0.7))
                        .shadow(color: tint.glow.color.opacity(0.6), radius: 4)
                }
            }
        }
    }
}

// MARK: Drawing

/// Maps the 390 × 320 drawing sheet (horizon at y = 200) onto the view.
struct Pen {
    let rect: CGRect
    let origin: CGPoint
    let scale: CGFloat

    /// The whole sheet, scaled to the width and stood on the bottom edge; or, with `horizon`,
    /// lowered until the horizon is that far above the bottom (what is under it runs off the
    /// screen), for slides whose choices leave little room.
    /// `shrink` draws the sheet smaller than the width, centred (for a tall landscape under
    /// three rows of choices).
    init(sheet rect: CGRect, horizon: CGFloat? = nil, shrink: CGFloat = 1) {
        self.rect = rect
        scale = rect.width / 390 * shrink
        let x = -(rect.width / scale - 390) / 2
        if let horizon {
            origin = CGPoint(x: x, y: 200 - (rect.height - horizon) / scale)
        } else {
            origin = CGPoint(x: x, y: 320 - rect.height / scale)
        }
    }

    /// One part of the sheet, fitted and centred in the view.
    init(_ viewport: CGRect, in rect: CGRect) {
        self.rect = rect
        scale = min(rect.width / viewport.width, rect.height / viewport.height)
        origin = CGPoint(x: viewport.minX - (rect.width / scale - viewport.width) / 2,
                         y: viewport.minY - (rect.height / scale - viewport.height) / 2)
    }

    func callAsFunction(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: rect.minX + (x - origin.x) * scale, y: rect.minY + (y - origin.y) * scale)
    }
}

struct Sketch: Shape {
    let draw: @Sendable (Pen, inout Path) -> Void
    var viewport: CGRect?
    var horizon: CGFloat?
    var shrink: CGFloat = 1

    func path(in rect: CGRect) -> Path {
        var path = Path()
        draw(viewport.map { Pen($0, in: rect) } ?? Pen(sheet: rect, horizon: horizon, shrink: shrink), &path)
        return path
    }
}

private extension Path {
    mutating func line(_ pen: Pen, _ points: (CGFloat, CGFloat)...) {
        guard let first = points.first else { return }
        move(to: pen(first.0, first.1))
        for p in points.dropFirst() { addLine(to: pen(p.0, p.1)) }
    }

    /// An arc sampled point by point (degrees, y down: 270 is straight up), joined to the path
    /// if `join`, else started fresh.
    mutating func arc(_ pen: Pen, _ cx: CGFloat, _ cy: CGFloat, r: CGFloat, ry: CGFloat? = nil,
                      from a: Double, to b: Double, join: Bool = false) {
        let steps = max(8, Int(abs(b - a) / 6))
        for i in 0...steps {
            let t = (a + (b - a) * Double(i) / Double(steps)) * .pi / 180
            let p = pen(cx + r * CGFloat(cos(t)), cy + (ry ?? r) * CGFloat(sin(t)))
            if i == 0 && !join { move(to: p) } else { addLine(to: p) }
        }
    }

    mutating func box(_ pen: Pen, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
        line(pen, (x, y), (x + w, y), (x + w, y + h), (x, y + h), (x, y))
    }

    /// Dashes along a quadratic curve, `count` of them.
    mutating func dotted(_ pen: Pen, from a: (CGFloat, CGFloat), control c: (CGFloat, CGFloat),
                         to b: (CGFloat, CGFloat), count: Int) {
        func at(_ t: CGFloat) -> (CGFloat, CGFloat) {
            let u = 1 - t
            return (u * u * a.0 + 2 * u * t * c.0 + t * t * b.0, u * u * a.1 + 2 * u * t * c.1 + t * t * b.1)
        }
        for i in 0..<count {
            let t0 = CGFloat(i) / CGFloat(count - 1) * 0.97, t1 = t0 + 0.022
            let p0 = at(t0), p1 = at(min(t1, 1))
            line(pen, p0, p1)
        }
    }
}

private enum Scene {
    struct Piece {
        /// The ids that light it; nil = always there, never lit (the horizon, an anchor).
        let keys: Set<String>?
        let draw: @Sendable (Pen, inout Path) -> Void
    }

    /// How far above the bottom each landscape's horizon stands. Kept low, so the drawings
    /// leave clear air under the choices (Kaan 2026-12-08: they came too close to the options).
    /// Leagues has three rows of choices: its horizon sits right down at the bottom.
    static func horizon(_ group: TrackerGroup) -> CGFloat {
        switch group {
        case .now, .numbers: 92
        case .goals: 16
        case .leagues: 8
        }
    }

    /// Leagues' podium and cup are tall: drawn a size smaller so they stay under its third row.
    static func shrink(_ group: TrackerGroup) -> CGFloat { group == .leagues ? 0.84 : 1 }

    static func pieces(_ group: TrackerGroup) -> [Piece] {
        switch group {
        case .now:
            [Piece(keys: nil, draw: horizon),
             Piece(keys: [LiveShare.place.rawValue], draw: house),
             Piece(keys: [LiveShare.moving.rawValue], draw: road),
             Piece(keys: [LiveShare.sleep.rawValue], draw: moon),
             Piece(keys: [LiveShare.battery.rawValue], draw: battery)]
        case .numbers:
            [Piece(keys: nil, draw: horizon),
             Piece(keys: ["together", "friends-since", "crew-since"], draw: calendar),
             Piece(keys: ["distance"], draw: pins),
             Piece(keys: ["reunion", "meetup"], draw: hourglass),
             Piece(keys: ["steps"], draw: footsteps)]
        case .goals:
            [Piece(keys: nil, draw: horizon),
             Piece(keys: ["early"], draw: sunrise),
             Piece(keys: ["read"], draw: books),
             Piece(keys: ["study"], draw: lamp),
             Piece(keys: ["gym"], draw: dumbbell)]
        case .leagues:
            [Piece(keys: nil, draw: horizon),
             Piece(keys: nil, draw: podium),
             Piece(keys: ["late"], draw: clock),
             Piece(keys: ["coffee"], draw: coffee),
             Piece(keys: ["bill"], draw: receipt),
             Piece(keys: ["poop"], draw: toilet),
             Piece(keys: ["morning"], draw: morningSun),
             Piece(keys: ["dishes"], draw: plates),
             Piece(keys: ["dinner"], draw: forkKnife)]
        }
    }

    typealias Frame = (viewport: CGRect, draw: @Sendable (Pen, inout Path) -> Void)

    /// The intro's pieces of each landscape, in the order they take turns, each with the part
    /// of the sheet it is cut from (and a stretch of ground where the piece stands on one).
    static func motifs(_ group: TrackerGroup) -> [Frame] {
        func standing(_ r: CGRect, _ draw: @escaping @Sendable (Pen, inout Path) -> Void) -> Frame {
            (r, { p, path in ground(p, &path, r.minX, r.maxX); draw(p, &path) })
        }
        switch group {
        case .now:
            return [standing(CGRect(x: 4, y: 84, width: 156, height: 118), house),
                    (CGRect(x: 280, y: 80, width: 80, height: 64), { p, path in moonOnly(p, &path) }),
                    standing(CGRect(x: 160, y: 120, width: 80, height: 82), alarm),
                    standing(CGRect(x: 290, y: 160, width: 84, height: 42), battery)]
        case .numbers:
            return [standing(CGRect(x: 24, y: 98, width: 112, height: 104), calendar),
                    standing(CGRect(x: 178, y: 70, width: 196, height: 132), pins),
                    standing(CGRect(x: 238, y: 140, width: 74, height: 62), hourglass)]
        case .goals:
            return [standing(CGRect(x: 139, y: 140, width: 112, height: 96), sunrise),
                    standing(CGRect(x: 20, y: 100, width: 112, height: 102), { p, path in books(p, &path); lamp(p, &path) }),
                    standing(CGRect(x: 282, y: 168, width: 70, height: 34), dumbbell)]
        case .leagues:
            return [standing(CGRect(x: 96, y: 92, width: 198, height: 110), podium),
                    standing(CGRect(x: 20, y: 140, width: 64, height: 62), coffee),
                    (CGRect(x: 62, y: 102, width: 44, height: 44), clock),
                    standing(CGRect(x: 322, y: 140, width: 58, height: 62), toilet)]
        }
    }

    // MARK: Pieces (all on the 390 × 320 sheet, horizon at y = 200)

    static func ground(_ p: Pen, _ path: inout Path, _ from: CGFloat, _ to: CGFloat) {
        path.line(p, (from, 200), (to, 200))
    }

    static func horizon(_ p: Pen, _ path: inout Path) { ground(p, &path, -20, 410) }

    // Şu an.

    static func house(_ p: Pen, _ path: inout Path) {
        path.line(p, (34, 200), (34, 134))
        path.line(p, (128, 134), (128, 200))
        path.line(p, (22, 140), (81, 90), (140, 140))
        path.line(p, (106, 109), (106, 92), (117, 92), (117, 118))
        path.line(p, (66, 200), (66, 166), (86, 166), (86, 200))
        path.box(p, 99, 150, 17, 14)
    }

    static func road(_ p: Pen, _ path: inout Path) {
        path.line(p, (110, 380), (252, 200))
        path.line(p, (384, 380), (266, 200))
        let from = (CGFloat(245), CGFloat(380)), to = (CGFloat(259), CGFloat(204))
        for (a, b) in [(0.0, 0.14), (0.27, 0.38), (0.50, 0.58), (0.68, 0.74), (0.82, 0.86), (0.92, 0.94)] as [(CGFloat, CGFloat)] {
            path.line(p, (from.0 + (to.0 - from.0) * a, from.1 + (to.1 - from.1) * a),
                      (from.0 + (to.0 - from.0) * b, from.1 + (to.1 - from.1) * b))
        }
    }

    static func moon(_ p: Pen, _ path: inout Path) {
        // crescent: the rim round the lit side, then the inner edge back between the two
        // points where the circles cross
        let (cx, cy, r): (CGFloat, CGFloat, CGFloat) = (318, 112, 25)
        let (ix, iy, ri): (CGFloat, CGFloat, CGFloat) = (329, 105, 21)
        let dx = ix - cx, dy = iy - cy, d = (dx * dx + dy * dy).squareRoot()
        let a = (r * r - ri * ri + d * d) / (2 * d), h = (r * r - a * a).squareRoot()
        let mx = cx + a * dx / d, my = cy + a * dy / d
        let p1 = (mx + h * dy / d, my - h * dx / d), p2 = (mx - h * dy / d, my + h * dx / d)
        func deg(_ q: (CGFloat, CGFloat), _ ox: CGFloat, _ oy: CGFloat) -> Double { atan2(Double(q.1 - oy), Double(q.0 - ox)) * 180 / .pi }
        // angles measured from the direction of the inner circle, 0..<360
        let toInner = atan2(Double(dy), Double(dx)) * 180 / .pi
        func rel(_ a: Double) -> Double { (a - toInner).truncatingRemainder(dividingBy: 360) + ((a - toInner).truncatingRemainder(dividingBy: 360) < 0 ? 360 : 0) }
        // the rim goes round the far side (through 180, away from the inner circle)…
        let r1 = rel(deg(p1, cx, cy)), r2 = rel(deg(p2, cx, cy))
        let (start, end) = r1 < r2 ? (p1, p2) : (p2, p1)
        path.arc(p, cx, cy, r: r, from: toInner + min(r1, r2), to: toInner + max(r1, r2))
        // …and the inner edge comes back on the near side, also through 180
        let e = rel(deg(end, ix, iy)), b = rel(deg(start, ix, iy))
        path.arc(p, ix, iy, r: ri, from: toInner + e, to: toInner + b, join: true)
        for (x, y, s) in [(262, 84, 4), (370, 148, 3), (224, 134, 3)] as [(CGFloat, CGFloat, CGFloat)] {
            path.line(p, (x - s, y), (x + s, y))
            path.line(p, (x, y - s), (x, y + s))
        }
    }

    /// The crescent alone (the tiny intro drawing has no room for stars).
    static func moonOnly(_ p: Pen, _ path: inout Path) {
        var full = Path()
        moon(p, &full)
        // the stars are drawn last, as separate strokes after the crescent: keep the crescent
        var kept = Path(), strokes = 0
        full.forEach { el in
            if case .move = el { strokes += 1 }
            if strokes <= 1 {
                switch el {
                case .move(let q): kept.move(to: q)
                case .line(let q): kept.addLine(to: q)
                case .quadCurve(let q, let c): kept.addQuadCurve(to: q, control: c)
                case .curve(let q, let c1, let c2): kept.addCurve(to: q, control1: c1, control2: c2)
                case .closeSubpath: kept.closeSubpath()
                }
            }
        }
        path.addPath(kept)
    }

    static func battery(_ p: Pen, _ path: inout Path) {
        path.addRoundedRect(in: CGRect(origin: p(306, 176), size: CGSize(width: 54 * p.scale, height: 24 * p.scale)),
                            cornerSize: CGSize(width: 6 * p.scale, height: 6 * p.scale))
        path.line(p, (364, 184), (364, 192))
        path.line(p, (336, 179), (327, 189), (334, 189), (330, 197), (340, 186), (333, 186), (336, 179))
    }

    /// An alarm clock, standing on the ground (only in the intro; the slide has no alarm).
    static func alarm(_ p: Pen, _ path: inout Path) {
        path.arc(p, 200, 166, r: 24, from: -90, to: 270)
        path.line(p, (200, 166), (200, 152))
        path.line(p, (200, 166), (210, 172))
        // the two bells, and the hammer between them
        path.arc(p, 182, 140, r: 9, from: 160, to: 320)
        path.arc(p, 218, 140, r: 9, from: 220, to: 380)
        path.line(p, (200, 142), (200, 136))
        path.line(p, (196, 134), (204, 134))
        // legs
        path.line(p, (186, 186), (180, 200))
        path.line(p, (214, 186), (220, 200))
    }

    // Sayılar.

    static func calendar(_ p: Pen, _ path: inout Path) {
        path.addRoundedRect(in: CGRect(origin: p(36, 112), size: CGSize(width: 86 * p.scale, height: 84 * p.scale)),
                            cornerSize: CGSize(width: 6 * p.scale, height: 6 * p.scale))
        path.line(p, (36, 132), (122, 132))
        path.line(p, (58, 104), (58, 120))
        path.line(p, (100, 104), (100, 120))
        path.line(p, (48, 196), (44, 200))
        path.line(p, (110, 196), (114, 200))
        for (row, y) in [146, 162, 180].enumerated() {
            for x in [52, 70, 88, 106] where !(row == 1 && x == 88) {
                path.line(p, (CGFloat(x) - 2, CGFloat(y)), (CGFloat(x) + 2, CGFloat(y)))
            }
        }
        // the day that counts, circled
        path.arc(p, 88, 162, r: 9, ry: 7.5, from: -60, to: 290)
        path.line(p, (86, 162), (90, 162))
    }

    static func pins(_ p: Pen, _ path: inout Path) {
        for x in [196, 356] as [CGFloat] {
            path.move(to: p(x, 200))
            path.arc(p, x, 178, r: 11, from: 140, to: 400, join: true)
            path.addLine(to: p(x, 200))
            path.arc(p, x, 178, r: 3.5, from: 0, to: 360)
        }
        path.dotted(p, from: (204, 160), control: (276, 30), to: (348, 160), count: 16)
    }

    static func hourglass(_ p: Pen, _ path: inout Path) {
        path.line(p, (258, 150), (292, 150))
        path.line(p, (258, 200), (292, 200))
        path.line(p, (263, 150), (263, 156), (275, 173), (275, 177), (263, 194), (263, 200))
        path.line(p, (287, 150), (287, 156), (275, 173))
        path.line(p, (275, 177), (287, 194), (287, 200))
        path.line(p, (268, 196), (275, 189), (282, 196))
    }

    static func footsteps(_ p: Pen, _ path: inout Path) {
        for (x, y, s) in [(236, 212, 0.45), (224, 224, 0.55), (236, 240, 0.68), (218, 260, 0.82),
                          (234, 284, 1.0), (210, 312, 1.2)] as [(CGFloat, CGFloat, CGFloat)] {
            path.arc(p, x, y, r: 4 * s, ry: 7 * s, from: 0, to: 360)
            path.arc(p, x, y - 11 * s, r: 2.6 * s, ry: 2.6 * s, from: 0, to: 360)
        }
    }

    // Hedefler.

    static func sunrise(_ p: Pen, _ path: inout Path) {
        // in the middle of the slide, the books and lamp on its left, the dumbbell on its right
        let cx: CGFloat = 195
        path.arc(p, cx, 200, r: 38, from: 180, to: 360)
        for deg in stride(from: 200.0, through: 340.0, by: 23.3) {
            let t = deg * .pi / 180
            path.line(p, (cx + 48 * CGFloat(cos(t)), 200 + 48 * CGFloat(sin(t))),
                      (cx + 60 * CGFloat(cos(t)), 200 + 60 * CGFloat(sin(t))))
        }
        // its light on the water
        path.line(p, (cx - 32, 212), (cx + 32, 212))
        path.line(p, (cx - 20, 222), (cx + 20, 222))
        path.line(p, (cx - 9, 232), (cx + 9, 232))
    }

    static func books(_ p: Pen, _ path: inout Path) {
        path.box(p, 28, 186, 96, 14)
        path.line(p, (38, 186), (38, 200))
        path.box(p, 38, 172, 80, 14)
        path.line(p, (108, 172), (108, 186))
    }

    static func lamp(_ p: Pen, _ path: inout Path) {
        path.line(p, (60, 172), (60, 168), (84, 168), (84, 172))
        path.line(p, (72, 168), (62, 140), (88, 118))
        path.line(p, (82, 110), (106, 118), (98, 132), (78, 122), (82, 110))
    }

    static func glass(_ p: Pen, _ path: inout Path) {
        path.line(p, (148, 166), (152, 200), (168, 200), (172, 166))
        path.line(p, (150, 180), (170, 180))
    }

    static func dumbbell(_ p: Pen, _ path: inout Path) {
        // as far right of the sun as the books are left of it
        path.addRoundedRect(in: CGRect(origin: p(292, 178), size: CGSize(width: 9 * p.scale, height: 22 * p.scale)),
                            cornerSize: CGSize(width: 2 * p.scale, height: 2 * p.scale))
        path.addRoundedRect(in: CGRect(origin: p(336, 178), size: CGSize(width: 9 * p.scale, height: 22 * p.scale)),
                            cornerSize: CGSize(width: 2 * p.scale, height: 2 * p.scale))
        path.line(p, (301, 189), (336, 189))
    }

    // Ligler.

    static func podium(_ p: Pen, _ path: inout Path) {
        path.line(p, (110, 200), (110, 172), (165, 172))
        path.line(p, (165, 200), (165, 150), (225, 150), (225, 200))
        path.line(p, (225, 182), (280, 182), (280, 200))
        // the cup on top
        path.move(to: p(181, 100))
        path.addQuadCurve(to: p(195, 127), control: p(181, 124))
        path.addQuadCurve(to: p(209, 100), control: p(209, 124))
        path.addLine(to: p(181, 100))
        path.move(to: p(181, 104)); path.addQuadCurve(to: p(185, 117), control: p(168, 106))
        path.move(to: p(209, 104)); path.addQuadCurve(to: p(205, 117), control: p(222, 106))
        path.line(p, (195, 127), (195, 140))
        path.box(p, 185, 140, 20, 7)
    }

    static func clock(_ p: Pen, _ path: inout Path) {
        path.arc(p, 84, 124, r: 17, from: -90, to: 270)
        path.line(p, (84, 124), (84, 113))
        path.line(p, (84, 124), (92, 128))
        for (x1, y1, x2, y2) in [(84, 109, 84, 111), (99, 124, 97, 124), (84, 139, 84, 137), (69, 124, 71, 124)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
            path.line(p, (x1, y1), (x2, y2))
        }
    }

    static func coffee(_ p: Pen, _ path: inout Path) {
        path.line(p, (30, 172), (34, 200), (58, 200), (62, 172), (30, 172))
        path.arc(p, 62, 184, r: 7, from: -80, to: 80)
        path.move(to: p(40, 164)); path.addQuadCurve(to: p(42, 148), control: p(34, 156))
        path.move(to: p(52, 164)); path.addQuadCurve(to: p(54, 150), control: p(46, 157))
    }

    static func receipt(_ p: Pen, _ path: inout Path) {
        path.line(p, (294, 200), (294, 158), (318, 158), (318, 200))
        path.line(p, (299, 168), (313, 168))
        path.line(p, (299, 176), (309, 176))
        path.line(p, (299, 186), (313, 186))
    }

    /// Tuvalet ligi: a toilet seen from the side (tank, seat, bowl on its foot).
    static func toilet(_ p: Pen, _ path: inout Path) {
        path.box(p, 354, 146, 18, 30)
        path.line(p, (358, 153), (365, 153))
        path.line(p, (328, 176), (372, 176))
        path.move(to: p(330, 176)); path.addQuadCurve(to: p(350, 191), control: p(331, 190))
        path.line(p, (350, 191), (347, 200))
        path.line(p, (364, 176), (362, 200))
    }

    /// Günaydın: a small sun up in the sky over the right side.
    static func morningSun(_ p: Pen, _ path: inout Path) {
        path.arc(p, 340, 118, r: 7, from: 0, to: 360)
        for ang in stride(from: 0.0, to: 360.0, by: 45.0) {
            let r = ang * .pi / 180
            path.line(p, (340 + 10 * CGFloat(cos(r)), 118 + 10 * CGFloat(sin(r))),
                      (340 + 14 * CGFloat(cos(r)), 118 + 14 * CGFloat(sin(r))))
        }
    }

    /// Bulaşık: three plates stacked on the podium's low step.
    static func plates(_ p: Pen, _ path: inout Path) {
        for y in [176.0, 170.0, 164.0] as [CGFloat] {
            path.arc(p, 252, y, r: 17, ry: 3, from: 0, to: 360)
        }
    }

    /// Ne yesek: a fork and a knife standing on the podium's second step.
    static func forkKnife(_ p: Pen, _ path: inout Path) {
        path.line(p, (128, 172), (128, 148))
        path.line(p, (123, 136), (123, 145), (133, 145), (133, 136))
        path.line(p, (128, 136), (128, 148))
        path.line(p, (146, 172), (146, 134))
        path.move(to: p(146, 134)); path.addQuadCurve(to: p(146, 156), control: p(154, 142))
    }
}
