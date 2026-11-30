import SwiftUI

/// A few specks of dust drifting up through the light, like in a dim room lit by a neon sign.
/// Deliberately sparse and faint: felt more than seen. Colored by the current tint.
public struct LightMotes: View {
    @Environment(\.neonTint) private var tint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Mote {
        let x: CGFloat        // 0…1 across
        let speed: CGFloat    // fraction of height per second
        let phase: Double     // offsets life + sway
        let size: CGFloat
        let sway: CGFloat
    }

    // lower left, in the pink light, under the words: they drift up and fade before reaching the choices
    private static let motes: [Mote] = [
        Mote(x: 0.38, speed: 0.012, phase: 0.0, size: 1.8, sway: 10),
        Mote(x: 0.26, speed: 0.009, phase: 2.7, size: 1.3, sway: 12),
        Mote(x: 0.12, speed: 0.014, phase: 5.1, size: 1.1, sway: 8),
        Mote(x: 0.31, speed: 0.011, phase: 7.9, size: 2.2, sway: 11),
        Mote(x: 0.07, speed: 0.008, phase: 3.6, size: 1.4, sway: 9),
        Mote(x: 0.19, speed: 0.016, phase: 9.4, size: 1.6, sway: 9),
    ]

    public init() {}

    public var body: some View {
        if reduceMotion {
            EmptyView()
        } else {
            TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                Canvas { ctx, size in
                    let rise = size.height * 0.27   // only the bottom third: they never reach the choices
                    for mote in Self.motes {
                        let travel = Double(rise / size.height) / Double(mote.speed)   // seconds per climb
                        let life = ((t + mote.phase * travel / 10).truncatingRemainder(dividingBy: travel)) / travel
                        let y = size.height - CGFloat(life) * rise
                        let x = mote.x * size.width + sin(t * 0.35 + mote.phase) * mote.sway
                        // fade in at the bottom, out near the top
                        let alpha = sin(.pi * life) * 0.55
                        let r = mote.size
                        var glow = ctx
                        glow.addFilter(.blur(radius: r * 1.6))
                        glow.fill(Path(ellipseIn: CGRect(x: x - r * 2, y: y - r * 2, width: r * 4, height: r * 4)),
                                  with: .color(tint.glow.color.opacity(alpha * 0.6)))
                        ctx.fill(Path(ellipseIn: CGRect(x: x - r / 2, y: y - r / 2, width: r, height: r)),
                                 with: .color(tint.core.color.opacity(alpha)))
                    }
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }
}

/// A small breathing dot that says "live".
public struct LiveDot: View {
    @Environment(\.neonTint) private var tint
    @State private var on = false

    public init() {}

    public var body: some View {
        Circle()
            .fill(tint.mark.color)
            .frame(width: 6, height: 6)
            .shadow(color: tint.glow.color, radius: on ? 5 : 2)
            .opacity(on ? 1 : 0.55)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { on = true }
            }
    }
}
