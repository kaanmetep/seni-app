#if os(iOS)
import SeniCloud
import SeniCore
import SeniDesign
import SwiftUI

/// Home while the other person hasn't joined (Kaan 2026-12-08: "just four cards? make the
/// waiting and the key something special"). The one thing that matters right now is getting
/// them in, so it leads the screen: a thread of light that runs from this side and ends in an
/// open, slowly breathing knot (their end, not tied yet), whom we're waiting for, the key set
/// like something worth keeping, and the two ways to send it.
struct WaitingHero: View {
    let snapshot: CornerSnapshot
    @State private var copied = 0
    @Environment(\.neonTint) private var tint

    private var key: String { InviteCode.display(snapshot.inviteCode) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WaitingThread()
                .frame(height: 34)
                .padding(.horizontal, -22)
                .padding(.top, 4)

            Text(verbatim: HomeCopy.waitingTitle(snapshot))
                .font(Typography.serif(26))
                .tracking(-0.5)
                .foregroundStyle(Palette.ink)
                .padding(.top, 18)
            Text("Bu anahtarla katıldığı an, ikiniz de burada canlanırsınız.")
                .font(Typography.small)
                .foregroundStyle(Palette.mute)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 5)

            // the key: big, spaced, readable aloud
            Button {
                UIPasteboard.general.string = snapshot.inviteCode
                withAnimation(Motion.ease(0.3)) { copied += 1 }
            } label: {
                HStack(alignment: .firstTextBaseline) {
                    Text(verbatim: key)
                        .font(Typography.serif(34))
                        .tracking(3)
                        .foregroundStyle(Palette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: 8)
                    Text(copied > 0 ? "Kopyalandı" : "Kopyala")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(copied > 0 ? tint.glow.color : Palette.mute)
                        .contentTransition(.opacity)
                }
                .padding(.vertical, 16)
                .overlay(alignment: .top) { Hairline() }
                .overlay(alignment: .bottom) { Hairline() }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .sensoryFeedback(.success, trigger: copied)
            .padding(.top, 18)
            .accessibilityLabel(Text("Davet anahtarı \(key), kopyala"))

            ShareLink(item: HomeCopy.inviteURL(snapshot), message: Text(verbatim: HomeCopy.shareMessage(snapshot)),
                      preview: ShareInvite.preview(code: key)) {
                HStack(spacing: 8) {
                    Text("Davet et")
                    Image(systemName: "arrow.up.right").font(.system(size: 13, weight: .semibold))
                }
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Palette.background)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(Capsule().fill(Palette.ink))
            }
            .buttonStyle(PressStyle())
            .padding(.top, 18)
        }
        .padding(.horizontal, 22)
        .padding(.top, 18)
        .padding(.bottom, 22)
        .background(TileSurface(radius: 28))
    }
}

/// A thread of the tint from the left that thins out toward the right and ends in an open
/// ring, breathing slowly: the other end, waiting to be tied.
private struct WaitingThread: View {
    @Environment(\.neonTint) private var tint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            let breath = reduceMotion ? 0.5 : 0.5 + 0.5 * sin(t * 2 * .pi / 3.2)
            Canvas { g, size in
                let y = size.height / 2
                let end = CGPoint(x: size.width - 42, y: y)
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y))
                line.addCurve(to: CGPoint(x: end.x - 9, y: y),
                              control1: CGPoint(x: size.width * 0.35, y: y - 10),
                              control2: CGPoint(x: size.width * 0.6, y: y + 8))
                let shade = GraphicsContext.Shading.linearGradient(
                    Gradient(colors: [tint.glow.color.opacity(0.0), tint.glow.color.opacity(0.9), tint.glow.color.opacity(0.25)]),
                    startPoint: .zero, endPoint: CGPoint(x: end.x, y: 0))
                // glow under, line over
                g.stroke(line, with: .linearGradient(
                    Gradient(colors: [tint.bloom.color.opacity(0), tint.bloom.color.opacity(0.35), tint.bloom.color.opacity(0.05)]),
                    startPoint: .zero, endPoint: CGPoint(x: end.x, y: 0)), style: StrokeStyle(lineWidth: 7, lineCap: .round))
                g.stroke(line, with: shade, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                // the open ring: their end
                let r: CGFloat = 8
                let halo = r * (2.4 + 0.8 * breath)
                g.fill(Path(ellipseIn: CGRect(x: end.x - halo, y: y - halo, width: halo * 2, height: halo * 2)),
                       with: .radialGradient(Gradient(colors: [tint.glow.color.opacity(0.22 * breath), .clear]),
                                             center: end, startRadius: 0, endRadius: halo))
                g.stroke(Path(ellipseIn: CGRect(x: end.x - r, y: y - r, width: r * 2, height: r * 2)),
                         with: .color(Palette.ink.opacity(0.35 + 0.35 * breath)), lineWidth: 1.3)
            }
        }
        .accessibilityHidden(true)
    }
}
#endif
