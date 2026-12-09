import SwiftUI

/// The wall behind a neon sign: dark plaster that only shows where the sign's light falls on it.
///
/// The light comes mostly from `source`: a wide, soft copy of the tube itself, placed by the caller
/// exactly where the tube is. So the light hugs the shape (brightest right beside the stroke) and
/// the inside of the figure stays dark, which keeps the tube crisp against its own darkness.
/// A very faint ambient pool sits under it. The plaster's texture (trowel marks, grit) shades only
/// the lit wall. The light is a little desaturated so the tube's own color stands apart from it.
/// Comes up softly when it appears (and when `isLit` turns on). Follows the current tint.
public struct WallLight<Source: View>: View {
    let isLit: Bool
    /// `false`: smooth light, no plaster (2026-12-08, Kaan: at phone size the texture read as noise
    /// and the desaturated light as a grey haze around the heart).
    let textured: Bool
    let source: Source
    @State private var lit = false
    @Environment(\.neonTint) private var tint

    public init(isLit: Bool, textured: Bool = true, @ViewBuilder source: () -> Source) {
        self.isLit = isLit
        self.textured = textured
        self.source = source()
    }

    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let light = ZStack {
                // faint ambient: the room isn't pitch black around the sign
                Ellipse()
                    .fill(EllipticalGradient(stops: [.init(color: tint.glow.color.opacity(0.09), location: 0),
                                                     .init(color: tint.glow.color.opacity(0.03), location: 0.55),
                                                     .init(color: .clear, location: 1)],
                                             center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5))
                source
            }
            .frame(width: w, height: h)
            if !textured {
                // light simply added to the dark wall, in its own color
                source.frame(width: w, height: h).blendMode(.plusLighter)
            } else {
            let light = light.saturation(0.6)
            // brightness = light × (smooth part + plaster): the texture shades only the lit wall
            ZStack {
                light.opacity(0.45)
                light
                    .opacity(0.55)
                    .mask {
                        Self.texture
                            .resizable()
                            .scaledToFill()
                            .frame(width: w, height: h)
                            .clipped()
                            .contrast(1.5)
                            .luminanceToAlpha()
                    }
            }
            .frame(width: w, height: h)
            }
        }
        .opacity(lit ? 1 : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { if isLit { withAnimation(.easeOut(duration: 1.0)) { lit = true } } }
        .onChange(of: isLit) { _, on in withAnimation(.easeInOut(duration: on ? 1.8 : 0.4)) { lit = on } }
    }

    static var texture: Image { WallTexture.image }
}

/// Plain PNG in Resources (not an asset catalog), so it is read from the file:
/// `Image(_:bundle:)` only looks in asset catalogs and would draw nothing.
enum WallTexture {
    static let image: Image = {
        #if canImport(UIKit)
        if let path = Bundle.module.path(forResource: "wall", ofType: "png"),
           let image = UIImage(contentsOfFile: path) {
            return Image(uiImage: image)
        }
        #endif
        return Image(systemName: "square")
    }()
}

