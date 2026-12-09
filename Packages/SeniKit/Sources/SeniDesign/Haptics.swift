import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Small, named haptic phrases. Each mark has its own signature so the phone "feels" like it.
@MainActor
public enum Haptics {
    /// Lub-dub.
    public static func heartbeat() {
        play([(.medium, 0.9, 0), (.soft, 0.6, 0.14)])
    }

    /// Two light glass taps, like rings touching.
    public static func clink() {
        play([(.rigid, 0.55, 0), (.rigid, 0.35, 0.1)])
    }

    /// Three quick, fading ticks running left to right.
    public static func ripple() {
        play([(.light, 0.7, 0), (.light, 0.5, 0.08), (.light, 0.3, 0.16)])
    }

    /// A small, soft lub-dub (the wordmark's heart).
    public static func softBeat() {
        play([(.soft, 0.55, 0), (.soft, 0.3, 0.13)])
    }


    /// One faint tick: a small light switching on (each widget on the first screen).
    public static func spark() {
        play([(.soft, 0.4, 0)])
    }

    /// The faintest tick: a day being checked off.
    public static func tick() {
        play([(.light, 0.3, 0)])
    }

    public static func signature(for figure: ThreadFigure) {
        switch figure {
        case .heart: heartbeat()
        case .rings: clink()
        case .loops: ripple()
        }
    }

    #if canImport(UIKit)
    private typealias Beat = (UIImpactFeedbackGenerator.FeedbackStyle, CGFloat, Double)
    private static func play(_ beats: [Beat]) {
        Task { @MainActor in
            var elapsed = 0.0
            for (style, intensity, at) in beats {
                if at > elapsed { try? await Task.sleep(for: .seconds(at - elapsed)); elapsed = at }
                UIImpactFeedbackGenerator(style: style).impactOccurred(intensity: intensity)
            }
        }
    }
    #else
    private enum Style { case soft, light, medium, rigid }
    private static func play(_ beats: [(Style, CGFloat, Double)]) {}
    #endif
}
