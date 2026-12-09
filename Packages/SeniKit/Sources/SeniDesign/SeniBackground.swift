import SwiftUI

/// The app's backdrop: aged black, a soft light (in the current neon tint) leaking in from the bottom-left
/// that breathes very slowly, and a fine film grain on top of everything.
public struct SeniBackground: View {
    @State private var breathe = false
    @Environment(\.neonTint) private var tint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 1 = the usual leak. Lower where something else on the screen is the light (the first screen's mark).
    private let strength: Double

    public init(strength: Double = 1) { self.strength = strength }

    public var body: some View {
        ZStack {
            Palette.background

            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                ZStack {
                    // tight, bright source just off-screen
                    Ellipse()
                        .fill(tint.glow.color.opacity(0.55))
                        .frame(width: w * 1.05, height: h * 0.30)
                        .position(x: -w * 0.04, y: h * 1.03)
                        .blur(radius: 60)
                    // wider wash
                    Ellipse()
                        .fill(tint.bloom.color.opacity(0.30))
                        .frame(width: w * 1.9, height: h * 0.6)
                        .position(x: 0, y: h * 1.06)
                        .blur(radius: 90)
                }
                .opacity((breathe ? 0.78 : 1) * strength)
            }
        }
        .ignoresSafeArea()
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 4.5).repeatForever(autoreverses: true)) { breathe = true }
        }
    }
}

/// Fine film grain. Put it as the top-most overlay of a screen.
public struct Grain: View {
    public init() {}
    public var body: some View {
        Image("grain", bundle: .module)
            .resizable(resizingMode: .tile)
            .blendMode(.screen)
            .opacity(0.09)
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }
}
