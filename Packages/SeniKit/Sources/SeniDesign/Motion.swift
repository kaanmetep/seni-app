import SwiftUI

/// Motion rules: slow, soft, nothing bounces. Content rises in with a little blur,
/// screens leave by dissolving.
public enum Motion {
    /// The house curve (cubic-bezier .2,.75,.2,1).
    public static func ease(_ duration: Double = 1.0) -> Animation {
        .timingCurve(0.2, 0.75, 0.2, 1, duration: duration)
    }

    /// Delay between staggered items.
    public static let stagger: Double = 0.08

    /// Screen-to-screen transition: the old screen dissolves with blur; the new screen's
    /// own elements rise in via `.rise()`.
    public static var screen: AnyTransition {
        .asymmetric(
            insertion: .opacity.animation(.linear(duration: 0.01)),
            removal: .modifier(active: Dissolve(amount: 1), identity: Dissolve(amount: 0))
        )
    }
}

private struct Dissolve: ViewModifier {
    let amount: Double
    func body(content: Content) -> some View {
        content.opacity(1 - amount).blur(radius: 8 * amount)
    }
}

/// How an element enters: it fades up into place while coming into focus.
public struct Entrance: Sendable {
    public var duration: Double
    public var distance: CGFloat
    public var blur: CGFloat
    public var stagger: Double

    public init(duration: Double, distance: CGFloat, blur: CGFloat, stagger: Double = Motion.stagger) {
        self.duration = duration
        self.distance = distance
        self.blur = blur
        self.stagger = stagger
    }

    /// The house entrance, used everywhere (a slower 1.6 s variant was tried for the opening
    /// and felt sluggish).
    public static let standard = Entrance(duration: 1.0, distance: 12, blur: 5, stagger: Motion.stagger)

    /// Something large coming up from below (the phone on "İşte köşeniz."): slower, travels further.
    public static let phone = Entrance(duration: 1.4, distance: 70, blur: 4, stagger: Motion.stagger)
}

/// Fades an element up into place after `delay`. Respects Reduce Motion.
/// Not tappable until it has (mostly) arrived: a half-visible button can't be pressed.
private struct Rise: ViewModifier {
    let delay: Double
    let entrance: Entrance
    @State private var shown = false
    @State private var arrived = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : entrance.distance)
            .blur(radius: shown || reduceMotion ? 0 : entrance.blur)
            .allowsHitTesting(arrived)
            .onAppear {
                withAnimation(Motion.ease(entrance.duration).delay(delay)) { shown = true }
            }
            .task {
                // the house curve is ~90% of the way there at 45% of its duration
                try? await Task.sleep(for: .seconds(delay + entrance.duration * 0.45))
                arrived = true
            }
    }
}

public extension View {
    /// Staggered entrance. `order` 0, 1, 2… multiplies the entrance's stagger, after `base` seconds.
    func rise(_ order: Int = 0, base: Double = 0, _ entrance: Entrance = .standard) -> some View {
        modifier(Rise(delay: base + Double(order) * entrance.stagger, entrance: entrance))
    }
}
