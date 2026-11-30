import SwiftUI
#if os(iOS)
import CoreMotion
#endif

/// The phone's tilt, smoothed, as -1...1 on each axis: lets layers drift a few points against
/// each other, the way iOS's own wallpaper does. One shared reader; it runs only while at least
/// one view uses `.parallax`, needs no permission, and stays still with Reduce Motion.
@MainActor @Observable
public final class Tilt {
    public static let shared = Tilt()
    public private(set) var x: CGFloat = 0
    public private(set) var y: CGFloat = 0

    #if os(iOS)
    private let manager = CMMotionManager()
    #endif
    private var users = 0
    private var origin: (pitch: Double, roll: Double)?

    func retain() {
        users += 1
        guard users == 1 else { return }
        #if os(iOS)
        guard manager.isDeviceMotionAvailable else { return }
        origin = nil
        manager.deviceMotionUpdateInterval = 1.0 / 40
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let a = motion?.attitude else { return }
            // relative to how the phone was held when the screen appeared
            if self.origin == nil { self.origin = (a.pitch, a.roll) }
            let o = self.origin!
            let tx = CGFloat(max(-1, min(1, (a.roll - o.roll) / 0.35)))
            let ty = CGFloat(max(-1, min(1, (a.pitch - o.pitch) / 0.35)))
            // low-pass: slow, heavy, never jittery
            self.x += (tx - self.x) * 0.08
            self.y += (ty - self.y) * 0.08
        }
        #endif
    }

    func release() {
        users = max(users - 1, 0)
        guard users == 0 else { return }
        #if os(iOS)
        manager.stopDeviceMotionUpdates()
        #endif
        x = 0; y = 0
    }
}

private struct ParallaxModifier: ViewModifier {
    let depth: CGFloat
    @State private var tilt = Tilt.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .offset(x: reduceMotion ? 0 : tilt.x * depth, y: reduceMotion ? 0 : tilt.y * depth)
            .onAppear { tilt.retain() }
            .onDisappear { tilt.release() }
    }
}

public extension View {
    /// Drifts with the phone's tilt by up to `depth` points. Positive = moves with the tilt
    /// (near layers), negative = against it (far layers).
    func parallax(_ depth: CGFloat) -> some View { modifier(ParallaxModifier(depth: depth)) }
}
