import SwiftUI

/// Text that, when its string changes, rolls to the new one letter by letter: the old letters
/// lift a little and melt into a soft blur, the new ones rise from just below and come into
/// focus, a wave running left to right (~0.9 s). No color or brightness change, so it stays as
/// quiet as the text itself. Built for the faint background pieces of the first screen.
///
/// - Per-glyph drawing needs iOS 18 (`TextRenderer`); on iOS 17 and with Reduce Motion it is a
///   plain crossfade.
/// - Digits are monospaced, so numbers keep their width.
/// - Font and color come from the environment, like `Text`.
public struct RollText: View {
    /// How big the move is: `.quiet` for small background text, `.title` for a headline word.
    public struct Style: Sendable {
        public var duration: Double
        /// Travel, as a share of the glyph's height.
        public var rise: CGFloat
        public var blur: CGFloat
        /// Share of the timeline the left-to-right wave takes.
        public var spread: Double
        /// Monospaced digits (numbers keep their width). Off for words: in the serif it also
        /// widens the period ("ekranında ." with a gap).
        public var tabular: Bool

        public static let quiet = Style(duration: 0.95, rise: 0.42, blur: 2.6, spread: 0.4, tabular: true)
        /// Slower and softer: a headline changing its mind.
        public static let title = Style(duration: 1.25, rise: 0.38, blur: 9, spread: 0.45, tabular: false)
    }

    private let text: String
    private let delay: Double
    private let style: Style
    @State private var current: String
    @State private var previous: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `delay`: wait this long after the string changes before rolling (to stagger lines).
    public init(_ text: String, delay: Double = 0, style: Style = .quiet) {
        self.text = text
        self.delay = delay
        self.style = style
        _current = State(initialValue: text)
    }

    public var body: some View {
        digits
            .lineLimit(1)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: text))
            .onChange(of: text) { _, new in
                Task { @MainActor in
                    if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
                    if reduceMotion {
                        withAnimation(.easeInOut(duration: 0.5)) { current = new }
                    } else {
                        previous = current
                        current = new
                    }
                }
            }
    }

    @ViewBuilder
    private var digits: some View {
        if style.tabular { content.monospacedDigit() } else { content }
    }

    @ViewBuilder
    private var content: some View {
        if #available(iOS 18, macOS 15, *), !reduceMotion {
            Text(verbatim: current.isEmpty ? " " : current)
                .hidden()
                .keyframeAnimator(initialValue: 1.0, trigger: current) { _, p in
                    ZStack(alignment: .leading) {
                        // keeps the line's height while the string is empty
                        Text(verbatim: " ").hidden()
                        if let previous {
                            Text(verbatim: previous).textRenderer(GlyphRoll(progress: p, leaving: true, style: style))
                        }
                        Text(verbatim: current).textRenderer(GlyphRoll(progress: p, leaving: false, style: style))
                    }
                    .fixedSize()
                } keyframes: { _ in
                    LinearKeyframe(0.0, duration: 0)
                    LinearKeyframe(1.0, duration: style.duration)
                }
        } else {
            Text(verbatim: current.isEmpty ? " " : current).contentTransition(.opacity)
        }
    }
}

/// Draws a text's glyphs one by one, each on its own little delay, leaving (up, into blur)
/// or arriving (up from below, out of blur).
@available(iOS 18, macOS 15, *)
private struct GlyphRoll: TextRenderer {
    let progress: Double
    let leaving: Bool
    let style: RollText.Style

    private var spread: Double { style.spread }
    /// The new letters start a moment after the old ones begin to go.
    private let lag = 0.12

    func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
        let slices = layout.flatMap { line in line.flatMap { run in run.map { $0 } } }
        let count = slices.count
        let start = leaving ? 0 : lag
        let span = 1 - spread - lag
        for (i, slice) in slices.enumerated() {
            let delay = count > 1 ? Double(i) / Double(count - 1) * spread : 0
            let t = min(max((progress - start - delay) / span, 0), 1)
            // ease out (cubic): quick to start, long soft landing
            let e = 1 - pow(1 - t, 3)
            let amount = leaving ? e : 1 - e
            if leaving && amount >= 1 { continue }
            let rise = slice.typographicBounds.rect.height * style.rise
            var c = ctx
            c.opacity = 1 - amount
            c.translateBy(x: 0, y: leaving ? -rise * amount : rise * amount)
            if amount > 0.01 { c.addFilter(.blur(radius: style.blur * amount)) }
            c.draw(slice)
        }
    }
}
