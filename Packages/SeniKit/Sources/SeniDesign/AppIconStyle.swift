import SeniCore
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Home-screen icon per connection kind. The heart is the primary icon; the others are
/// alternate icons in the asset catalog (see project.yml, scripts/make-icons.sh).
/// iOS shows its own "you changed the icon" alert on every switch, so this is only ever
/// called from an explicit user action, never automatically.
@MainActor
public enum AppIconStyle {
    /// Asset name of the alternate icon, nil for the primary (heart).
    public static func iconName(for kind: ConnectionKind) -> String? {
        switch kind {
        case .love: nil
        case .bff: "AppIcon-Rings"
        case .crew: "AppIcon-Loops"
        }
    }

    public static var isSupported: Bool {
        #if canImport(UIKit)
        UIApplication.shared.supportsAlternateIcons
        #else
        false
        #endif
    }

    /// True when the home-screen icon already matches `kind`.
    public static func isCurrent(_ kind: ConnectionKind) -> Bool {
        #if canImport(UIKit)
        UIApplication.shared.alternateIconName == iconName(for: kind)
        #else
        true
        #endif
    }

    public static func apply(_ kind: ConnectionKind) async -> Bool {
        #if canImport(UIKit)
        guard isSupported else { return false }
        do {
            try await UIApplication.shared.setAlternateIconName(iconName(for: kind))
            return true
        } catch {
            return false
        }
        #else
        return false
        #endif
    }
}

/// A small live rendering of the app icon for a kind: the mark on aged black, rounded like iOS.
public struct AppIconThumb: View {
    let kind: ConnectionKind
    let size: CGFloat

    public init(_ kind: ConnectionKind, size: CGFloat = 34) {
        self.kind = kind
        self.size = size
    }

    public var body: some View {
        RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
            .fill(Palette.background)
            .overlay {
                ThreadMark(kind.figure, writesIn: false, isActive: false, width: max(1.2, size * 0.05))
                    .frame(width: size * 1.6)
                    .offset(x: size * 0.04)
            }
            .clipShape(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous).strokeBorder(Palette.ink.opacity(0.1)))
            .frame(width: size, height: size)
            .environment(\.neonTint, kind.tint)
            .accessibilityHidden(true)
    }
}
