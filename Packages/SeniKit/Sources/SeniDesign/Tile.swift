import SwiftUI

/// The tile: a soft rounded surface lit from above, the building block of home, settings and
/// sheets. Optional `glow` pools the current neon tint in one corner (something live, something
/// that just happened). No hard borders: the edge is a light catch that fades out downwards.
public enum Tile {
    public static let radius: CGFloat = 26
    public static let gap: CGFloat = 10
    public static let padding: CGFloat = 16
}

public struct TileSurface: View {
    let radius: CGFloat
    let glow: Double
    let glowAt: UnitPoint
    @Environment(\.neonTint) private var tint

    public init(radius: CGFloat = Tile.radius, glow: Double = 0, glowAt: UnitPoint = .topTrailing) {
        self.radius = radius
        self.glow = glow
        self.glowAt = glowAt
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        ZStack {
            shape.fill(LinearGradient(colors: [Palette.tileTop, Palette.tileBottom], startPoint: .top, endPoint: .bottom))
            if glow > 0 {
                shape.fill(RadialGradient(colors: [tint.glow.color.opacity(0.20 * glow), tint.bloom.color.opacity(0.05 * glow), .clear],
                                          center: glowAt, startRadius: 0, endRadius: 230))
            }
            shape.strokeBorder(LinearGradient(colors: [Palette.tileEdgeLit, Palette.tileEdgeShade],
                                              startPoint: .top, endPoint: .bottom), lineWidth: 1)
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.38), radius: 18, y: 10)
        .animation(Motion.ease(0.8), value: glow)
    }
}

public extension View {
    /// Puts the view on a tile (padding inside, surface behind, rounded clip for touches).
    func tile(padding: CGFloat = Tile.padding, glow: Double = 0, glowAt: UnitPoint = .topTrailing,
              radius: CGFloat = Tile.radius) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(TileSurface(radius: radius, glow: glow, glowAt: glowAt))
            .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

/// Small uppercase label at the top of a tile ("SEN", "BİRLİKTE").
public struct TileCaption: View {
    private let text: String
    private let key: LocalizedStringKey?
    private let lines: Int
    @_disfavoredOverload public init(_ text: String, lines: Int = 1) { self.text = text; self.key = nil; self.lines = lines }
    public init(_ key: LocalizedStringKey, lines: Int = 1) { self.text = ""; self.key = key; self.lines = lines }

    public var body: some View {
        Group {
            if let key { Text(key) } else { Text(verbatim: text) }
        }
        .font(.system(size: 10.5, weight: .semibold))
        .tracking(1.7)
        .textCase(.uppercase)
        .foregroundStyle(Palette.mute)
        // a single word never breaks mid-word: it shrinks a little instead
        .lineLimit(key == nil && !text.contains(" ") ? 1 : lines)
        .minimumScaleFactor(0.7)
        .lineSpacing(2)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// A small rounded chip inside a tile ("Değiştir", "Paylaş").
public struct TileChip: View {
    let title: LocalizedStringKey
    let systemImage: String?
    let isProminent: Bool

    public init(_ title: LocalizedStringKey, systemImage: String? = nil, isProminent: Bool = false) {
        self.title = title
        self.systemImage = systemImage
        self.isProminent = isProminent
    }

    public var body: some View {
        HStack(spacing: 5) {
            Text(title)
            if let systemImage {
                Image(systemName: systemImage).font(.system(size: 9.5, weight: .semibold))
            }
        }
        .font(.system(size: 12.5, weight: .medium))
        .foregroundStyle(isProminent ? Palette.background : Palette.ink.opacity(0.9))
        .lineLimit(1)
        .padding(.horizontal, 11)
        .frame(height: 28)
        .background(Capsule().fill(isProminent ? Palette.ink : Palette.chip))
    }
}

/// Press feel for whole tiles: a slight settle, no flash, nothing that bounces.
public struct TilePressStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .brightness(configuration.isPressed ? 0.02 : 0)
            .animation(Motion.ease(0.3), value: configuration.isPressed)
    }
}

/// A round control on a tile surface (settings, close).
public struct RoundIconButton: View {
    let systemName: String
    let label: LocalizedStringKey
    let size: CGFloat
    let action: () -> Void

    public init(_ systemName: String, label: LocalizedStringKey, size: CGFloat = 44, action: @escaping () -> Void) {
        self.systemName = systemName
        self.label = label
        self.size = size
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size * 0.38, weight: .regular))
                .foregroundStyle(Palette.ink.opacity(0.9))
                .frame(width: size, height: size)
                .background(TileSurface(radius: size / 2))
                .contentShape(Circle())
        }
        .buttonStyle(TilePressStyle())
        .accessibilityLabel(Text(label))
    }
}
