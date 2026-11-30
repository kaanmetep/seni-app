import SwiftUI

/// Small pieces for illustrated scenes (onboarding feature intros, later empty states).

/// A notification-like card: the app's mark, a name, a line, a time.
public struct NoteCard: View {
    let name: String
    let text: String
    let time: String
    let figure: ThreadFigure

    public init(name: String, text: String, time: String, figure: ThreadFigure = .heart) {
        self.name = name
        self.text = text
        self.time = time
        self.figure = figure
    }

    public var body: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Palette.background)
                .overlay {
                    ThreadMark(figure, writesIn: false, isActive: false, width: 1.4)
                        .frame(width: 44)
                }
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                .frame(width: 30, height: 30)
            VStack(alignment: .leading, spacing: 1) {
                HStack {
                    Text(verbatim: name).font(.system(size: 12.5, weight: .semibold))
                    Spacer(minLength: 6)
                    Text(verbatim: time).font(.system(size: 10.5)).foregroundStyle(Palette.mute)
                }
                Text(verbatim: text)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Palette.ink.opacity(0.85))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(Palette.ink)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(hex: 0x231D1F).opacity(0.96))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Palette.ink.opacity(0.08)))
                .shadow(color: .black.opacity(0.45), radius: 14, y: 8)
        )
    }
}

/// A big serif number that counts up from zero when it appears, with a neon underline.
public struct CountUpNumber: View {
    let target: Int
    let suffix: String?
    let delay: Double

    @State private var value = 0

    public init(_ target: Int, suffix: String? = nil, delay: Double = 0) {
        self.target = target
        self.suffix = suffix
        self.delay = delay
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("\(value)")
                .font(Typography.serif(64))
                .tracking(-2.2)
                .foregroundStyle(Palette.ink)
                .contentTransition(.numericText(value: Double(value)))
                .monospacedDigit()
            if let suffix {
                Text(verbatim: suffix)
                    .font(Typography.serifRegular(20))
                    .foregroundStyle(Palette.mute)
            }
        }
        .overlay(alignment: .bottomLeading) {
            NeonUnderline()
                .frame(width: 70)
                .offset(y: 6)
        }
        .task {
            try? await Task.sleep(for: .seconds(delay))
            // a few rolling steps up to the target, slowing at the end
            let steps = [0.18, 0.42, 0.66, 0.84, 0.94, 1.0]
            for f in steps {
                withAnimation(.smooth(duration: 0.28)) { value = Int((Double(target) * f).rounded()) }
                try? await Task.sleep(for: .milliseconds(150))
            }
        }
    }
}

/// Like CountUpNumber, but for a fixed score such as "7 · 4" (no counting).
public struct ScoreNumber: View {
    let left: Int
    let right: Int

    public init(_ left: Int, _ right: Int) {
        self.left = left
        self.right = right
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(left)").font(Typography.serif(64)).tracking(-2).foregroundStyle(Palette.ink)
            Text(verbatim: "·").font(Typography.serif(40)).foregroundStyle(Palette.faint)
            Text("\(right)").font(Typography.serif(64)).tracking(-2).foregroundStyle(Palette.ink.opacity(0.45))
        }
        .overlay(alignment: .bottomLeading) {
            NeonUnderline().frame(width: 44).offset(y: 6)
        }
    }
}

/// A soft, slightly wavy thread of light that separates scenes. It writes itself in, and a
/// small cloud of glittering dust travels with its tip (specks live only a moment, so the
/// cloud stays at the tip instead of trailing along the line).
public struct ThreadDivider: View {
    let delay: Double
    let duration: Double

    @State private var start: Date?
    @State private var finished = false
    @Environment(\.neonTint) private var tint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Time after the line completes for the last of the dust to fade.
    private static let dustLife: Double = 0.45
    private static let specks = 72

    public init(delay: Double = 0, duration: Double = 1.45) {
        self.delay = delay
        self.duration = duration
    }

    public var body: some View {
        TimelineView(.animation(paused: finished || start == nil)) { timeline in
            Canvas { ctx, size in
                draw(in: &ctx, size: size, now: timeline.date)
            }
        }
        .frame(height: 30)
        .padding(.vertical, -8)
        .task {
            if reduceMotion { start = .distantPast; finished = true; return }
            try? await Task.sleep(for: .seconds(delay))
            start = .now
            try? await Task.sleep(for: .seconds(duration + Self.dustLife + 0.1))
            finished = true
        }
        .accessibilityHidden(true)
    }

    // MARK: Drawing

    private func y(_ x: CGFloat, _ size: CGSize) -> CGFloat {
        size.height / 2 - size.height * 0.09 * sin(2 * .pi * x / size.width)
    }

    /// Ease in-out on the draw so the tip glides.
    private func eased(_ t: Double) -> Double {
        let t = min(max(t, 0), 1)
        return t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2
    }

    /// Fades the thread in at the ends, like the old gradient mask.
    private func edgeFade(_ s: CGFloat) -> Double {
        Double(min(1, s / 0.2, (1 - s) / 0.2))
    }

    private func draw(in ctx: inout GraphicsContext, size: CGSize, now: Date) {
        guard let start else { return }
        let elapsed = now.timeIntervalSince(start)
        let progress = CGFloat(finished ? 1 : eased(elapsed / duration))
        guard progress > 0 else { return }

        // the thread, in short segments so its ends can fade
        let steps = 90
        let drawn = Int(CGFloat(steps) * progress)
        if drawn > 0 {
            for i in 0..<drawn {
                let s0 = CGFloat(i) / CGFloat(steps), s1 = CGFloat(i + 1) / CGFloat(steps)
                var seg = Path()
                seg.move(to: CGPoint(x: s0 * size.width, y: y(s0 * size.width, size)))
                seg.addLine(to: CGPoint(x: s1 * size.width, y: y(s1 * size.width, size)))
                let a = edgeFade((s0 + s1) / 2)
                var glow = ctx
                glow.addFilter(.blur(radius: 3))
                glow.stroke(seg, with: .color(tint.bloom.color.opacity(0.35 * a)), lineWidth: 3)
                ctx.stroke(seg, with: .color(tint.glow.color.opacity(0.6 * a)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            }
        }

        // a small cloud of glittering dust that rides the tip: specks are shown only within a
        // short distance behind it (so it never trails along the line, whatever the speed)
        guard !finished else { return }
        let reach: CGFloat = 0.1
        let endFade = progress < 1 ? 1 : max(0, 1 - (elapsed - duration) / 0.45)
        for i in 0..<Self.specks {
            let s = (CGFloat(i) + 0.5) / CGFloat(Self.specks)
            let behind = progress - s
            guard behind >= 0, behind < reach else { continue }
            let life = Double(behind / reach)                 // 0 at the tip → 1 at the cloud's tail
            let seed = Double(i) * 12.9898
            let jitterX = CGFloat(sin(seed) * 5)
            let drift = CGFloat(4 + (sin(seed * 1.7) + 1) * 5) * CGFloat(life)
            let side: CGFloat = i.isMultiple(of: 2) ? -1 : 1
            let x = s * size.width + jitterX
            let py = y(s * size.width, size) - drift * side * 0.6 - drift * 0.5
            let r = CGFloat(0.7 + (sin(seed * 2.3) + 1) * 0.75)
            let twinkle = 0.65 + 0.35 * sin(elapsed * 18 + seed)
            let alpha = pow(1 - life, 1.1) * twinkle * edgeFade(s) * endFade
            var glow = ctx
            glow.addFilter(.blur(radius: r * 3))
            glow.fill(Path(ellipseIn: CGRect(x: x - r * 3.4, y: py - r * 3.4, width: r * 6.8, height: r * 6.8)),
                      with: .color(tint.glow.color.opacity(alpha * 0.7)))
            ctx.fill(Path(ellipseIn: CGRect(x: x - r / 2, y: py - r / 2, width: r, height: r)),
                     with: .color(tint.core.color.opacity(alpha)))
        }

        // the bright tip while drawing
        if progress < 1 {
            let tip = CGPoint(x: progress * size.width, y: y(progress * size.width, size))
            var glow = ctx
            glow.addFilter(.blur(radius: 5))
            glow.fill(Path(ellipseIn: CGRect(x: tip.x - 6, y: tip.y - 6, width: 12, height: 12)),
                      with: .color(tint.glow.color.opacity(0.7 * edgeFade(progress))))
            ctx.fill(Path(ellipseIn: CGRect(x: tip.x - 1.6, y: tip.y - 1.6, width: 3.2, height: 3.2)),
                     with: .color(tint.core.color.opacity(edgeFade(progress))))
        }
    }
}
