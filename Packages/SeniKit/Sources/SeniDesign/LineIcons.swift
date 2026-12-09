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

    /// The icon being drawn, 0…1 (the first screen's widgets). The house draws its lines, then
    /// its window lights; the others fade in for now.
    @ViewBuilder
    public func view(drawn: Double) -> some View {
        if drawn >= 1 {
            view
        } else if self == .home {
            HomeIcon(drawn: drawn)
        } else {
            view.opacity(drawn)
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
    /// 0…1: the lines drawn (ground, walls and roof, chimney) up to 0.72, then the window lights.
    var drawn: Double = 1

    var body: some View {
        Canvas { ctx, size in
            let p = scaled(CGRect(origin: .zero, size: size))
            var lines = Path()
            lines.move(to: p(8, 80)); lines.addLine(to: p(142, 80))
            lines.move(to: p(30, 80)); lines.addLine(to: p(30, 44)); lines.addLine(to: p(62, 18))
            lines.addLine(to: p(94, 44)); lines.addLine(to: p(94, 80))
            lines.move(to: p(80, 32)); lines.addLine(to: p(80, 20)); lines.addLine(to: p(88, 20)); lines.addLine(to: p(88, 39))
            let drawnLines = min(1, drawn / 0.72)
            ctx.stroke(drawnLines >= 1 ? lines : lines.trimmedPath(from: 0, to: drawnLines),
                       with: .color(Palette.ink), style: lineStyle)

            // the window switches on: a warm bloom first, then the pane
            let on = min(1, max(0, (drawn - 0.72) / 0.28))
            guard on > 0 else { return }
            let window = Path(roundedRect: CGRect(origin: p(50, 50), size: CGSize(width: 24 * size.width / 150, height: 20 * size.height / 88)), cornerRadius: 2)
            var glow = ctx
            glow.opacity = on
            glow.addFilter(.shadow(color: Palette.lamp.opacity(0.9), radius: 6 + 6 * (1 - on)))
            glow.fill(window, with: .color(Palette.lamp))
            var bars = Path()
            bars.move(to: p(62, 50)); bars.addLine(to: p(62, 70))
            bars.move(to: p(50, 60)); bars.addLine(to: p(74, 60))
            var barsCtx = ctx
            barsCtx.opacity = on
            barsCtx.stroke(bars, with: .color(Color(hex: 0x2A201A)), lineWidth: 1.6)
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
            // the start dot kept inside the canvas (at small sizes it was cut into a "D")
            let start = CGPoint(x: max(p(6, 80).x, 4.6), y: min(p(6, 80).y, size.height - 4.6))
            var road = Path()
            road.move(to: start)
            road.addCurve(to: p(70, 46), control1: p(40, 80), control2: p(34, 46))
            road.addCurve(to: p(128, 14), control1: p(106, 46), control2: p(104, 14))
            ctx.stroke(road, with: .color(Palette.ink), style: StrokeStyle(lineWidth: 2.3, lineCap: .round, dash: [0.5, 7]))
            ctx.fill(Path(ellipseIn: CGRect(x: start.x - 4.5, y: start.y - 4.5, width: 9, height: 9)), with: .color(Palette.ink))

            let c = p(128, 16), r: CGFloat = 5.2 * size.width / 150
            var heart = Path()
            heart.move(to: CGPoint(x: c.x, y: c.y + r * 1.25))
            heart.addCurve(to: CGPoint(x: c.x - r * 1.9, y: c.y - r * 0.3), control1: CGPoint(x: c.x - r * 0.6, y: c.y + r * 0.8), control2: CGPoint(x: c.x - r * 1.9, y: c.y + r * 0.4))
            heart.addArc(center: CGPoint(x: c.x - r * 0.95, y: c.y - r * 0.3), radius: r * 0.95, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            heart.addArc(center: CGPoint(x: c.x + r * 0.95, y: c.y - r * 0.3), radius: r * 0.95, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            heart.addCurve(to: CGPoint(x: c.x, y: c.y + r * 1.25), control1: CGPoint(x: c.x + r * 1.9, y: c.y + r * 0.4), control2: CGPoint(x: c.x + r * 0.6, y: c.y + r * 0.8))
            // the glow as soft rings around the heart, no filters (a shadow or blur filter showed
            // as a square patch under layered opacity, e.g. on the first screen's wall)
            let halo = r * 3.2
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - halo, y: c.y - halo, width: halo * 2, height: halo * 2)),
                     with: .radialGradient(Gradient(colors: [Palette.Neon.glow.opacity(0.45), Palette.Neon.glow.opacity(0)]),
                                           center: c, startRadius: 0, endRadius: halo))
            ctx.fill(heart, with: .color(Palette.Neon.mark))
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

/// At work: an office tower beside a lower block, rows of dark windows, one window lit warm
/// (Kaan 2026-12-08: not a laptop). The home icon's sibling: a house with its window lit.
struct LaptopIcon: View {
    var body: some View {
        Canvas { ctx, size in
            let p = scaled(CGRect(origin: .zero, size: size))
            let sx = size.width / 150, sy = size.height / 88
            var lines = Path()
            lines.move(to: p(8, 80)); lines.addLine(to: p(142, 80))
            // the tower, a thin mast on its roof
            lines.move(to: p(46, 80)); lines.addLine(to: p(46, 14)); lines.addLine(to: p(84, 14)); lines.addLine(to: p(84, 80))
            lines.move(to: p(65, 14)); lines.addLine(to: p(65, 5))
            // the lower block leaning on it
            lines.move(to: p(84, 42)); lines.addLine(to: p(112, 42)); lines.addLine(to: p(112, 80))
            ctx.stroke(lines, with: .color(Palette.ink), style: lineStyle)

            // a few dark windows, fine and faint, so the lit one reads (at widget size more
            // windows turned into a striped block)
            var windows = Path()
            for (x, y) in [(54.0, 28.0), (54, 44), (68, 44), (54, 60), (68, 60), (92, 56), (92, 68)] {
                windows.move(to: p(CGFloat(x), CGFloat(y))); windows.addLine(to: p(CGFloat(x) + 10, CGFloat(y)))
            }
            ctx.stroke(windows, with: .color(Palette.ink.opacity(0.4)),
                       style: StrokeStyle(lineWidth: 1.4, lineCap: .round))

            // the one lit window, glowing softly (rings, no filter: a shadow filter showed as a
            // square patch under layered opacity)
            let lit = CGRect(origin: p(67, 23), size: CGSize(width: 11 * sx, height: 9 * sy))
            let c = CGPoint(x: lit.midX, y: lit.midY), halo = 13 * sx
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - halo, y: c.y - halo, width: halo * 2, height: halo * 2)),
                     with: .radialGradient(Gradient(colors: [Palette.lamp.opacity(0.6), Palette.lamp.opacity(0)]),
                                           center: c, startRadius: 0, endRadius: halo))
            ctx.fill(Path(roundedRect: lit, cornerRadius: 1.5), with: .color(Palette.lamp))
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

/// A battery on the ground line, three quarters full, the charge lit warm with a small bolt.
public struct BatteryIcon: View {
    public init() {}

    public var body: some View {
        Canvas { ctx, size in
            let p = scaled(CGRect(origin: .zero, size: size))
            let sx = size.width / 150, sy = size.height / 88
            var lines = Path()
            lines.move(to: p(8, 80)); lines.addLine(to: p(142, 80))
            lines.addRoundedRect(in: CGRect(origin: p(36, 34), size: CGSize(width: 72 * sx, height: 36 * sy)),
                                 cornerSize: CGSize(width: 7 * sx, height: 7 * sx))
            lines.move(to: p(112, 45)); lines.addLine(to: p(112, 59))
            ctx.stroke(lines, with: .color(Palette.ink), style: lineStyle)

            let charge = Path(roundedRect: CGRect(origin: p(42, 40), size: CGSize(width: 46 * sx, height: 24 * sy)),
                              cornerRadius: 3.5 * sx)
            var glow = ctx
            glow.addFilter(.shadow(color: Palette.lamp.opacity(0.9), radius: 6))
            glow.fill(charge, with: .color(Palette.lamp))
            var bolt = Path()
            bolt.move(to: p(68, 42)); bolt.addLine(to: p(60, 53)); bolt.addLine(to: p(67, 53))
            bolt.addLine(to: p(62, 62)); bolt.addLine(to: p(73, 50)); bolt.addLine(to: p(66, 50)); bolt.closeSubpath()
            ctx.fill(bolt, with: .color(Color(hex: 0x2A201A)))
        }
        .aspectRatio(150.0 / 88.0, contentMode: .fit)
    }
}
