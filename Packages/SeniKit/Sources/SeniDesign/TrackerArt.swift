import SeniCore
import SwiftUI

/// A small line drawing for each tracker, in the same hand as the status icons:
/// thin ink lines and one accent of light (neon in the current tint, or warm lamp light).
/// Unlit (not chosen) the accent goes dark and the drawing is shown faint by the caller.
public struct TrackerArt: View {
    public enum Motif: Sendable {
        case calendar, letter, hourglass, puff, swirl, pins, footsteps, coffee, tulip, moon, clock, voice, receipt, tally, pen
        case dumbbell, lamp, book, sunrise, glass, dishes, dinner, morning
    }

    let motif: Motif
    let isLit: Bool
    @Environment(\.neonTint) private var tint

    public init(_ motif: Motif, isLit: Bool) {
        self.motif = motif
        self.isLit = isLit
    }

    /// The drawing for a tracker: built-ins by id, custom ones by what they count.
    public init(for tracker: Tracker, isLit: Bool) {
        self.init(Self.motif(for: tracker), isLit: isLit)
    }

    public static func motif(for tracker: Tracker) -> Motif {
        switch tracker.id {
        case "together", "friends-since", "crew-since": .calendar
        case "missed": .letter
        case "reunion", "meetup": .hourglass
        case "fart": .puff
        case "poop": .swirl
        case "distance": .pins
        case "steps": .footsteps
        case "coffee": .coffee
        case "sorry": .tulip
        case "sleep": .moon
        case "late": .clock
        case "voice": .voice
        case "bill": .receipt
        case "gym": .dumbbell
        case "study": .lamp
        case "read": .book
        case "early": .sunrise
        case "water": .glass
        case "dishes": .dishes
        case "dinner": .dinner
        case "morning": .morning
        default:
            switch tracker.style {
            case .daysSince: .calendar
            case .daysUntil: .hourglass
            case .versus: .tally
            case .distance: .pins
            case .steps: .footsteps
            case .goal: .tally
            }
        }
    }

    public var body: some View {
        let neon = isLit ? Accent(fill: tint.mark.color, glow: tint.glow.color) : .off
        let warm = isLit ? Accent(fill: Palette.lamp, glow: Palette.lamp.opacity(0.9)) : .off
        Canvas { ctx, size in
            let d = Drawing(ctx: ctx, size: size)
            switch motif {
            case .calendar: d.calendar(neon)
            case .letter: d.letter(neon)
            case .hourglass: d.hourglass(warm)
            case .puff: d.puff(warm)
            case .swirl: d.swirl(warm)
            case .pins: d.pins(neon)
            case .footsteps: d.footsteps(warm)
            case .coffee: d.coffee(warm)
            case .tulip: d.tulip(neon)
            case .moon: d.moon(warm)
            case .clock: d.clock(warm)
            case .voice: d.voice(neon)
            case .receipt: d.receipt(warm)
            case .tally: d.tally(neon)
            case .pen: d.pen(neon)
            case .dumbbell: d.dumbbell(neon)
            case .lamp: d.lamp(warm)
            case .book: d.book(neon)
            case .sunrise: d.sunrise(warm)
            case .glass: d.glass(neon)
            case .dishes: d.dishes(neon)
            case .dinner: d.dinner(warm)
            case .morning: d.morning(warm)
            }
        }
        .aspectRatio(150.0 / 88.0, contentMode: .fit)
        .animation(Motion.ease(0.5), value: isLit)
        .accessibilityHidden(true)
    }
}

private struct Accent {
    let fill: Color
    let glow: Color?
    static let off = Accent(fill: Palette.ink.opacity(0.45), glow: nil)
}

/// Drawing helpers in the shared 150 × 88 design space.
private struct Drawing {
    let ctx: GraphicsContext
    let size: CGSize
    private let style = StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)

    init(ctx: GraphicsContext, size: CGSize) {
        self.ctx = ctx
        self.size = size
    }

    private var k: CGFloat { size.width / 150 }
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * size.width / 150, y: y * size.height / 88) }

    private func ink(_ path: Path) { ctx.stroke(path, with: .color(Palette.ink), style: style) }

    private func light(_ path: Path, _ a: Accent, stroke: Bool = false) {
        var c = ctx
        if let glow = a.glow { c.addFilter(.shadow(color: glow, radius: 5)) }
        if stroke { c.stroke(path, with: .color(a.fill), style: style) } else { c.fill(path, with: .color(a.fill)) }
    }

    private func heart(at c: CGPoint, r: CGFloat) -> Path {
        var h = Path()
        h.move(to: CGPoint(x: c.x, y: c.y + r * 1.2))
        h.addCurve(to: CGPoint(x: c.x - r * 1.6, y: c.y - r * 0.2),
                   control1: CGPoint(x: c.x - r * 0.6, y: c.y + r * 0.75), control2: CGPoint(x: c.x - r * 1.6, y: c.y + r * 0.4))
        h.addCurve(to: CGPoint(x: c.x, y: c.y - r * 0.55),
                   control1: CGPoint(x: c.x - r * 1.6, y: c.y - r * 1.25), control2: CGPoint(x: c.x - r * 0.3, y: c.y - r * 1.25))
        h.addCurve(to: CGPoint(x: c.x + r * 1.6, y: c.y - r * 0.2),
                   control1: CGPoint(x: c.x + r * 0.3, y: c.y - r * 1.25), control2: CGPoint(x: c.x + r * 1.6, y: c.y - r * 1.25))
        h.addCurve(to: CGPoint(x: c.x, y: c.y + r * 1.2),
                   control1: CGPoint(x: c.x + r * 1.6, y: c.y + r * 0.4), control2: CGPoint(x: c.x + r * 0.6, y: c.y + r * 0.75))
        h.closeSubpath()
        return h
    }

    private func circle(_ c: CGPoint, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
    }

    // MARK: Motifs

    /// A tear-off calendar page, a small heart on the day.
    func calendar(_ a: Accent) {
        var l = Path()
        l.addRoundedRect(in: CGRect(origin: p(50, 16), size: CGSize(width: 50 * k, height: 62 * k)),
                         cornerSize: CGSize(width: 4 * k, height: 4 * k))
        l.move(to: p(50, 30)); l.addLine(to: p(100, 30))
        l.move(to: p(62, 10)); l.addLine(to: p(62, 21))
        l.move(to: p(88, 10)); l.addLine(to: p(88, 21))
        ink(l)
        light(heart(at: p(75, 52), r: 6.5 * k), a)
    }

    /// An envelope sealed with a heart.
    func letter(_ a: Accent) {
        var l = Path()
        l.addRoundedRect(in: CGRect(origin: p(38, 22), size: CGSize(width: 74 * k, height: 54 * k)),
                         cornerSize: CGSize(width: 3 * k, height: 3 * k))
        l.move(to: p(39, 24)); l.addLine(to: p(75, 52)); l.addLine(to: p(111, 24))
        ink(l)
        light(heart(at: p(75, 53), r: 6 * k), a)
    }

    /// An hourglass, warm sand running.
    func hourglass(_ a: Accent) {
        var l = Path()
        l.move(to: p(56, 12)); l.addLine(to: p(94, 12))
        l.move(to: p(56, 78)); l.addLine(to: p(94, 78))
        l.move(to: p(61, 12)); l.addCurve(to: p(75, 45), control1: p(61, 30), control2: p(72, 38))
        l.addCurve(to: p(61, 78), control1: p(72, 52), control2: p(61, 60))
        l.move(to: p(89, 12)); l.addCurve(to: p(75, 45), control1: p(89, 30), control2: p(78, 38))
        l.addCurve(to: p(89, 78), control1: p(78, 52), control2: p(89, 60))
        ink(l)
        var sand = Path()
        sand.move(to: p(65, 76)); sand.addQuadCurve(to: p(85, 76), control: p(75, 60)); sand.closeSubpath()
        sand.move(to: p(68, 22)); sand.addQuadCurve(to: p(82, 22), control: p(75, 32)); sand.closeSubpath()
        light(sand, a)
        var stream = Path()
        stream.move(to: p(75, 46)); stream.addLine(to: p(75, 66))
        light(stream, a, stroke: true)
    }

    /// A little cloud puff hurrying off, two specks of light.
    func puff(_ a: Accent) {
        var l = Path()
        l.move(to: p(66, 62))
        l.addCurve(to: p(64, 42), control1: p(56, 62), control2: p(54, 46))
        l.addCurve(to: p(84, 28), control1: p(64, 30), control2: p(76, 24))
        l.addCurve(to: p(106, 38), control1: p(92, 22), control2: p(106, 26))
        l.addCurve(to: p(102, 62), control1: p(116, 44), control2: p(112, 60))
        l.closeSubpath()
        for (x, y, w) in [(30.0, 38.0, 20.0), (24.0, 50.0, 28.0), (32.0, 62.0, 18.0)] {
            l.move(to: p(CGFloat(x), CGFloat(y))); l.addLine(to: p(CGFloat(x + w), CGFloat(y)))
        }
        ink(l)
        light(circle(p(118, 24), 2.4 * k), a)
        light(circle(p(124, 36), 1.6 * k), a)
    }

    /// Kaka: a soft three-tier swirl with a curled tip, one warm sparkle beside it (cute, not crude).
    func swirl(_ a: Accent) {
        var l = Path()
        // base tier
        l.move(to: p(48, 76))
        l.addCurve(to: p(52, 60), control1: p(40, 76), control2: p(40, 62))
        l.addLine(to: p(98, 60))
        l.addCurve(to: p(102, 76), control1: p(110, 62), control2: p(110, 76))
        l.closeSubpath()
        // middle tier
        l.move(to: p(56, 60))
        l.addCurve(to: p(60, 44), control1: p(48, 58), control2: p(50, 45))
        l.addLine(to: p(90, 44))
        l.addCurve(to: p(94, 60), control1: p(100, 45), control2: p(102, 58))
        // top tier and the curled tip
        l.move(to: p(63, 44))
        l.addCurve(to: p(70, 30), control1: p(56, 42), control2: p(60, 31))
        l.addCurve(to: p(86, 34), control1: p(76, 29), control2: p(84, 28))
        l.addCurve(to: p(87, 44), control1: p(92, 37), control2: p(92, 43))
        l.move(to: p(72, 30))
        l.addCurve(to: p(78, 16), control1: p(72, 24), control2: p(80, 22))
        ink(l)
        var star = Path()
        let c = p(116, 30), R = 4.2 * k, r = 1.7 * k
        for i in 0..<8 {
            let ang = -CGFloat.pi / 2 + CGFloat(i) * .pi / 4
            let rad = i.isMultiple(of: 2) ? R : r
            let pt = CGPoint(x: c.x + cos(ang) * rad, y: c.y + sin(ang) * rad)
            i == 0 ? star.move(to: pt) : star.addLine(to: pt)
        }
        star.closeSubpath()
        light(star, a)
        light(circle(p(124, 44), 1.5 * k), a)
    }

    /// Two map pins joined by a dotted arc, a small heart riding the middle: the distance.
    func pins(_ a: Accent) {
        func pin(_ x: CGFloat, _ y: CGFloat) -> Path {
            var l = Path()
            l.move(to: p(x, y + 16))
            l.addCurve(to: p(x - 9, y - 1), control1: p(x - 4, y + 9), control2: p(x - 9, y + 5))
            l.addCurve(to: p(x + 9, y - 1), control1: p(x - 9, y - 13), control2: p(x + 9, y - 13))
            l.addCurve(to: p(x, y + 16), control1: p(x + 9, y + 5), control2: p(x + 4, y + 9))
            l.addPath(circle(p(x, y - 1), 3 * k))
            return l
        }
        var l = pin(36, 52)
        l.addPath(pin(114, 40))
        ink(l)
        var arc = Path()
        arc.move(to: p(38, 72)); arc.addCurve(to: p(112, 60), control1: p(60, 86), control2: p(96, 80))
        ctx.stroke(arc, with: .color(Palette.ink), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, dash: [0.5, 7 * k]))
        light(heart(at: p(75, 78), r: 4.6 * k), a)
    }

    /// Shoe prints walking to the right, left-right-left-right; the newest one warm.
    func footsteps(_ a: Accent) {
        func print(_ x: CGFloat, _ y: CGFloat) -> Path {
            var f = Path()
            f.addEllipse(in: CGRect(x: -6.5, y: -16, width: 13, height: 18))   // sole
            f.addEllipse(in: CGRect(x: -5, y: 5, width: 10, height: 10))       // heel
            let t = CGAffineTransform(translationX: p(x, y).x, y: p(x, y).y).rotated(by: 0.22).scaledBy(x: k, y: k)
            return f.applying(t)
        }
        var l = Path()
        l.addPath(print(40, 66))
        l.addPath(print(64, 44))
        l.addPath(print(88, 66))
        ink(l)
        light(print(112, 44), a, stroke: true)
    }

    /// A cup on a saucer, warm steam.
    func coffee(_ a: Accent) {
        var l = Path()
        l.move(to: p(44, 76)); l.addLine(to: p(104, 76))
        l.move(to: p(50, 44)); l.addLine(to: p(54, 68))
        l.addQuadCurve(to: p(90, 68), control: p(72, 76))
        l.addLine(to: p(94, 44)); l.addLine(to: p(50, 44))
        l.move(to: p(93, 50)); l.addQuadCurve(to: p(92, 62), control: p(108, 54))
        ink(l)
        var steam = Path()
        for x in [64.0, 78.0] {
            steam.move(to: p(CGFloat(x), 36))
            steam.addCurve(to: p(CGFloat(x), 12), control1: p(CGFloat(x) - 6, 28), control2: p(CGFloat(x) + 6, 20))
        }
        light(steam, a, stroke: true)
    }

    /// A single tulip: an apology.
    func tulip(_ a: Accent) {
        var l = Path()
        l.move(to: p(75, 80)); l.addLine(to: p(75, 44))
        l.move(to: p(75, 70)); l.addQuadCurve(to: p(56, 52), control: p(60, 68))
        l.addQuadCurve(to: p(75, 62), control: p(70, 52))
        ink(l)
        var bloom = Path()
        bloom.move(to: p(75, 44))
        bloom.addCurve(to: p(62, 20), control1: p(64, 44), control2: p(60, 32))
        bloom.addLine(to: p(69, 26)); bloom.addLine(to: p(75, 16)); bloom.addLine(to: p(81, 26)); bloom.addLine(to: p(88, 20))
        bloom.addCurve(to: p(75, 44), control1: p(90, 32), control2: p(86, 44))
        light(bloom, a, stroke: true)
    }

    /// A crescent moon, two z's, one warm star.
    func moon(_ a: Accent) {
        var l = Path()
        l.move(to: p(74, 14))
        l.addCurve(to: p(74, 74), control1: p(30, 10), control2: p(30, 78))
        l.addCurve(to: p(74, 14), control1: p(52, 64), control2: p(52, 26))
        l.move(to: p(94, 30)); l.addLine(to: p(104, 30)); l.addLine(to: p(94, 40)); l.addLine(to: p(104, 40))
        l.move(to: p(110, 14)); l.addLine(to: p(117, 14)); l.addLine(to: p(110, 21)); l.addLine(to: p(117, 21))
        ink(l)
        var star = Path()
        let c = p(38, 22), R = 4.6 * k, r = 1.9 * k
        for i in 0..<10 {
            let ang = -CGFloat.pi / 2 + CGFloat(i) * .pi / 5
            let rad = i.isMultiple(of: 2) ? R : r
            let pt = CGPoint(x: c.x + cos(ang) * rad, y: c.y + sin(ang) * rad)
            i == 0 ? star.move(to: pt) : star.addLine(to: pt)
        }
        star.closeSubpath()
        light(star, a)
    }

    /// An alarm clock running late.
    func clock(_ a: Accent) {
        var l = circle(p(75, 47), 26 * k)
        l.move(to: p(75, 47)); l.addLine(to: p(75, 31))
        l.move(to: p(75, 47)); l.addLine(to: p(87, 53))
        l.move(to: p(52, 22)); l.addQuadCurve(to: p(64, 14), control: p(54, 14))
        l.move(to: p(98, 22)); l.addQuadCurve(to: p(86, 14), control: p(96, 14))
        l.move(to: p(58, 70)); l.addLine(to: p(53, 78))
        l.move(to: p(92, 70)); l.addLine(to: p(97, 78))
        ink(l)
        light(circle(p(75, 47), 2.8 * k), a)
    }

    /// A voice note: a waveform, its middle lit.
    func voice(_ a: Accent) {
        let heights: [CGFloat] = [8, 16, 26, 40, 54, 40, 30, 18, 10]
        var l = Path(), mid = Path()
        for (i, h) in heights.enumerated() {
            let x = 39 + CGFloat(i) * 9
            var line = Path()
            line.move(to: p(x, 46 - h / 2)); line.addLine(to: p(x, 46 + h / 2))
            if (3...5).contains(i) { mid.addPath(line) } else { l.addPath(line) }
        }
        ink(l)
        light(mid, a, stroke: true)
    }

    /// A receipt and a warm coin: who paid.
    func receipt(_ a: Accent) {
        var l = Path()
        l.move(to: p(54, 76)); l.addLine(to: p(54, 12)); l.addLine(to: p(92, 12)); l.addLine(to: p(92, 76))
        var x: CGFloat = 92
        var down = true
        while x > 54 {
            let nx = max(x - 6.33, 54)
            l.addLine(to: p(nx, down ? 70 : 76))
            down.toggle()
            x = nx
        }
        for (y, w) in [(26.0, 26.0), (36.0, 18.0), (46.0, 22.0)] {
            l.move(to: p(62, CGFloat(y))); l.addLine(to: p(62 + CGFloat(w), CGFloat(y)))
        }
        ink(l)
        light(circle(p(104, 64), 9 * k), a)
        var mark = Path()
        mark.move(to: p(104, 59)); mark.addLine(to: p(104, 69))
        ctx.stroke(mark, with: .color(Palette.background), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
    }

    /// Tally marks: anything they count themselves.
    func tally(_ a: Accent) {
        var l = Path()
        for i in 0..<4 {
            let x = 52 + CGFloat(i) * 13
            l.move(to: p(x, 22)); l.addLine(to: p(x + 2, 70))
        }
        ink(l)
        var strike = Path()
        strike.move(to: p(44, 60)); strike.addLine(to: p(106, 32))
        light(strike, a, stroke: true)
    }

    /// A pen writing a line of light: "Kendin yaz".
    func pen(_ a: Accent) {
        var l = Path()
        l.move(to: p(52, 66)); l.addLine(to: p(92, 18)); l.addLine(to: p(102, 26)); l.addLine(to: p(62, 74)); l.closeSubpath()
        l.move(to: p(84, 27)); l.addLine(to: p(94, 35))
        ink(l)
        var line = Path()
        line.move(to: p(55, 76))
        line.addCurve(to: p(124, 72), control1: p(80, 82), control2: p(100, 64))
        light(line, a, stroke: true)
    }

    // MARK: Goals

    /// A dumbbell on the floor line, its grip lit.
    func dumbbell(_ a: Accent) {
        var l = Path()
        l.move(to: p(34, 76)); l.addLine(to: p(116, 76))
        for x in [44.0, 96.0] {
            l.addRoundedRect(in: CGRect(origin: p(CGFloat(x), 30), size: CGSize(width: 10 * k, height: 36 * k)),
                             cornerSize: CGSize(width: 3 * k, height: 3 * k))
        }
        for x in [36.0, 106.0] {
            l.addRoundedRect(in: CGRect(origin: p(CGFloat(x), 38), size: CGSize(width: 8 * k, height: 20 * k)),
                             cornerSize: CGSize(width: 2.5 * k, height: 2.5 * k))
        }
        ink(l)
        var grip = Path()
        grip.move(to: p(56, 48)); grip.addLine(to: p(94, 48))
        light(grip, a, stroke: true)
    }

    /// A desk lamp leaning over, its bulb glowing warm.
    func lamp(_ a: Accent) {
        var l = Path()
        l.move(to: p(46, 78)); l.addLine(to: p(78, 78))
        l.move(to: p(62, 78)); l.addLine(to: p(56, 50)); l.addLine(to: p(82, 26))
        l.move(to: p(78, 18)); l.addLine(to: p(104, 40)); l.addLine(to: p(94, 46)); l.addLine(to: p(72, 26)); l.closeSubpath()
        ink(l)
        light(circle(p(97, 49), 4.2 * k), a)
        var beam = Path()
        beam.move(to: p(92, 58)); beam.addLine(to: p(88, 66))
        beam.move(to: p(102, 58)); beam.addLine(to: p(106, 66))
        light(beam, a, stroke: true)
    }

    /// An open book, a ribbon of light down its middle.
    func book(_ a: Accent) {
        var l = Path()
        l.move(to: p(75, 26))
        l.addCurve(to: p(36, 24), control1: p(64, 18), control2: p(48, 18))
        l.addLine(to: p(36, 70))
        l.addCurve(to: p(75, 72), control1: p(48, 64), control2: p(64, 64))
        l.addCurve(to: p(114, 70), control1: p(86, 64), control2: p(102, 64))
        l.addLine(to: p(114, 24))
        l.addCurve(to: p(75, 26), control1: p(102, 18), control2: p(86, 18))
        l.move(to: p(75, 26)); l.addLine(to: p(75, 72))
        for y in [34.0, 42.0, 50.0] {
            l.move(to: p(46, CGFloat(y))); l.addLine(to: p(66, CGFloat(y) - 1))
            l.move(to: p(84, CGFloat(y) - 1)); l.addLine(to: p(104, CGFloat(y)))
        }
        ink(l)
        var ribbon = Path()
        ribbon.move(to: p(80, 70)); ribbon.addLine(to: p(80, 82)); ribbon.addLine(to: p(83, 78)); ribbon.addLine(to: p(86, 82)); ribbon.addLine(to: p(86, 68))
        light(ribbon, a, stroke: true)
    }

    /// The sun half over the horizon, warm.
    func sunrise(_ a: Accent) {
        var l = Path()
        l.move(to: p(30, 66)); l.addLine(to: p(120, 66))
        l.move(to: p(46, 76)); l.addLine(to: p(104, 76))
        for ang in stride(from: 200.0, through: 340.0, by: 35.0) {
            let r = ang * .pi / 180
            let c = p(75, 66)
            l.move(to: CGPoint(x: c.x + cos(r) * 26 * k, y: c.y + sin(r) * 26 * k))
            l.addLine(to: CGPoint(x: c.x + cos(r) * 36 * k, y: c.y + sin(r) * 36 * k))
        }
        ink(l)
        var sun = Path()
        sun.addArc(center: p(75, 66), radius: 17 * k, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        sun.closeSubpath()
        light(sun, a)
    }

    /// Bulaşık: three plates stacked, soap bubbles rising off them.
    func dishes(_ a: Accent) {
        var l = Path()
        l.move(to: p(40, 76)); l.addLine(to: p(110, 76))
        for y in [70.0, 61.0, 52.0] {
            let y = CGFloat(y)
            l.move(to: p(46, y)); l.addQuadCurve(to: p(104, y), control: p(75, y + 9))
            l.addLine(to: p(46, y))
        }
        ink(l)
        var bubbles = Path()
        bubbles.addPath(circle(p(90, 36), 6 * k))
        bubbles.addPath(circle(p(103, 22), 4 * k))
        bubbles.addPath(circle(p(80, 20), 3 * k))
        light(bubbles, a, stroke: true)
    }

    /// Ne yesek: a plate between a fork and a knife, a question lit on it.
    func dinner(_ a: Accent) {
        var l = Path()
        l.addPath(circle(p(75, 46), 26 * k))
        // fork
        l.move(to: p(34, 78)); l.addLine(to: p(34, 36))
        l.move(to: p(28, 14)); l.addLine(to: p(28, 30)); l.addQuadCurve(to: p(40, 30), control: p(34, 40))
        l.addLine(to: p(40, 14))
        l.move(to: p(34, 14)); l.addLine(to: p(34, 30))
        // knife
        l.move(to: p(116, 78)); l.addLine(to: p(116, 14))
        l.addQuadCurve(to: p(116, 46), control: p(126, 30))
        ink(l)
        var q = Path()
        q.move(to: p(68, 40)); q.addQuadCurve(to: p(75, 33), control: p(68, 33))
        q.addQuadCurve(to: p(82, 40), control: p(82, 33))
        q.addQuadCurve(to: p(75, 48), control: p(82, 45))
        q.addLine(to: p(75, 52))
        q.addPath(circle(p(75, 59), 1.2 * k))
        light(q, a, stroke: true)
    }

    /// Günaydın: a message bubble with the morning sun in it.
    func morning(_ a: Accent) {
        var l = Path()
        l.addRoundedRect(in: CGRect(origin: p(40, 14), size: CGSize(width: 70 * k, height: 48 * k)),
                         cornerSize: CGSize(width: 12 * k, height: 12 * k))
        l.move(to: p(54, 62)); l.addLine(to: p(48, 76)); l.addLine(to: p(66, 62))
        ink(l)
        var sun = Path()
        sun.addArc(center: p(75, 46), radius: 10 * k, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        sun.closeSubpath()
        light(sun, a)
        var rays = Path()
        for ang in stride(from: 205.0, through: 335.0, by: 32.5) {
            let r = ang * .pi / 180
            let c = p(75, 46)
            rays.move(to: CGPoint(x: c.x + cos(r) * 15 * k, y: c.y + sin(r) * 15 * k))
            rays.addLine(to: CGPoint(x: c.x + cos(r) * 21 * k, y: c.y + sin(r) * 21 * k))
        }
        light(rays, a, stroke: true)
    }

    /// A glass, the water in it lit.
    func glass(_ a: Accent) {
        var l = Path()
        l.move(to: p(56, 14)); l.addLine(to: p(62, 78)); l.addLine(to: p(88, 78)); l.addLine(to: p(94, 14))
        ink(l)
        var water = Path()
        water.move(to: p(58.6, 40))
        water.addQuadCurve(to: p(75, 40), control: p(66, 36))
        water.addQuadCurve(to: p(91.4, 40), control: p(84, 44))
        water.addLine(to: p(88, 76)); water.addLine(to: p(62, 76)); water.closeSubpath()
        var c = ctx
        if let glow = a.glow { c.addFilter(.shadow(color: glow, radius: 5)) }
        c.fill(water, with: .color(a.fill.opacity(0.28)))
        var surface = Path()
        surface.move(to: p(58.6, 40))
        surface.addQuadCurve(to: p(75, 40), control: p(66, 36))
        surface.addQuadCurve(to: p(91.4, 40), control: p(84, 44))
        light(surface, a, stroke: true)
    }
}
