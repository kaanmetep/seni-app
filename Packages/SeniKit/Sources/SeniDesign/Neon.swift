import SeniCore
import SwiftUI

// MARK: - Tint

/// The colors of a neon light. Each connection kind has its own; screens can blend
/// between them smoothly (`NeonTint.blend`), e.g. while the user scrolls between choices.
public struct NeonTint: Equatable, Sendable {
    /// Bright core of the line.
    public var core: RGB
    /// Inner glow.
    public var glow: RGB
    /// Wide outer bloom and background light.
    public var bloom: RGB
    /// Small solid marks (selection dot, underline).
    public var mark: RGB

    public struct RGB: Equatable, Sendable {
        public var r, g, b: Double
        public init(_ hex: UInt32) {
            r = Double((hex >> 16) & 0xFF) / 255
            g = Double((hex >> 8) & 0xFF) / 255
            b = Double(hex & 0xFF) / 255
        }
        init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }
        public var color: Color { Color(.sRGB, red: r, green: g, blue: b) }
        func mix(_ o: RGB, _ t: Double) -> RGB {
            RGB(r: r + (o.r - r) * t, g: g + (o.g - g) * t, b: b + (o.b - b) * t)
        }
        /// The same hue, `k` times as far from grey (k > 1 = deeper, more saturated).
        public func saturated(_ k: Double) -> RGB {
            let l = 0.2126 * r + 0.7152 * g + 0.0722 * b
            func c(_ v: Double) -> Double { min(1, max(0, l + (v - l) * k)) }
            return RGB(r: c(r), g: c(g), b: c(b))
        }
    }

    public static let rose = NeonTint(core: RGB(0xFFF5F0), glow: RGB(0xFF9EC0), bloom: RGB(0xFF6FA6), mark: RGB(0xFFB3CB))
    /// best friend / friend group lights: unused in v1, kept for when those modes return (ThreadFigure).
    public static let mint = NeonTint(core: RGB(0xF2FFF8), glow: RGB(0x8FE6C0), bloom: RGB(0x3FC995), mark: RGB(0xA8EBCB))
    public static let amber = NeonTint(core: RGB(0xFFF7EC), glow: RGB(0xFFC38A), bloom: RGB(0xFF994A), mark: RGB(0xFFCB9A))

    public func mix(_ other: NeonTint, _ t: Double) -> NeonTint {
        NeonTint(core: core.mix(other.core, t), glow: glow.mix(other.glow, t),
                 bloom: bloom.mix(other.bloom, t), mark: mark.mix(other.mark, t))
    }

    /// Blend along a row of tints by a continuous index (1.5 = halfway between the 2nd and 3rd).
    public static func blend(_ tints: [NeonTint], at position: CGFloat) -> NeonTint {
        guard !tints.isEmpty else { return .rose }
        let p = min(max(Double(position), 0), Double(tints.count - 1))
        let i = Int(p.rounded(.down))
        guard i + 1 < tints.count else { return tints[i] }
        return tints[i].mix(tints[i + 1], p - Double(i))
    }
}

private struct NeonTintKey: EnvironmentKey {
    static let defaultValue = NeonTint.rose
}

public extension EnvironmentValues {
    /// The current neon light color. Set once near the root; every glow reads it.
    var neonTint: NeonTint {
        get { self[NeonTintKey.self] }
        set { self[NeonTintKey.self] = newValue }
    }
}

// MARK: - Figures

/// How a figure's thread is laid out. `standard`: lead-in from the left edge of the design space,
/// figure left of center, tail rising out to the right (the original signature). `centered`:
/// the figure exactly in the middle and the thread running far past both sides, for a mark
/// that sits centered between other things and should reach the screen edges.
public enum ThreadSpan: Sendable { case standard, centered }

/// The marks are all written with the same pen in one stroke: a thread comes in from
/// the left edge, writes a figure, crosses itself and runs out to the right.
/// Same design space, same lead-in and tail, so they can cross-fade into each other.
///   heart  → partner
///   rings  → best friend (two linked loops)
///   loops  → friend group (three small loops)
///
/// KEEP rings and loops exactly as they are, even though nothing uses them in v1 (2026-12-08):
/// the friend and group modes were taken out for now, and when they come back Kaan wants these
/// same drawings (first screen: picking "Arkadaşımla." / "Arkadaş grubumla." rewrote the heart
/// into them). Their tints are `.mint` / `.amber` above; their haptics `clink` / `ripple`.
public enum ThreadFigure: Sendable, CaseIterable {
    case heart, rings, loops

    public static let size = CGSize(width: 900, height: 420)
    public static var aspect: CGFloat { size.width / size.height }

    /// Pen held at about -35°: strokes running along this angle are thin, across it thick.
    static let nibAngle: CGFloat = -0.62
    /// Thinnest part of the stroke as a fraction of the widest.
    static let hairline: CGFloat = 0.32
    /// Write-in time spent per radian of turning, in design units of length (see `sample`).
    static let turnCost: CGFloat = 34

    struct Sample {
        let point: CGPoint
        /// 0…1 along the stroke.
        let s: CGFloat
        /// Unit normal (left side of travel).
        let normal: CGVector
        /// 0…1 width factor (nib + end tapers).
        let weight: CGFloat
        /// 0…1 end tapers only (a glass tube has one width all along; only its ends thin out).
        let taper: CGFloat
    }

    typealias Cubic = (CGPoint, CGPoint, CGPoint, CGPoint)

    var samples: [Sample] { samples(.standard) }

    func samples(_ span: ThreadSpan) -> [Sample] {
        switch (self, span) {
        case (.heart, .standard): Self.heartSamples
        case (.rings, .standard): Self.ringsSamples
        case (.loops, .standard): Self.loopsSamples
        case (.heart, .centered): Self.heartCentered
        case (.rings, .centered): Self.ringsCentered
        case (.loops, .centered): Self.loopsCentered
        }
    }

    /// Where each figure's drawing (without lead-in/tail) sits in the standard design space.
    static func figureCenterX(_ figure: ThreadFigure) -> CGFloat {
        switch figure {
        case .heart: 334
        case .rings: 372
        case .loops: 378
        }
    }

    private static let heartCentered = sampleCentered(heartSegments, cx: figureCenterX(.heart))
    private static let ringsCentered = sampleCentered(loopSegments(centers: [292, 452], cy: 228, r: 86), cx: figureCenterX(.rings))
    private static let loopsCentered = sampleCentered(loopSegments(centers: [246, 378, 510], cy: 262, r: 62), cx: figureCenterX(.loops))

    /// How far (design units) the centered thread runs past each side of the 900-wide space:
    /// just past the screen edges for a 270–340 pt wide mark (SE to Pro Max), so the pen enters right away
    /// instead of spending its slow start off screen.
    static let centeredReach: CGFloat = 190

    /// The longer lead-in is drawn a little faster, so the figure itself keeps exactly the
    /// share of the write-in (and so the rhythm) it has in the standard mark.
    private static func sampleCentered(_ segments: [Cubic], cx: CGFloat) -> [Sample] {
        let parts = centered(segments, cx: cx)
        let standardLead = length(segments[0])
        let lead = length(parts[0]) + length(parts[1])
        var weights = Array(repeating: CGFloat(1), count: parts.count)
        weights[0] = standardLead / lead
        weights[1] = standardLead / lead
        return sample(parts, weights: weights)
    }

    private static func length(_ c: Cubic) -> CGFloat {
        var total: CGFloat = 0, last = c.0
        for i in 1...40 {
            let t = CGFloat(i) / 40, mt = 1 - t
            let q = CGPoint(x: mt * mt * mt * c.0.x + 3 * mt * mt * t * c.1.x + 3 * mt * t * t * c.2.x + t * t * t * c.3.x,
                            y: mt * mt * mt * c.0.y + 3 * mt * mt * t * c.1.y + 3 * mt * t * t * c.2.y + t * t * t * c.3.y)
            total += hypot(q.x - last.x, q.y - last.y)
            last = q
        }
        return total
    }

    /// The figure moved to the middle (x = 450), its lead-in drawn out from far left and its
    /// tail replaced by a long, gently settling one that runs off far right. The figure's own
    /// strokes are untouched.
    private static func centered(_ segments: [Cubic], cx: CGFloat) -> [Cubic] {
        let dx = 450 - cx
        func m(_ q: CGPoint) -> CGPoint { p(q.x + dx, q.y) }
        var moved = segments.dropLast().map { (m($0.0), m($0.1), m($0.2), m($0.3)) }   // drop the old tail
        let start = moved[0].0
        let reach = centeredReach
        // lead-in: from far left, arriving with the original tangent (towards +150, +6)
        let lead: Cubic = (p(-reach, 392), p(-reach * 0.4, 392), p(start.x - 150, start.y - 6), start)
        moved.insert(lead, at: 0)
        // tail: leaves with the previous segment's tangent, then flattens out off the right edge
        let last = moved[moved.count - 1]
        let end = last.3
        let tx = end.x - last.2.x, ty = end.y - last.2.y
        let tail: Cubic = (end, p(end.x + tx * 0.8, end.y + ty * 0.8),
                           p(900 + reach * 0.5, 368), p(900 + reach, 362))
        moved.append(tail)
        return moved
    }

    private static let heartSamples = sample(heartSegments)
    private static let ringsSamples = sample(loopSegments(centers: [292, 452], cy: 228, r: 86))
    private static let loopsSamples = sample(loopSegments(centers: [246, 378, 510], cy: 262, r: 62))

    private static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    /// Shared ending: the long, settling tail out to the right.
    private static let tail: Cubic = (p(700, 382), p(790, 374), p(860, 350), p(900, 326))

    private static let heartSegments: [Cubic] = [
        // long lead-in from the left edge, reaching the tip heading up-right
        (p(0, 384), p(150, 390), p(270, 372), p(332, 330)),
        // (the heart is squashed to ~80% height around its tip so it sits as low as the
        //  rings and loops instead of towering over them)
        // up the right side (fuller lobe: drawn by hand, not by compass)
        (p(332, 330), p(396, 290), p(478, 237), p(470, 180)),
        // over the right lobe into the notch
        (p(470, 180), p(466, 108), p(365, 94), p(337.5, 150)),
        // the notch: a small round bend, not a point (bent glass can't make a sharp V;
        // the point read as a drawing, not a tube, Kaan 2026-12-08)
        (p(337.5, 150), p(335.5, 154), p(332.6, 154), p(330.5, 150)),
        // over the left lobe
        (p(330.5, 150), p(302, 96), p(204, 111), p(198, 183)),
        // down the left side, through the tip, crossing the lead-in
        (p(198, 183), p(190, 240), p(270, 290), p(332, 330)),
        (p(332, 330), p(398, 380), p(540, 398), p(700, 382)),
        tail,
    ]

    /// Cursive loops in a row: each one is entered from the lower left heading up-right,
    /// goes round counter-clockwise and leaves lower right, crossing its own entry.
    private static func loopSegments(centers: [CGFloat], cy: CGFloat, r: CGFloat) -> [Cubic] {
        var segments: [Cubic] = []
        var last = p(0, 384)
        for (i, cx) in centers.enumerated() {
            let entry = p(cx - 0.3 * r, cy + 1.05 * r)
            let exit = p(cx + 0.35 * r, cy + 1.05 * r)
            // approach: from the lead-in, or from the previous loop with a soft dip between
            if i == 0 {
                segments.append((last, p(150, 390), p(entry.x - 110, entry.y + 26), entry))
            } else {
                segments.append((last, p(last.x + 0.55 * r, last.y + 0.3 * r), p(entry.x - 0.55 * r, entry.y + 0.3 * r), entry))
            }
            segments.append((entry, p(cx + 0.5 * r, cy + 0.95 * r), p(cx + r, cy + 0.55 * r), p(cx + r, cy - 0.1 * r)))
            segments.append((p(cx + r, cy - 0.1 * r), p(cx + r, cy - 0.7 * r), p(cx + 0.55 * r, cy - r), p(cx - 0.05 * r, cy - r)))
            segments.append((p(cx - 0.05 * r, cy - r), p(cx - 0.6 * r, cy - r), p(cx - r, cy - 0.6 * r), p(cx - r, cy - 0.05 * r)))
            segments.append((p(cx - r, cy - 0.05 * r), p(cx - r, cy + 0.6 * r), p(cx - 0.45 * r, cy + 1.02 * r), exit))
            last = exit
        }
        segments.append((last, p(last.x + 80, last.y + 40), p(600, 392), p(700, 382)))
        segments.append(tail)
        return segments
    }

    private static func sample(_ segments: [Cubic], weights: [CGFloat]? = nil) -> [Sample] {
        var points: [CGPoint] = []
        var pointWeights: [CGFloat] = []
        for (index, (a, b, c, d)) in segments.enumerated() {
            let steps = 60
            for i in 0..<steps {
                pointWeights.append(weights?[index] ?? 1)
                let t = CGFloat(i) / CGFloat(steps), mt = 1 - t
                points.append(CGPoint(
                    x: mt * mt * mt * a.x + 3 * mt * mt * t * b.x + 3 * mt * t * t * c.x + t * t * t * d.x,
                    y: mt * mt * mt * a.y + 3 * mt * mt * t * b.y + 3 * mt * t * t * c.y + t * t * t * d.y))
            }
        }
        points.append(segments.last!.3)
        pointWeights.append(weights?.last ?? 1)

        // `s` is time along the write-in: arc length, scaled per segment by its weight, plus time
        // for turning. A hand slows into curves and hangs for a moment where the pen reverses
        // (the heart's notch), then runs out fast on the straights: that is what makes the
        // write-in read as handwriting instead of a line being revealed at constant speed.
        var lengths: [CGFloat] = [0]
        var lastAngle: CGFloat?
        for i in 1..<points.count {
            let dx = points[i].x - points[i - 1].x, dy = points[i].y - points[i - 1].y
            let step = hypot(dx, dy)
            var turn: CGFloat = 0
            if step > 0.0001 {
                let angle = atan2(dy, dx)
                if let lastAngle {
                    var d = abs(angle - lastAngle)
                    if d > .pi { d = 2 * .pi - d }
                    turn = d
                }
                lastAngle = angle
            }
            lengths.append(lengths[i - 1] + (step + turnCost * turn) * pointWeights[i - 1])
        }
        let total = lengths.last!

        return points.indices.map { i in
            let prev = points[max(i - 1, 0)], next = points[min(i + 1, points.count - 1)]
            let dx = next.x - prev.x, dy = next.y - prev.y
            let len = max(hypot(dx, dy), 0.0001)
            let s = lengths[i] / total
            let nib = hairline + (1 - hairline) * abs(sin(atan2(dy, dx) - nibAngle))
            let taper = smoothstep(0, 0.05, s) * smoothstep(1, 0.8, s)
            return Sample(point: points[i], s: s, normal: CGVector(dx: -dy / len, dy: dx / len), weight: nib * taper, taper: taper)
        }
    }

    private static func smoothstep(_ e0: CGFloat, _ e1: CGFloat, _ x: CGFloat) -> CGFloat {
        let t = min(max((x - e0) / (e1 - e0), 0), 1)
        return t * t * (3 - 2 * t)
    }

    /// Maps design-space points into `rect`, preserving aspect, centered.
    static func transform(for rect: CGRect) -> (CGPoint) -> CGPoint {
        let scale = min(rect.width / size.width, rect.height / size.height)
        let ox = rect.midX - size.width * scale / 2
        let oy = rect.midY - size.height * scale / 2
        return { CGPoint(x: ox + $0.x * scale, y: oy + $0.y * scale) }
    }

    /// Filled outline of the samples in [from, to]; `profile` (0…1 inside the window) shapes the width.
    func outline(in rect: CGRect, from: CGFloat, to: CGFloat, width: CGFloat, span: ThreadSpan = .standard,
                 uniform: Bool = false, profile: ((CGFloat) -> CGFloat)? = nil) -> Path {
        let visible = samples(span).filter { $0.s >= from && $0.s <= to }
        guard visible.count > 1 else { return Path() }
        let map = Self.transform(for: rect)
        var left: [CGPoint] = [], right: [CGPoint] = []
        left.reserveCapacity(visible.count)
        right.reserveCapacity(visible.count)
        for sample in visible {
            let p = map(sample.point)
            let shape = profile.map { $0((sample.s - from) / max(to - from, 0.0001)) } ?? 1
            let half = max((uniform ? sample.taper : sample.weight) * width / 2 * shape, 0.12)
            left.append(CGPoint(x: p.x + sample.normal.dx * half, y: p.y + sample.normal.dy * half))
            right.append(CGPoint(x: p.x - sample.normal.dx * half, y: p.y - sample.normal.dy * half))
        }
        // one closed outline: along the left edge, back along the right edge
        var path = Path()
        path.addLines(left + right.reversed())
        path.closeSubpath()
        return path
    }
}

// MARK: - Shapes

/// The stroke revealed up to `progress`. `width` is the widest point in screen points.
public struct ThreadStroke: Shape {
    let figure: ThreadFigure
    public var progress: CGFloat
    public var width: CGFloat
    var span: ThreadSpan = .standard
    /// One width all along (a glass tube) instead of the pen's thick and thin.
    var uniform = false

    public init(_ figure: ThreadFigure, progress: CGFloat = 1, width: CGFloat = 4.2, span: ThreadSpan = .standard,
                uniform: Bool = false) {
        self.figure = figure
        self.progress = progress
        self.width = width
        self.span = span
        self.uniform = uniform
    }

    public var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    public func path(in rect: CGRect) -> Path {
        figure.outline(in: rect, from: 0, to: progress, width: width, span: span, uniform: uniform)
    }
}

/// A stretch of the stroke, [from, to], in one width (a hairline of the thread drawn elsewhere,
/// e.g. behind the groups' intro).
public struct ThreadSegment: Shape {
    let figure: ThreadFigure
    public var from: CGFloat
    public var to: CGFloat
    public var width: CGFloat
    var span: ThreadSpan

    public init(_ figure: ThreadFigure, from: CGFloat = 0, to: CGFloat, width: CGFloat, span: ThreadSpan = .standard) {
        self.figure = figure; self.from = from; self.to = to; self.width = width; self.span = span
    }

    public var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(from, to) }
        set { from = newValue.first; to = newValue.second }
    }

    public func path(in rect: CGRect) -> Path {
        figure.outline(in: rect, from: max(0, from), to: min(1, to), width: width, span: span, uniform: true)
    }
}

/// A short, soft-edged highlight that travels along the stroke: light moving through the tube.
private struct ThreadGlint: Shape {
    let figure: ThreadFigure
    var head: CGFloat
    let length: CGFloat
    let width: CGFloat
    var span: ThreadSpan = .standard
    var uniform = false

    var animatableData: CGFloat {
        get { head }
        set { head = newValue }
    }

    func path(in rect: CGRect) -> Path {
        figure.outline(in: rect, from: head - length, to: head, width: width, span: span, uniform: uniform) { sin(.pi * $0) }
    }
}

/// The freshly written end of the stroke, still hot: brightest at the pen, cooling to the line's
/// own color over a short stretch behind it. Shortens and goes out as the pen lifts.
private struct HotHead: Shape {
    let figure: ThreadFigure
    var progress: CGFloat
    let length: CGFloat
    let width: CGFloat
    var span: ThreadSpan = .standard
    var uniform = false

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        guard progress > 0.005, progress < 1 else { return Path() }
        // the last stretch cools as the pen slows to a stop
        let fade = min(1, (1 - progress) / 0.06)
        let len = length * (0.35 + 0.65 * fade)
        return figure.outline(in: rect, from: max(0, progress - len), to: progress, width: width * fade,
                              span: span, uniform: uniform) { x in x * x * (3 - 2 * x) }
    }
}

/// A point of light riding the end of the stroke while it is written. Shrinks away at the end.
private struct PenTip: Shape {
    let figure: ThreadFigure
    var progress: CGFloat
    let radius: CGFloat
    var span: ThreadSpan = .standard

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        guard progress > 0.01, progress < 1,
              let sample = figure.samples(span).last(where: { $0.s <= progress }) else { return Path() }
        let p = ThreadFigure.transform(for: rect)(sample.point)
        let r = radius * max(0, min(1, (1 - progress) / 0.1))
        return Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
    }
}

// MARK: - The mark on screen

/// A figure written in light. While `isActive`, it writes itself in the first time
/// (a point of light leads the pen), switches on with a soft flicker, then stays alive:
/// a breathing halo and, every few seconds, light gliding through the stroke.
/// With `writesIn: false` it appears already lit (continuing from a previous screen).
public struct ThreadMark: View {
    let figure: ThreadFigure
    let writesIn: Bool
    let isActive: Bool
    let delay: Double
    let duration: Double
    let width: CGFloat
    let respondsToTouch: Bool
    let span: ThreadSpan
    /// Drawn as a glass tube: the stroke's body takes the light's color, with a thinner white-hot
    /// core down its middle (instead of a white line inside a colored glow). Reads as a real,
    /// saturated neon tube rather than a thin wire.
    let tube: Bool
    /// The camera's zoom on the mark (the first screen opens close on it). Goes into the line
    /// width and every glow, so a close-up is drawn at full quality, not scaled up as a picture.
    let zoom: CGFloat
    /// Tube only: the white-hot core, the gas and the pen burn brighter than the screen's white
    /// (HDR, iOS 26+), the way a real tube looks next to paper. Elsewhere it is the usual light.
    let hdr: Bool
    /// Tube only: deep, saturated glass and light (a real pink tube is hot pink, not pastel;
    /// the pastel read as an LED strip when big). Also used for the light it throws on the wall.
    let vivid: Bool

    @State private var progress: CGFloat = 0
    /// Extra light during a touch reaction (0 at rest).
    @State private var flash: Double = 0
    /// Bumped on every touch; drives the scale "beat".
    @State private var beats = 0
    @State private var lit: Double = 0.6
    @State private var halo: Double = 0
    @State private var glint: CGFloat = -0.2
    @State private var life: Task<Void, Never>?
    @Environment(\.neonTint) private var tint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let glintLength: CGFloat = 0.14
    /// false: no highlight runs through the stroke on its own (the first screen, Kaan: the eye
    /// followed it away from the words). A touch still sends one.
    private let glints: Bool

    /// The first, slow write-in (the opening of the app).
    public static let openingDuration: Double = 2.9
    /// How long before the write-in's end the sign switches on (its slow landing looks finished
    /// early, so waiting for the very end feels like a pause).
    private let switchOnLead: Double

    public init(_ figure: ThreadFigure, writesIn: Bool = true, isActive: Bool = true,
                delay: Double = 0.25, duration: Double = ThreadMark.openingDuration, width: CGFloat = 4.2,
                respondsToTouch: Bool = false, span: ThreadSpan = .standard, tube: Bool = false,
                glints: Bool = true, zoom: CGFloat = 1, hdr: Bool = false, vivid: Bool = false,
                switchOnLead: Double = 0.3) {
        self.switchOnLead = switchOnLead
        self.tube = tube
        self.vivid = vivid
        self.zoom = zoom
        self.hdr = hdr
        self.glints = glints
        self.span = span
        self.figure = figure
        self.writesIn = writesIn
        self.isActive = isActive
        self.delay = delay
        self.duration = duration
        self.width = width * zoom
        self.respondsToTouch = respondsToTouch
    }

    public var body: some View {
        Group {
            if tube { tubeLayers } else { inkLayers }
        }
        .aspectRatio(ThreadFigure.aspect, contentMode: .fit)
        .keyframeAnimator(initialValue: CGFloat(1), trigger: beats) { content, scale in
            content.scaleEffect(scale)
        } keyframes: { _ in
            // a heartbeat: big beat, small rebound, small beat, settle
            KeyframeTrack {
                CubicKeyframe(1.045, duration: 0.11)
                CubicKeyframe(0.995, duration: 0.13)
                CubicKeyframe(1.025, duration: 0.11)
                CubicKeyframe(1, duration: 0.4)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { if respondsToTouch, progress >= 1 { react() } }
        .onAppear {
            if isActive { activate() }
            // a still mark (e.g. an icon thumbnail) is simply shown lit
            else if !writesIn { progress = 1; lit = 1; halo = 1 }
        }
        .onChange(of: isActive) { _, active in
            if active { activate() } else { life?.cancel() }
        }
        .onDisappear { life?.cancel() }
        .accessibilityHidden(true)
    }

    /// The original look: a white line written by a calligraphy pen, inside a colored glow.
    private var inkLayers: some View {
        ZStack {
            ThreadStroke(figure, progress: 1, width: width * 7, span: span)
                .fill(tint.bloom.color)
                .blur(radius: 26)
                .opacity(0.13 * halo + 0.3 * flash)
            ThreadStroke(figure, progress: progress, width: width * 3.2, span: span)
                .fill(tint.bloom.color)
                .blur(radius: width * 2.4)
                .opacity(0.42 * lit)
            ThreadStroke(figure, progress: progress, width: width * 1.6, span: span)
                .fill(tint.glow.color)
                .blur(radius: width * 0.55)
                .opacity(0.65 * lit)
            ThreadStroke(figure, progress: progress, width: width, span: span)
                .fill(tint.core.color)
            hotHead(uniform: false)
            glints(uniform: false)
            penTip
        }
    }

    /// A real neon tube (2026-12-08, Kaan: the old one looked cheap). What makes it read as glass
    /// and light instead of a pink marker line:
    ///  - one width all along, like bent glass (only the two ends thin out), no pen thick-and-thin;
    ///  - saturated color in the glass, the gas white-hot only in a thin line down the middle;
    ///  - every glow is *added* light (plusLighter), so the halo brightens the dark wall
    ///    instead of laying a grey-pink haze over it.
    private var tubeLayers: some View {
        // vivid: the glass and its light pushed away from grey, the white-hot core left alone
        let light = vivid ? tint.bloom.saturated(1.45).color : tint.bloom.color
        let gas = vivid ? tint.glow.saturated(1.35).color : tint.glow.color
        return ZStack {
            // light thrown far around the room
            ThreadStroke(figure, progress: 1, width: width * 8, span: span, uniform: true)
                .fill(light)
                .blur(radius: 30 * zoom)
                .opacity(0.07 * halo + 0.3 * flash)
                .blendMode(.plusLighter)
            // the bright air right around the glass
            ThreadStroke(figure, progress: progress, width: width * 2.6, span: span, uniform: true)
                .fill(bright(light, 0.35))
                .blur(radius: width * 1.3)
                .opacity(0.5 * lit)
                .blendMode(.plusLighter)
            // the glass: deep color, soft-edged like a lit cylinder
            ThreadStroke(figure, progress: progress, width: width * 1.25, span: span, uniform: true)
                .fill(light)
                .blur(radius: width * 0.18)
                .opacity(min(1, 0.95 * lit))
            // the gas, brighter towards the middle
            ThreadStroke(figure, progress: progress, width: width * 0.8, span: span, uniform: true)
                .fill(bright(gas, 0.7))
                .blur(radius: width * 0.16)
                .opacity(min(1, lit))
            // white-hot core
            ThreadStroke(figure, progress: progress, width: width * 0.34, span: span, uniform: true)
                .fill(bright(tint.core.color, 1.4))
                .blur(radius: 0.3 * zoom)
                .opacity(min(1, lit))
            hotHead(uniform: true)
            glints(uniform: true)
            penTip
        }
        .allowedDynamicRange(hdr ? .high : nil)
    }

    /// A color pushed `stops` brighter than SDR white allows, when HDR is on and available.
    private func bright(_ color: Color, _ stops: Double) -> Color {
        guard hdr else { return color }
        if #available(iOS 26, macOS 26, *) { return color.exposureAdjust(stops) }
        return color
    }

    /// The hot, just-written stretch behind the pen (only while writing).
    private func hotHead(uniform: Bool) -> some View {
        ZStack {
            HotHead(figure: figure, progress: progress, length: 0.09, width: width * 3.2, span: span, uniform: uniform)
                .fill(tint.glow.color)
                .blur(radius: width * 1.4)
                .opacity(0.9)
                .blendMode(.plusLighter)
            HotHead(figure: figure, progress: progress, length: 0.06, width: width * (uniform ? 0.75 : 1.1), span: span, uniform: uniform)
                .fill(bright(Color.white, 1.4))
                .blur(radius: 0.4 * zoom)
                .opacity(0.9)
        }
    }

    private func glints(uniform: Bool) -> some View {
        ZStack {
            ThreadGlint(figure: figure, head: glint, length: Self.glintLength, width: width * 3.4, span: span, uniform: uniform)
                .fill(tint.glow.color)
                .blur(radius: width * 1.6)
                .opacity(uniform ? 0.7 : 0.95)
                .blendMode(uniform ? .plusLighter : .normal)
            ThreadGlint(figure: figure, head: glint, length: Self.glintLength, width: width * (uniform ? 0.9 : 1.35), span: span, uniform: uniform)
                .fill(Color.white)
                .blur(radius: 0.5 * zoom)
        }
    }

    private var penTip: some View {
        PenTip(figure: figure, progress: progress, radius: width * 1.05, span: span)
            .fill(bright(tint.core.color, 1.6))
            .shadow(color: tint.glow.color, radius: 5 * zoom)
            .shadow(color: tint.bloom.color.opacity(0.8), radius: 14 * zoom)
    }

    private func activate() {
        life?.cancel()
        if progress >= 1 || !writesIn || reduceMotion {
            progress = 1; lit = 1; halo = max(halo, 1)
            guard !reduceMotion else { return }
            life = Task { @MainActor in await keepAlive(firstPassAfter: 1.2) }
            return
        }
        withAnimation(.timingCurve(0.45, 0.05, 0.25, 1, duration: duration).delay(delay)) {
            progress = 1
        }
        life = Task { @MainActor in
            try? await Task.sleep(for: .seconds(max(0, delay + duration - switchOnLead)))
            guard !Task.isCancelled else { return }
            // the sign switching on: two quick dips, then steady
            for (value, ms) in [(1.0, 70), (0.5, 60), (1.0, 90), (0.75, 50), (1.0, 0)] {
                withAnimation(.linear(duration: 0.05)) { lit = value }
                if ms > 0 { try? await Task.sleep(for: .milliseconds(ms)) }
            }
            withAnimation(.easeOut(duration: 1.6)) { halo = 1 }
            Haptics.signature(for: figure)
            await keepAlive(firstPassAfter: 1.4)
        }
    }

    /// Touch: every mark answers the same way (a beat, a flash, light running through it);
    /// only the haptic is its own (heartbeat / clink / ripple).
    private func react() {
        Haptics.signature(for: figure)
        beats += 1
        withAnimation(.easeOut(duration: 0.12)) { flash = 1; lit = 1.35 }
        withAnimation(.easeOut(duration: 0.9).delay(0.14)) { flash = 0; lit = 1 }
        var reset = Transaction()
        reset.disablesAnimations = true
        withTransaction(reset) { glint = -0.05 }
        withAnimation(.timingCurve(0.3, 0, 0.3, 1, duration: 1.1)) { glint = 1 + Self.glintLength }
    }

    /// Once lit: the halo breathes slowly, and every few seconds a highlight runs the stroke.
    private func keepAlive(firstPassAfter: Double) async {
        withAnimation(.easeInOut(duration: 4.2).repeatForever(autoreverses: true)) { halo = 0.55 }
        guard glints else { return }
        try? await Task.sleep(for: .seconds(firstPassAfter))
        while !Task.isCancelled {
            var reset = Transaction()
            reset.disablesAnimations = true
            withTransaction(reset) { glint = -0.05 }
            withAnimation(.timingCurve(0.4, 0, 0.3, 1, duration: 2.4)) { glint = 1 + Self.glintLength }
            try? await Task.sleep(for: .seconds(2.4 + 5.5))
        }
    }
}

/// A short neon underline that marks the chosen word, in the current tint.
public struct NeonUnderline: View {
    @Environment(\.neonTint) private var tint
    public init() {}
    public var body: some View {
        Capsule()
            .fill(tint.mark.color)
            .frame(height: 2)
            .shadow(color: tint.glow.color, radius: 4)
            .shadow(color: tint.glow.color.opacity(0.75), radius: 11)
            .shadow(color: tint.bloom.color.opacity(0.45), radius: 28)
    }
}
