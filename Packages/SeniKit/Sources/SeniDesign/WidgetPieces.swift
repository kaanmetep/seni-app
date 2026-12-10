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

public struct WeekWidget: View {
    let title: String
    let me: [Bool]
    let them: [Bool]
    let otherName: String
    @Environment(\.neonTint) private var tint

    private static let days = ["P", "S", "Ç", "P", "C", "C", "P"]
    private var today: Int { me.count - 1 }

    public init(title: String, me: [Bool], them: [Bool], otherName: String) {
        self.title = title
        self.me = me
        self.them = them
        self.otherName = otherName
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: title)
                    .font(Typography.serif(21))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text("bu hafta")
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.mute)
            }
            Spacer(minLength: 0)
            VStack(spacing: 9) {
                row(label: nil, marks: nil)
                row(label: String(localized: "Sen"), marks: me)
                row(label: otherName, marks: them)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .background(WidgetSurface(cornerRadius: 26))
    }

    /// The day letters (no marks) or one person's week.
    private func row(label: String?, marks: [Bool]?) -> some View {
        HStack(spacing: 0) {
            Text(verbatim: label ?? "")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Palette.ink.opacity(0.8))
                .frame(width: 44, alignment: .leading)
            ForEach(0..<7, id: \.self) { i in
                Group {
                    if let marks {
                        dot(i < marks.count ? marks[i] : nil)
                    } else {
                        Text(verbatim: Self.days[i])
                            .font(.system(size: 10, weight: i == today ? .bold : .regular))
                            .foregroundStyle(Palette.ink.opacity(i == today ? 0.95 : 0.45))
                    }
                }
                .frame(maxWidth: .infinity)
            }
            Text(verbatim: marks.map { "\($0.filter { $0 }.count)" } ?? "")
                .font(Typography.serif(20))
                .contentTransition(.numericText())
                .foregroundStyle(Palette.ink)
                .frame(width: 26, alignment: .trailing)
        }
    }

    /// Done (lit pink), missed (an empty ring), or still to come (a faint point).
    @ViewBuilder
    private func dot(_ done: Bool?) -> some View {
        switch done {
        case true?:
            Circle().fill(tint.glow.color)
                .frame(width: 11, height: 11)
                .shadow(color: tint.glow.color.opacity(0.6), radius: 4)
        case false?:
            Circle().strokeBorder(Palette.ink.opacity(0.35), lineWidth: 1.2)
                .frame(width: 11, height: 11)
        case nil:
            Circle().fill(Palette.ink.opacity(0.18))
                .frame(width: 4, height: 4)
        }
    }
}

/// A league at a glance: its name, the two scores side by side, who's ahead.
public struct LeagueWidget: View {
    let title: String
    let them: Int
    let me: Int
    let otherName: String
    @Environment(\.neonTint) private var tint

    public init(title: String, them: Int, me: Int, otherName: String) {
        self.title = title
        self.them = them
        self.me = me
        self.otherName = otherName
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(tint.mark.color)
                Text(verbatim: title.uppercased(with: Locale(identifier: "tr")))
                    .font(.system(size: 10.5, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(Palette.ink.opacity(0.6))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                score(them, otherName, lead: them > me)
                Text(verbatim: "·")
                    .font(Typography.serif(30))
                    .foregroundStyle(Palette.ink.opacity(0.3))
                    .frame(maxWidth: .infinity)
                score(me, String(localized: "Sen"), lead: me > them)
            }
            Spacer(minLength: 0)
            Text(them == me ? String(localized: "Berabere")
                 : String(localized: "\(them > me ? otherName : String(localized: "Sen")) önde"))
                .font(.system(size: 11))
                .foregroundStyle(Palette.mute)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(WidgetSurface(cornerRadius: 26))
    }

    private func score(_ n: Int, _ name: String, lead: Bool) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: "\(n)")
                .font(Typography.serif(42))
                .contentTransition(.numericText())
                .foregroundStyle(Palette.ink.opacity(lead ? 1 : 0.55))
            Text(verbatim: name)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Palette.ink.opacity(lead ? 0.8 : 0.45))
                .lineLimit(1)
        }
        .frame(width: 48)
    }
}
