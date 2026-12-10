import SwiftUI

/// A real-proportioned iPhone, drawn in the house language: a dark body with a thin titanium
/// edge catching the light, side buttons, Dynamic Island, a live-looking status bar and a
/// dark wallpaper lit by the current neon tint. The screen is laid out at true iPhone points
/// (393 × 852) and scaled down, so widgets inside keep their real proportions.
/// Usually shown cut off by the bottom of the screen (only the top half visible).
public struct PhoneMock<Screen: View>: View {
    let width: CGFloat
    let showsStatusTime: Bool
    /// 0 = the screen asleep (black glass), 1 = on.
    let screenOn: Double
    let screen: Screen
    /// The light the screen throws around the phone (off where the phone is cropped: its
    /// blurred box would show its edges).
    let glows: Bool
    @Environment(\.neonTint) private var tint

    /// iPhone 17 Pro-ish: 71.9 × 150 mm body, 393 × 852 pt screen.
    public static var aspect: CGFloat { 150.0 / 71.9 }
    static var screenSize: CGSize { CGSize(width: 393, height: 852) }

    /// `showsStatusTime: false` for a lock screen, where the big clock replaces the small one.
    public init(width: CGFloat, showsStatusTime: Bool = true, screenOn: Double = 1, glows: Bool = true,
                @ViewBuilder screen: () -> Screen) {
        self.width = width
        self.glows = glows
        self.showsStatusTime = showsStatusTime
        self.screenOn = screenOn
        self.screen = screen()
    }

    private var height: CGFloat { width * Self.aspect }
    private var bezel: CGFloat { width * 0.034 }
    private var bodyRadius: CGFloat { width * 0.165 }
    private var screenWidth: CGFloat { width - bezel * 2 }
    private var scale: CGFloat { screenWidth / Self.screenSize.width }

    public var body: some View {
        ZStack(alignment: .top) {
            // light the screen throws onto the dark around it
            RoundedRectangle(cornerRadius: bodyRadius, style: .continuous)
                .fill(tint.bloom.color)
                .blur(radius: 50)
                .opacity(glows ? 0.04 + 0.09 * screenOn : 0)
                .padding(.horizontal, width * 0.06)
            sideButtons
            phoneBody(shape: RoundedRectangle(cornerRadius: bodyRadius, style: .continuous))
            display
                .padding(bezel)
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }

    private func phoneBody(shape: RoundedRectangle) -> some View {
        shape
            .fill(Color(hex: 0x080707))
            // the titanium band: brighter where the light hits (top left), dark below
            .overlay(
                shape.strokeBorder(
                    LinearGradient(colors: [Palette.ink.opacity(0.42), Palette.ink.opacity(0.12), Palette.ink.opacity(0.05)],
                                   startPoint: .topLeading, endPoint: .bottom),
                    lineWidth: 1.2)
            )
            .overlay(
                shape.inset(by: 2.4)
                    .stroke(Palette.ink.opacity(0.06), lineWidth: 0.8)
            )
    }

    /// Action button + volume on the left, side button on the right: hairline capsules
    /// just outside the edge.
    private var sideButtons: some View {
        let w: CGFloat = 2.4
        func button(_ y: CGFloat, _ h: CGFloat, left: Bool) -> some View {
            Capsule()
                .fill(Palette.ink.opacity(0.16))
                .frame(width: w, height: height * h)
                .offset(x: left ? -(width / 2 + w / 2 - 0.6) : (width / 2 + w / 2 - 0.6), y: height * y)
        }
        return ZStack(alignment: .top) {
            button(0.155, 0.045, left: true)
            button(0.225, 0.075, left: true)
            button(0.32, 0.075, left: true)
            button(0.255, 0.11, left: false)
        }
        .frame(width: width, alignment: .top)
    }

    private var display: some View {
        let size = Self.screenSize
        return ZStack(alignment: .top) {
            Wallpaper()
            screen
                .frame(width: size.width, height: size.height, alignment: .top)
            StatusBar(showsTime: showsStatusTime)
            // asleep: the glass is black
            Color.black.opacity(1 - screenOn)
            // Dynamic Island
            Capsule()
                .fill(Color.black)
                .frame(width: 125, height: 37)
                .padding(.top, 11)
        }
        .frame(width: size.width, height: size.height)
        .scaleEffect(scale, anchor: .topLeading)
        .frame(width: size.width * scale, height: size.height * scale, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: bodyRadius - bezel, style: .continuous))
    }
}

/// Dark wallpaper with the neon light leaking in from the top corner.
private struct Wallpaper: View {
    @Environment(\.neonTint) private var tint
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x171213), Palette.background], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [tint.bloom.color.opacity(0.24), .clear], center: UnitPoint(x: 0.1, y: 0.0),
                           startRadius: 0, endRadius: 420)
            RadialGradient(colors: [tint.glow.color.opacity(0.1), .clear], center: UnitPoint(x: 0.95, y: 0.55),
                           startRadius: 0, endRadius: 360)
        }
    }
}

/// 9:41, signal, Wi-Fi, battery, at real status-bar size.
private struct StatusBar: View {
    let showsTime: Bool
    var body: some View {
        HStack(spacing: 0) {
            Text(verbatim: "9:41")
                .font(.system(size: 17, weight: .semibold))
                .opacity(showsTime ? 1 : 0)
                .frame(width: 120)
            Spacer()
            HStack(spacing: 6) {
                Image(systemName: "cellularbars")
                Image(systemName: "wifi")
                Image(systemName: "battery.100")
                    .font(.system(size: 19, weight: .regular))
            }
            .font(.system(size: 14, weight: .semibold))
            .frame(width: 120)
        }
        .foregroundStyle(Palette.ink)
        .padding(.top, 19)
        .padding(.horizontal, 8)
    }
}
