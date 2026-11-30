import SwiftUI

/// Hand-drawn style status icons: thin ink lines, one small warm or neon accent.
/// Each is drawn in a 150×88 design space. Add new statuses here.
public enum StatusIcon: String, CaseIterable, Sendable {
    case home
    case out
    case onTheWay
    case waiting
    case sleeping
    case coffee
    case studying
    case working

    @ViewBuilder
    public var view: some View {
        switch self {
        case .home: HomeIcon()
        case .out: OutIcon()
        case .onTheWay: RoadIcon()
        case .waiting: WaitingIcon()
        case .sleeping: SleepIcon()
        case .coffee: CoffeeIcon()
        case .studying: BookIcon()
        case .working: LaptopIcon()
        }
    }
}

private let lineStyle = StrokeStyle(lineWidth: 2.3, lineCap: .round, lineJoin: .round)

private func scaled(_ rect: CGRect) -> (CGFloat, CGFloat) -> CGPoint {
    let sx = rect.width / 150, sy = rect.height / 88
    return { x, y in CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }
}

/// A small house, one warm window lit.
struct HomeIcon: View {
    var body: some View {
        Canvas { ctx, size in
            let p = scaled(CGRect(origin: .zero, size: size))
            var lines = Path()
            lines.move(to: p(8, 80)); lines.addLine(to: p(142, 80))
            lines.move(to: p(30, 80)); lines.addLine(to: p(30, 44)); lines.addLine(to: p(62, 18))
            lines.addLine(to: p(94, 44)); lines.addLine(to: p(94, 80))
            lines.move(to: p(80, 32)); lines.addLine(to: p(80, 20)); lines.addLine(to: p(88, 20)); lines.addLine(to: p(88, 39))
            ctx.stroke(lines, with: .color(Palette.ink), style: lineStyle)

            let window = Path(roundedRect: CGRect(origin: p(50, 50), size: CGSize(width: 24 * size.width / 150, height: 20 * size.height / 88)), cornerRadius: 2)
            var glow = ctx
            glow.addFilter(.shadow(color: Palette.lamp.opacity(0.9), radius: 6))
            glow.fill(window, with: .color(Palette.lamp))
            var bars = Path()
            bars.move(to: p(62, 50)); bars.addLine(to: p(62, 70))
            bars.move(to: p(50, 60)); bars.addLine(to: p(74, 60))
            ctx.stroke(bars, with: .color(Color(hex: 0x2A201A)), lineWidth: 1.6)
        }
        .aspectRatio(150.0 / 88.0, contentMode: .fit)
    }
}

/// Out: a round tree and a street lamp, its lamp lit warm.
struct OutIcon: View {
    var body: some View {
        Canvas { ctx, size in
            let p = scaled(CGRect(origin: .zero, size: size))
            var lines = Path()
            lines.move(to: p(8, 80)); lines.addLine(to: p(142, 80))
            // tree: trunk with one small branch, a soft lumpy crown
            lines.move(to: p(46, 80)); lines.addLine(to: p(46, 57))
            lines.move(to: p(46, 66)); lines.addLine(to: p(53, 59))
            lines.move(to: p(36, 56))
            lines.addCurve(to: p(24, 42), control1: p(28, 56), control2: p(22, 50))
            lines.addCurve(to: p(30, 24), control1: p(20, 34), control2: p(24, 26))
            lines.addCurve(to: p(48, 12), control1: p(32, 14), control2: p(42, 10))
            lines.addCurve(to: p(66, 26), control1: p(56, 10), control2: p(66, 16))
            lines.addCurve(to: p(62, 52), control1: p(72, 36), control2: p(70, 48))
            lines.addCurve(to: p(36, 56), control1: p(56, 58), control2: p(44, 58))
            // lamp: post and a curved arm reaching right
            lines.move(to: p(98, 80)); lines.addLine(to: p(98, 24))
            lines.addQuadCurve(to: p(118, 22), control: p(98, 12))
            lines.move(to: p(118, 22)); lines.addLine(to: p(118, 28))
            ctx.stroke(lines, with: .color(Palette.ink), style: lineStyle)

            let sx = size.width / 150
            var shade = Path()
            shade.move(to: p(111, 34)); shade.addLine(to: p(125, 34)); shade.addLine(to: p(121, 28)); shade.addLine(to: p(115, 28))
            shade.closeSubpath()
            var glow = ctx
            glow.addFilter(.shadow(color: Palette.lamp.opacity(0.9), radius: 6))
            glow.fill(shade, with: .color(Palette.lamp))
            // a faint pool of light on the ground
            let pool = Path(ellipseIn: CGRect(x: p(104, 77).x, y: p(104, 77).y, width: 28 * sx, height: 5 * sx))
            var soft = ctx
            soft.addFilter(.blur(radius: 3))
            soft.fill(pool, with: .color(Palette.lamp.opacity(0.45)))
        }
        .aspectRatio(150.0 / 88.0, contentMode: .fit)
    }
}

/// A dotted road from a dot to a small neon heart.
struct RoadIcon: View {
    var body: some View {
        Canvas { ctx, size in
            let p = scaled(CGRect(origin: .zero, size: size))
            var road = Path()
            road.move(to: p(6, 80))
            road.addCurve(to: p(70, 46), control1: p(40, 80), control2: p(34, 46))
            road.addCurve(to: p(128, 14), control1: p(106, 46), control2: p(104, 14))
            ctx.stroke(road, with: .color(Palette.ink), style: StrokeStyle(lineWidth: 2.3, lineCap: .round, dash: [0.5, 7]))
            ctx.fill(Path(ellipseIn: CGRect(x: p(6, 80).x - 4.5, y: p(6, 80).y - 4.5, width: 9, height: 9)), with: .color(Palette.ink))

            let c = p(128, 16), r: CGFloat = 5.2 * size.width / 150
            var heart = Path()
            heart.move(to: CGPoint(x: c.x, y: c.y + r * 1.25))
            heart.addCurve(to: CGPoint(x: c.x - r * 1.9, y: c.y - r * 0.3), control1: CGPoint(x: c.x - r * 0.6, y: c.y + r * 0.8), control2: CGPoint(x: c.x - r * 1.9, y: c.y + r * 0.4))
            heart.addArc(center: CGPoint(x: c.x - r * 0.95, y: c.y - r * 0.3), radius: r * 0.95, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            heart.addArc(center: CGPoint(x: c.x + r * 0.95, y: c.y - r * 0.3), radius: r * 0.95, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            heart.addCurve(to: CGPoint(x: c.x, y: c.y + r * 1.25), control1: CGPoint(x: c.x + r * 1.9, y: c.y + r * 0.4), control2: CGPoint(x: c.x + r * 0.6, y: c.y + r * 0.8))
            var glow = ctx
            glow.addFilter(.shadow(color: Palette.Neon.glow, radius: 4))
            glow.fill(heart, with: .color(Palette.Neon.mark))
        }
        .aspectRatio(150.0 / 88.0, contentMode: .fit)
    }
}

/// An unlit window frame: the person hasn't joined yet.
struct WaitingIcon: View {
    var body: some View {
        Canvas { ctx, size in
            let p = scaled(CGRect(origin: .zero, size: size))
            var lines = Path()
            lines.move(to: p(8, 80)); lines.addLine(to: p(142, 80))
            lines.addRoundedRect(in: CGRect(origin: p(44, 26), size: CGSize(width: 38 * size.width / 150, height: 42 * size.height / 88)), cornerSize: CGSize(width: 3, height: 3))
            lines.move(to: p(63, 26)); lines.addLine(to: p(63, 68))
            lines.move(to: p(44, 47)); lines.addLine(to: p(82, 47))
            ctx.stroke(lines, with: .color(Palette.ink.opacity(0.35)), style: lineStyle)
        }
        .aspectRatio(150.0 / 88.0, contentMode: .fit)
    }
}

/// A crescent moon with two small z's, one tiny star lit.
struct SleepIcon: View {
    var body: some View {
        Canvas { ctx, size in
            let p = scaled(CGRect(origin: .zero, size: size))
            let sx = size.width / 150
            var lines = Path()
            lines.move(to: p(8, 80)); lines.addLine(to: p(142, 80))
            // crescent opening to the right: round outer edge, shallower inner edge
            lines.move(to: p(70, 16))
            lines.addCurve(to: p(70, 72), control1: p(28, 12), control2: p(28, 76))
            lines.addCurve(to: p(70, 16), control1: p(48, 62), control2: p(48, 26))
            // z z
            lines.move(to: p(92, 30)); lines.addLine(to: p(102, 30)); lines.addLine(to: p(92, 40)); lines.addLine(to: p(102, 40))
            lines.move(to: p(108, 14)); lines.addLine(to: p(115, 14)); lines.addLine(to: p(108, 21)); lines.addLine(to: p(115, 21))
            ctx.stroke(lines, with: .color(Palette.ink), style: lineStyle)

            var star = Path()
            let c = p(32, 20), R = 4.6 * sx, r = 1.9 * sx
            for i in 0..<10 {
                let a = -CGFloat.pi / 2 + CGFloat(i) * .pi / 5
                let rad = i.isMultiple(of: 2) ? R : r
                let pt = CGPoint(x: c.x + cos(a) * rad, y: c.y + sin(a) * rad)
                i == 0 ? star.move(to: pt) : star.addLine(to: pt)
            }
            star.closeSubpath()
            var glow = ctx
            glow.addFilter(.shadow(color: Palette.lamp.opacity(0.9), radius: 5))
            glow.fill(star, with: .color(Palette.lamp))
        }
        .aspectRatio(150.0 / 88.0, contentMode: .fit)
    }
}

/// A cup on a saucer, warm steam rising.
struct CoffeeIcon: View {
    var body: some View {
        Canvas { ctx, size in
            let p = scaled(CGRect(origin: .zero, size: size))
            var lines = Path()
            lines.move(to: p(8, 80)); lines.addLine(to: p(142, 80))
            lines.move(to: p(36, 74)); lines.addLine(to: p(96, 74))                 // saucer
            lines.move(to: p(42, 42)); lines.addLine(to: p(46, 66))                 // cup
            lines.addQuadCurve(to: p(82, 66), control: p(64, 74))
            lines.addLine(to: p(86, 42)); lines.addLine(to: p(42, 42))
            lines.move(to: p(85, 48)); lines.addQuadCurve(to: p(84, 60), control: p(100, 52)) // handle
            ctx.stroke(lines, with: .color(Palette.ink), style: lineStyle)

            var steam = Path()
            for x in [54.0, 66.0] {
                steam.move(to: p(CGFloat(x), 34))
                steam.addCurve(to: p(CGFloat(x), 12), control1: p(CGFloat(x) - 6, 27), control2: p(CGFloat(x) + 6, 19))
            }
            var glow = ctx
            glow.addFilter(.shadow(color: Palette.lamp.opacity(0.9), radius: 4))
            glow.stroke(steam, with: .color(Palette.lamp), style: lineStyle)
        }
        .aspectRatio(150.0 / 88.0, contentMode: .fit)
    }
}

/// An open laptop, its screen glowing warm.
struct LaptopIcon: View {
    var body: some View {
        Canvas { ctx, size in
            let p = scaled(CGRect(origin: .zero, size: size))
            var lines = Path()
            lines.move(to: p(8, 80)); lines.addLine(to: p(142, 80))
            lines.move(to: p(46, 66)); lines.addLine(to: p(46, 26)); lines.addLine(to: p(104, 26)); lines.addLine(to: p(104, 66))
            lines.move(to: p(36, 74)); lines.addLine(to: p(46, 66)); lines.addLine(to: p(104, 66)); lines.addLine(to: p(114, 74)); lines.closeSubpath()
            ctx.stroke(lines, with: .color(Palette.ink), style: lineStyle)
            let screen = Path(roundedRect: CGRect(origin: p(53, 33), size: CGSize(width: 44 * size.width / 150, height: 26 * size.height / 88)), cornerRadius: 2)
            var glow = ctx
            glow.addFilter(.shadow(color: Palette.lamp.opacity(0.8), radius: 6))
            glow.fill(screen, with: .color(Palette.lamp.opacity(0.85)))
        }
        .aspectRatio(150.0 / 88.0, contentMode: .fit)
    }
}

/// How a status (as stored on the server) looks: its drawing and its word.
public enum StatusLook {
    public static func icon(_ state: String?) -> StatusIcon {
        switch state {
        case "home": .home
        case "out": .out
        case "onTheWay": .onTheWay
        case "sleeping": .sleeping
        case "working": .working
        case "coffee": .coffee
        case "studying": .studying
        default: .waiting
        }
    }

    public static func title(_ state: String?) -> String {
        switch state {
        case "home": String(localized: "Evde")
        case "out": String(localized: "Dışarıda")
        case "onTheWay": String(localized: "Yolda")
        case "sleeping": String(localized: "Uyuyor")
        case "working": String(localized: "Çalışıyor")
        case "coffee": String(localized: "Kahvede")
        case "studying": String(localized: "Derste")
        default: String(localized: "Bekleniyor")
        }
    }
}

/// An open book, a lit bookmark.
struct BookIcon: View {
    var body: some View {
        Canvas { ctx, size in
            let p = scaled(CGRect(origin: .zero, size: size))
            var lines = Path()
            lines.move(to: p(8, 80)); lines.addLine(to: p(142, 80))
            lines.move(to: p(75, 30)); lines.addLine(to: p(75, 72))
            lines.move(to: p(75, 30)); lines.addQuadCurve(to: p(34, 26), control: p(56, 20)); lines.addLine(to: p(34, 68))
            lines.addQuadCurve(to: p(75, 72), control: p(56, 62))
            lines.move(to: p(75, 30)); lines.addQuadCurve(to: p(116, 26), control: p(94, 20)); lines.addLine(to: p(116, 68))
            lines.addQuadCurve(to: p(75, 72), control: p(94, 62))
            for y in [38.0, 46.0, 54.0] {
                lines.move(to: p(42, CGFloat(y))); lines.addLine(to: p(66, CGFloat(y) + 2))
            }
            ctx.stroke(lines, with: .color(Palette.ink), style: lineStyle)

            var mark = Path()
            mark.move(to: p(100, 23)); mark.addLine(to: p(100, 42)); mark.addLine(to: p(104, 38)); mark.addLine(to: p(108, 42)); mark.addLine(to: p(108, 22))
            var glow = ctx
            glow.addFilter(.shadow(color: Palette.lamp.opacity(0.9), radius: 4))
            glow.fill(mark, with: .color(Palette.lamp))
        }
        .aspectRatio(150.0 / 88.0, contentMode: .fit)
    }
}
