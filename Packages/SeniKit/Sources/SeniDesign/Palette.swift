import SwiftUI

/// The only place colors are defined. Views never use raw hex values.
public enum Palette {
    /// Aged black. App background.
    public static let background = Color(hex: 0x0D0B0B)
    /// Widget/tile surface on top of the background.
    public static let surface = Color(hex: 0x191516)
    /// Warm off-white. Primary text and the main button.
    public static let ink = Color(hex: 0xF1EAE0)
    /// Secondary text.
    public static let mute = Color(hex: 0x8F867F)
    /// Tertiary text, legal copy.
    public static let faint = Color(hex: 0x57504C)
    /// Hairline separators.
    public static let hairline = Color(hex: 0xF1EAE0, opacity: 0.13)

    /// Secondary brand color. Used only as light (glow, neon), never as a fill for large areas.
    public enum Neon {
        /// The bright core of a neon line.
        public static let core = Color(hex: 0xFFF5F0)
        /// Inner glow.
        public static let glow = Color(hex: 0xFF9EC0)
        /// Outer, wide glow.
        public static let bloom = Color(hex: 0xFF6FA6)
        /// Small solid marks (selected dot, the heart on the road icon).
        public static let mark = Color(hex: 0xFFB3CB)
    }

    /// Warm window light in line icons.
    public static let lamp = Color(hex: 0xFFD7A8)
}

public extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}
