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
    }

    public static let rose = NeonTint(core: RGB(0xFFF5F0), glow: RGB(0xFF9EC0), bloom: RGB(0xFF6FA6), mark: RGB(0xFFB3CB))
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

/// The marks are all written with the same pen in one stroke: a thread comes in from
/// the left edge, writes a figure, crosses itself and runs out to the right.
/// Same design space, same lead-in and tail, so they can cross-fade into each other.
///   heart  → partner
///   rings  → best friend (two linked loops)
///   loops  → friend group (three small loops)
public enum ThreadFigure: Sendable, CaseIterable {
    case heart, rings, loops

    public static let size = CGSize(width: 900, height: 420)
    public static var aspect: CGFloat { size.width / size.height }

    /// Pen held at about -35°: strokes running along this angle are thin, across it thick.
    static let nibAngle: CGFloat = -0.62
    /// Thinnest part of the stroke as a fraction of the widest.
    static let hairline: CGFloat = 0.32

    struct Sample {
        let point: CGPoint
        /// 0…1 along the stroke.
        let s: CGFloat
        /// Unit normal (left side of travel).
        let normal: CGVector
        /// 0…1 width factor (nib + end tapers).
        let weight: CGFloat
    }

    typealias Cubic = (CGPoint, CGPoint, CGPoint, CGPoint)

    var samples: [Sample] {
        switch self {
        case .heart: Self.heartSamples
        case .rings: Self.ringsSamples
        case .loops: Self.loopsSamples
        }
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
        (p(470, 180), p(466, 108), p(364, 95), p(334, 157)),
        // over the left lobe
        (p(334, 157), p(302, 96), p(204, 111), p(198, 183)),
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

    private static func sample(_ segments: [Cubic]) -> [Sample] {
        var points: [CGPoint] = []
        for (a, b, c, d) in segments {
            let steps = 60
            for i in 0..<steps {
                let t = CGFloat(i) / CGFloat(steps), mt = 1 - t
                points.append(CGPoint(
                    x: mt * mt * mt * a.x + 3 * mt * mt * t * b.x + 3 * mt * t * t * c.x + t * t * t * d.x,
                    y: mt * mt * mt * a.y + 3 * mt * mt * t * b.y + 3 * mt * t * t * c.y + t * t * t * d.y))
            }
        }
        points.append(segments.last!.3)

        var lengths: [CGFloat] = [0]
        for i in 1..<points.count {
            lengths.append(lengths[i - 1] + hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y))
        }
        let total = lengths.last!

        return points.indices.map { i in
            let prev = points[max(i - 1, 0)], next = points[min(i + 1, points.count - 1)]
            let dx = next.x - prev.x, dy = next.y - prev.y
            let len = max(hypot(dx, dy), 0.0001)
            let s = lengths[i] / total
            let nib = hairline + (1 - hairline) * abs(sin(atan2(dy, dx) - nibAngle))
            let taper = smoothstep(0, 0.05, s) * smoothstep(1, 0.8, s)
            return Sample(point: points[i], s: s, normal: CGVector(dx: -dy / len, dy: dx / len), weight: nib * taper)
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
    func outline(in rect: CGRect, from: CGFloat, to: CGFloat, width: CGFloat,
                 profile: ((CGFloat) -> CGFloat)? = nil) -> Path {
        let visible = samples.filter { $0.s >= from && $0.s <= to }
        guard visible.count > 1 else { return Path() }
        let map = Self.transform(for: rect)
        var left: [CGPoint] = [], right: [CGPoint] = []
        left.reserveCapacity(visible.count)
        right.reserveCapacity(visible.count)
        for sample in visible {
            let p = map(sample.point)
            let shape = profile.map { $0((sample.s - from) / max(to - from, 0.0001)) } ?? 1
            let half = max(sample.weight * width / 2 * shape, 0.12)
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

    public init(_ figure: ThreadFigure, progress: CGFloat = 1, width: CGFloat = 4.2) {
        self.figure = figure
        self.progress = progress
        self.width = width
    }

    public var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    public func path(in rect: CGRect) -> Path {
        figure.outline(in: rect, from: 0, to: progress, width: width)
    }
}

/// A short, soft-edged highlight that travels along the stroke: light moving through the tube.
private struct ThreadGlint: Shape {
    let figure: ThreadFigure
    var head: CGFloat
    let length: CGFloat
    let width: CGFloat

    var animatableData: CGFloat {
        get { head }
        set { head = newValue }
    }

    func path(in rect: CGRect) -> Path {
        figure.outline(in: rect, from: head - length, to: head, width: width) { sin(.pi * $0) }
    }
}

/// A point of light riding the end of the stroke while it is written. Shrinks away at the end.
private struct PenTip: Shape {
    let figure: ThreadFigure
    var progress: CGFloat
    let radius: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        guard progress > 0.01, progress < 1,
              let sample = figure.samples.last(where: { $0.s <= progress }) else { return Path() }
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

    /// The first, slow write-in (the opening of the app).
    public static let openingDuration: Double = 2.9

    public init(_ figure: ThreadFigure, writesIn: Bool = true, isActive: Bool = true,
                delay: Double = 0.25, duration: Double = ThreadMark.openingDuration, width: CGFloat = 4.2,
                respondsToTouch: Bool = false) {
        self.figure = figure
        self.writesIn = writesIn
        self.isActive = isActive
        self.delay = delay
        self.duration = duration
        self.width = width
        self.respondsToTouch = respondsToTouch
    }

    public var body: some View {
        ZStack {
            ThreadStroke(figure, progress: 1, width: width * 7)
                .fill(tint.bloom.color)
                .blur(radius: 26)
                .opacity(0.13 * halo + 0.3 * flash)
            ThreadStroke(figure, progress: progress, width: width * 3.2)
                .fill(tint.bloom.color)
                .blur(radius: width * 2.4)
                .opacity(0.42 * lit)
            ThreadStroke(figure, progress: progress, width: width * 1.6)
                .fill(tint.glow.color)
                .blur(radius: width * 0.55)
                .opacity(0.65 * lit)
            ThreadStroke(figure, progress: progress, width: width)
                .fill(tint.core.color)
            ThreadGlint(figure: figure, head: glint, length: Self.glintLength, width: width * 3.4)
                .fill(tint.glow.color)
                .blur(radius: width * 1.6)
                .opacity(0.95)
            ThreadGlint(figure: figure, head: glint, length: Self.glintLength, width: width * 1.35)
                .fill(Color.white)
                .blur(radius: 0.5)
            PenTip(figure: figure, progress: progress, radius: width * 1.05)
                .fill(tint.core.color)
                .shadow(color: tint.glow.color, radius: 5)
                .shadow(color: tint.bloom.color.opacity(0.8), radius: 14)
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
            try? await Task.sleep(for: .seconds(delay + duration - 0.3))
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
