import CoreText
import SwiftUI

/// The "seni" wordmark: Libre Caslon Text Bold, drawn from the font's own glyph outlines,
/// with the dot of the i replaced by a small heart in the current neon tint.
///
/// Pieces (each can be removed alone):
///   - the heart itself (shape + position from the real dot's bounds)
///   - lighting up: with `lightsAt`, the heart starts in ink and switches on like the sign
///     (two quick dips), then beats once (lub-dub). Without it, it is simply lit.
///   - a slow breathing glow while lit
///   - touch: a beat, a flash of light and a soft haptic
public struct Wordmark: View {
    let size: CGFloat
    let lightsAt: Double?

    /// 0 = ink, 1 = neon.
    @State private var lit: Double
    /// Extra light during a beat (0 at rest).
    @State private var flash: Double = 0
    @State private var breath: Double = 1
    @State private var beats = 0
    @State private var life: Task<Void, Never>?
    @Environment(\.neonTint) private var tint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// - Parameters:
    ///   - size: font size in points.
    ///   - lightsAt: seconds after appearing when the heart switches on; `nil` = already lit.
    public init(size: CGFloat = 21, lightsAt: Double? = nil) {
        self.size = size
        self.lightsAt = lightsAt
        _lit = State(initialValue: lightsAt == nil ? 1 : 0)
    }

    public var body: some View {
        let glyphs = WordmarkGlyphs.make(size: size)
        let heart = glyphs.heartRect
        ZStack(alignment: .topLeading) {
            GlyphShape(path: glyphs.letters).fill(Palette.ink)
            heartView(in: heart)
        }
        .frame(width: glyphs.bounds.width, height: glyphs.bounds.height, alignment: .topLeading)
        .contentShape(Rectangle().inset(by: -10))
        .onTapGesture { if lit >= 1 { beat(haptic: true) } }
        .onAppear(perform: start)
        .onDisappear { life?.cancel() }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: "seni"))
    }

    private func heartView(in rect: CGRect) -> some View {
        ZStack {
            // ink heart (before it lights)
            HeartShape()
                .fill(Palette.ink)
                .opacity(1 - min(lit, 1))
            // neon heart
            ZStack {
                HeartShape().fill(tint.mark.color)
                HeartShape().fill(tint.core.color).opacity(0.25 + 0.5 * flash)
            }
                .shadow(color: tint.glow.color.opacity(0.9 * min(lit, 1.2)), radius: rect.width * 0.35)
                .shadow(color: tint.bloom.color.opacity(0.55 * min(lit, 1.2) * (0.7 + 0.3 * breath)), radius: rect.width * 1.1)
                .opacity(min(lit, 1))
        }
        .frame(width: rect.width, height: rect.height)
        // wide, soft light around it (a background, so it never changes the heart's size)
        .background {
            HeartShape()
                .fill(tint.bloom.color)
                .frame(width: rect.width * 2.4, height: rect.height * 2.4)
                .blur(radius: rect.width * 0.9)
                .opacity(lit * (0.32 * breath + 0.55 * flash))
        }
        .keyframeAnimator(initialValue: CGFloat(1), trigger: beats) { content, scale in
            content.scaleEffect(scale)
        } keyframes: { _ in
            // lub-dub, a little stronger than the big mark's because the heart is tiny
            KeyframeTrack {
                CubicKeyframe(1.24, duration: 0.11)
                CubicKeyframe(0.98, duration: 0.14)
                CubicKeyframe(1.12, duration: 0.11)
                CubicKeyframe(1, duration: 0.5)
            }
        }
        .offset(x: rect.minX, y: rect.minY)
        .allowsHitTesting(false)
    }

    private func start() {
        life?.cancel()
        guard !reduceMotion else { lit = 1; return }
        life = Task { @MainActor in
            if let lightsAt, lit < 1 {
                try? await Task.sleep(for: .seconds(lightsAt))
                guard !Task.isCancelled else { return }
                // switches on like the sign: two quick dips, then steady
                for (value, ms) in [(1.0, 70), (0.35, 60), (1.0, 90), (0.6, 50), (1.0, 0)] {
                    withAnimation(.linear(duration: 0.05)) { lit = value }
                    if ms > 0 { try? await Task.sleep(for: .milliseconds(ms)) }
                }
                try? await Task.sleep(for: .milliseconds(120))
                guard !Task.isCancelled else { return }
                beat(haptic: false)
                try? await Task.sleep(for: .seconds(1.2))
            }
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 4.2).repeatForever(autoreverses: true)) { breath = 0.45 }
        }
    }

    private func beat(haptic: Bool) {
        if haptic { Haptics.softBeat() }
        beats += 1
        withAnimation(.easeOut(duration: 0.12)) { flash = 1 }
        withAnimation(.easeOut(duration: 1.0).delay(0.16)) { flash = 0 }
    }
}

// MARK: - Geometry

private struct GlyphShape: Shape {
    let path: Path
    func path(in rect: CGRect) -> Path { path }
}

/// A plump little heart with a soft point, filling its rect.
struct HeartShape: Shape {
    func path(in r: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height) }
        var path = Path()
        path.move(to: p(0.5, 1))
        path.addCurve(to: p(0, 0.33), control1: p(0.36, 0.87), control2: p(0, 0.63))
        path.addCurve(to: p(0.28, 0), control1: p(0, 0.13), control2: p(0.13, 0))
        path.addCurve(to: p(0.5, 0.18), control1: p(0.4, 0), control2: p(0.47, 0.08))
        path.addCurve(to: p(0.72, 0), control1: p(0.53, 0.08), control2: p(0.6, 0))
        path.addCurve(to: p(1, 0.33), control1: p(0.87, 0), control2: p(1, 0.13))
        path.addCurve(to: p(0.5, 1), control1: p(1, 0.63), control2: p(0.64, 0.87))
        path.closeSubpath()
        return path
    }
}

/// "seni" laid out by CoreText, as outlines in a top-left-origin box (ascent + descent tall,
/// like a one-line Text), with the i's dot taken out and its bounds kept.
struct WordmarkGlyphs {
    let letters: Path
    let dot: CGRect
    let bounds: CGSize

    /// The heart: a touch wider than the dot (a heart reads smaller than a circle), centred on
    /// it; its point sits a little above the dot's bottom so the gap over the stem stays open.
    var heartRect: CGRect {
        let w = dot.width * 1.36
        let h = w * 0.9
        let bottom = dot.maxY - dot.height * 0.04
        return CGRect(x: dot.midX - w / 2, y: bottom - h, width: w, height: h)
    }

    @MainActor private static var cache: [CGFloat: WordmarkGlyphs] = [:]

    @MainActor static func make(size: CGFloat) -> WordmarkGlyphs {
        if let hit = cache[size] { return hit }
        let made = build(size: size)
        cache[size] = made
        return made
    }

    private static func build(size: CGFloat) -> WordmarkGlyphs {
        let font = CTFontCreateWithName("LibreCaslonText-Bold" as CFString, size, nil)
        let text = NSAttributedString(string: "seni", attributes: [.init(kCTFontAttributeName as String): font])
        let line = CTLineCreateWithAttributedString(text)
        var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
        let width = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))

        var letters = Path()
        var dot = CGRect.zero
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            var indices = [CFIndex](repeating: 0, count: count)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &positions)
            CTRunGetStringIndices(run, CFRange(), &indices)
            for k in 0..<count {
                guard let outline = CTFontCreatePathForGlyph(font, glyphs[k], nil) else { continue }
                // font space (y up, baseline 0) → box space (y down, baseline at ascent)
                let flip = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: positions[k].x, ty: ascent - positions[k].y)
                if indices[k] == 3 {
                    // the i: stem and dot are separate contours; the dot is the one highest up
                    let parts = outline.componentsSeparated()
                    let top = parts.max { $0.boundingBox.minY < $1.boundingBox.minY }
                    for part in parts {
                        if part === top { dot = part.boundingBox.applying(flip) }
                        else { letters.addPath(Path(part), transform: flip) }
                    }
                } else {
                    letters.addPath(Path(outline), transform: flip)
                }
            }
        }
        return WordmarkGlyphs(letters: letters, dot: dot, bounds: CGSize(width: width, height: ascent + descent))
    }
}
