import SwiftUI

/// In-app renderings of the home-screen widgets (onboarding preview, later settings).
/// The real WidgetKit views will mirror these when the widget target is added.

/// One person's status: name, line icon, status in serif, a quiet meta line.
public struct StatusTile: View {
    let name: String
    let icon: StatusIcon
    let status: String
    let meta: String
    let isDimmed: Bool

    public init(name: String, icon: StatusIcon, status: String, meta: String, isDimmed: Bool = false) {
        self.name = name
        self.icon = icon
        self.status = status
        self.meta = meta
        self.isDimmed = isDimmed
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name)
                .font(.system(size: 9.5, weight: .medium))
                .tracking(1.9)
                .textCase(.uppercase)
                .foregroundStyle(Palette.ink.opacity(0.75))
                .lineLimit(1)
            // the icon takes whatever height is left, so the tile fits any widget size
            icon.view
                .id(icon)
                .transition(.blurReplace)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .padding(.top, 10)
                .padding(.bottom, 6)
            Text(status)
                .id(status)
                .transition(.blurReplace)
                .font(Typography.serif(21))
                .tracking(-0.25)
                .foregroundStyle(Palette.ink.opacity(isDimmed ? 0.5 : 1))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(meta)
                .font(.system(size: 10.5))
                .foregroundStyle(Palette.ink.opacity(0.6))
                .lineLimit(1)
                .padding(.top, 2)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(LinearGradient(
                    colors: isDimmed ? [Color(hex: 0x1C1818), Color(hex: 0x141111)] : [Color(hex: 0x2A1C21), Color(hex: 0x1A1315)],
                    startPoint: .topLeading, endPoint: .bottomTrailing))
        )
    }
}

/// The medium widget: two status tiles side by side.
public struct PairWidget: View {
    let left: StatusTile
    let right: StatusTile
    let height: CGFloat

    public init(left: StatusTile, right: StatusTile, height: CGFloat = 172) {
        self.left = left
        self.right = right
        self.height = height
    }

    public var body: some View {
        HStack(spacing: 7) { left; right }
            .frame(height: height)
            .padding(7)
            .background(WidgetSurface(cornerRadius: 26))
    }
}

/// The small widget with one person's status: their name, the drawing, the word.
public struct PersonWidget: View {
    let tile: StatusTile
    public init(_ tile: StatusTile) { self.tile = tile }
    public var body: some View {
        tile
            .padding(7)
            .background(WidgetSurface(cornerRadius: 26))
    }
}

/// The small widget with one big serif number.
public struct NumberWidget: View {
    let top: String
    let number: String
    let bottom: String

    public init(top: String, number: String, bottom: String) {
        self.top = top
        self.number = number
        self.bottom = bottom
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(top)
                .font(.system(size: 11))
                .foregroundStyle(Palette.ink.opacity(0.6))
                .lineLimit(2)
            Spacer(minLength: 0)
            Text(number)
                .font(Typography.serif(46))
                .tracking(-1.4)
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(bottom)
                .font(.system(size: 11))
                .foregroundStyle(Palette.ink.opacity(0.6))
                .padding(.top, 4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .aspectRatio(1, contentMode: .fit)
        .background(WidgetSurface(cornerRadius: 26))
    }
}

public struct WidgetSurface: View {
    let cornerRadius: CGFloat
    public init(cornerRadius: CGFloat) { self.cornerRadius = cornerRadius }
    public var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Palette.surface.opacity(0.92))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).strokeBorder(Palette.ink.opacity(0.08)))
            .shadow(color: .black.opacity(0.45), radius: 18, y: 12)
    }
}

/// The small "Seni" label iOS prints under every widget.
public struct WidgetLabel: View {
    public init() {}
    public var body: some View {
        Text(verbatim: "Seni")
            .font(.system(size: 10.5))
            .foregroundStyle(Palette.ink.opacity(0.55))
    }
}
