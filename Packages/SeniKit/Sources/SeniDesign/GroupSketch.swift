import SwiftUI
import SeniCore

/// One group's line drawing (house · calendar · sunrise · podium on a short stretch of ground),
/// the same pen as the onboarding intro, for the home's group cards. It pens itself in once and
/// a glint of the tint runs through it; `lit` keeps it softly glowing (something new inside).
///
/// The drawings are copied from SeniOnboarding/Steps/GroupDecor.swift (`Scene.motifs`, frame 0)
/// so home doesn't depend on onboarding. TODO: move GroupDecor's sheet into SeniDesign and use
/// this one source from both.
public struct GroupSketch: View {
    let group: TrackerGroup
    let lit: Bool
    /// nil = already drawn.
    let delay: Double?

    @State private var drawn = false
    @State private var glint = false
    @Environment(\.neonTint) private var tint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ group: TrackerGroup, lit: Bool = false, delay: Double? = nil) {
        self.group = group
        self.lit = lit
        self.delay = delay
    }

    public var body: some View {
        let frame = GroupSheet.frame(group)
        let shape = SketchShape(draw: frame.draw, viewport: frame.viewport).trim(from: 0, to: drawn ? 1 : 0)
        let style = StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round)
        ZStack {
            shape.stroke(lit ? tint.glow.color.opacity(0.9) : Palette.ink.opacity(0.5), style: style)
            shape.stroke(tint.glow.color, style: style)
                .shadow(color: tint.glow.color.opacity(0.9), radius: 6)
                .opacity(glint ? 1 : 0)
        }
        .shadow(color: tint.glow.color.opacity(lit ? 0.6 : 0), radius: 8)
        .animation(Motion.ease(0.8), value: lit)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            guard let delay, !reduceMotion else { drawn = true; return }
            try? await Task.sleep(for: .seconds(delay))
            withAnimation(.easeInOut(duration: 1.1)) { drawn = true }
            try? await Task.sleep(for: .seconds(0.75))
            withAnimation(.easeOut(duration: 0.3)) { glint = true }
            try? await Task.sleep(for: .seconds(0.35))
            withAnimation(Motion.ease(1.2)) { glint = false }
        }
    }
}

// MARK: - Drawing (390 × 320 sheet, horizon at y = 200)

struct SketchPen {
    let rect: CGRect
    let origin: CGPoint
    let scale: CGFloat

    /// One part of the sheet, fitted and centred in the view.
    init(_ viewport: CGRect, in rect: CGRect) {
        self.rect = rect
        scale = min(rect.width / viewport.width, rect.height / viewport.height)
        origin = CGPoint(x: viewport.minX - (rect.width / scale - viewport.width) / 2,
                         y: viewport.minY - (rect.height / scale - viewport.height) / 2)
    }

    func callAsFunction(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: rect.minX + (x - origin.x) * scale, y: rect.minY + (y - origin.y) * scale)
    }
}

struct SketchShape: Shape {
    let draw: @Sendable (SketchPen, inout Path) -> Void
    let viewport: CGRect

    func path(in rect: CGRect) -> Path {
        var path = Path()
        draw(SketchPen(viewport, in: rect), &path)
        return path
    }
}

private extension Path {
    mutating func line(_ pen: SketchPen, _ points: (CGFloat, CGFloat)...) {
        guard let first = points.first else { return }
        move(to: pen(first.0, first.1))
        for p in points.dropFirst() { addLine(to: pen(p.0, p.1)) }
    }

    mutating func arc(_ pen: SketchPen, _ cx: CGFloat, _ cy: CGFloat, r: CGFloat, ry: CGFloat? = nil,
                      from a: Double, to b: Double, join: Bool = false) {
        let steps = max(8, Int(abs(b - a) / 6))
        for i in 0...steps {
            let t = (a + (b - a) * Double(i) / Double(steps)) * .pi / 180
            let p = pen(cx + r * CGFloat(cos(t)), cy + (ry ?? r) * CGFloat(sin(t)))
            if i == 0 && !join { move(to: p) } else { addLine(to: p) }
        }
    }

    mutating func box(_ pen: SketchPen, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
        line(pen, (x, y), (x + w, y), (x + w, y + h), (x, y + h), (x, y))
    }
}

enum GroupSheet {
    typealias Frame = (viewport: CGRect, draw: @Sendable (SketchPen, inout Path) -> Void)

    static func frame(_ group: TrackerGroup) -> Frame {
        func standing(_ r: CGRect, _ draw: @escaping @Sendable (SketchPen, inout Path) -> Void) -> Frame {
            (r, { p, path in path.line(p, (r.minX, 200), (r.maxX, 200)); draw(p, &path) })
        }
        switch group {
        case .now: return standing(CGRect(x: 4, y: 84, width: 156, height: 118), house)
        case .numbers: return standing(CGRect(x: 24, y: 98, width: 112, height: 104), calendar)
        case .goals: return standing(CGRect(x: 214, y: 140, width: 112, height: 96), sunrise)
        case .leagues: return standing(CGRect(x: 96, y: 92, width: 198, height: 110), podium)
        }
    }

    static func house(_ p: SketchPen, _ path: inout Path) {
        path.line(p, (34, 200), (34, 134))
        path.line(p, (128, 134), (128, 200))
        path.line(p, (22, 140), (81, 90), (140, 140))
        path.line(p, (106, 109), (106, 92), (117, 92), (117, 118))
        path.line(p, (66, 200), (66, 166), (86, 166), (86, 200))
        path.box(p, 99, 150, 17, 14)
    }

    static func calendar(_ p: SketchPen, _ path: inout Path) {
        path.addRoundedRect(in: CGRect(origin: p(36, 112), size: CGSize(width: 86 * p.scale, height: 84 * p.scale)),
                            cornerSize: CGSize(width: 6 * p.scale, height: 6 * p.scale))
        path.line(p, (36, 132), (122, 132))
        path.line(p, (58, 104), (58, 120))
        path.line(p, (100, 104), (100, 120))
        path.line(p, (48, 196), (44, 200))
        path.line(p, (110, 196), (114, 200))
        for (row, y) in [146, 162, 180].enumerated() {
            for x in [52, 70, 88, 106] where !(row == 1 && x == 88) {
                path.line(p, (CGFloat(x) - 2, CGFloat(y)), (CGFloat(x) + 2, CGFloat(y)))
            }
        }
        path.arc(p, 88, 162, r: 9, ry: 7.5, from: -60, to: 290)
        path.line(p, (86, 162), (90, 162))
    }

    static func sunrise(_ p: SketchPen, _ path: inout Path) {
        path.arc(p, 270, 200, r: 38, from: 180, to: 360)
        for deg in stride(from: 200.0, through: 340.0, by: 23.3) {
            let t = deg * .pi / 180
            path.line(p, (270 + 48 * CGFloat(cos(t)), 200 + 48 * CGFloat(sin(t))),
                      (270 + 60 * CGFloat(cos(t)), 200 + 60 * CGFloat(sin(t))))
        }
        path.line(p, (238, 212), (302, 212))
        path.line(p, (250, 222), (290, 222))
        path.line(p, (261, 232), (279, 232))
    }

    static func podium(_ p: SketchPen, _ path: inout Path) {
        path.line(p, (110, 200), (110, 172), (165, 172))
        path.line(p, (165, 200), (165, 150), (225, 150), (225, 200))
        path.line(p, (225, 182), (280, 182), (280, 200))
        path.move(to: p(181, 100))
        path.addQuadCurve(to: p(195, 127), control: p(181, 124))
        path.addQuadCurve(to: p(209, 100), control: p(209, 124))
        path.addLine(to: p(181, 100))
        path.move(to: p(181, 104)); path.addQuadCurve(to: p(185, 117), control: p(168, 106))
        path.move(to: p(209, 104)); path.addQuadCurve(to: p(205, 117), control: p(222, 106))
        path.line(p, (195, 127), (195, 140))
        path.box(p, 185, 140, 20, 7)
    }
}
