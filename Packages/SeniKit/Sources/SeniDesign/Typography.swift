import CoreText
import SwiftUI

/// Type scale. Headlines are Libre Caslon Text Bold; everything else is the system font
/// so body copy stays native and crisp.
public enum Typography {
    /// Call once at launch (SeniApp.init). Safe to call more than once.
    public static func registerFonts() {
        guard !registered else { return }
        registered = true
        for name in ["LibreCaslonText-Bold", "LibreCaslonText-Regular"] {
            guard let url = Bundle.module.url(forResource: name, withExtension: "ttf") else {
                assertionFailure("Missing font \(name)")
                continue
            }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    nonisolated(unsafe) private static var registered = false

    /// Big screen titles ("Kiminle?", "İşte köşeniz."). 58pt by default.
    public static func display(_ size: CGFloat = 58) -> Font {
        .custom("LibreCaslonText-Bold", fixedSize: size)
    }

    /// Serif in lists, fields and tiles.
    public static func serif(_ size: CGFloat) -> Font {
        .custom("LibreCaslonText-Bold", fixedSize: size)
    }

    public static func serifRegular(_ size: CGFloat) -> Font {
        .custom("LibreCaslonText-Regular", fixedSize: size)
    }

    public static let body = Font.system(size: 15.5)
    public static let small = Font.system(size: 13.5)
    public static let button = Font.system(size: 15, weight: .regular)
    /// Uppercase, letter-spaced captions ("KİMİNLE", "SEN").
    public static let caption = Font.system(size: 11, weight: .medium)
    public static let mono = Font.system(size: 11.5, design: .monospaced)
}

public extension View {
    /// Tight tracking used by every serif headline.
    func displayStyle(_ size: CGFloat = 58) -> some View {
        font(Typography.display(size))
            .tracking(-size * 0.022)
            .lineSpacing(-size * 0.1)
            .foregroundStyle(Palette.ink)
    }

    /// Uppercase spaced caption.
    func captionStyle() -> some View {
        font(Typography.caption)
            .tracking(2.2)
            .textCase(.uppercase)
            .foregroundStyle(Palette.mute)
    }
}
