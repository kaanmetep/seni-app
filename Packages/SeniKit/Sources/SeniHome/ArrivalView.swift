#if os(iOS)
import SeniCloud
import SeniCore
import SeniDesign
import SwiftUI

/// The moment the invite worked: the other person joined. Shown once, full screen, over home.
///
/// Rebuilt with the first screen's care (Kaan 2026-12-08: "not nice at all"). This is the
/// payoff of the open ring on the waiting card, so it is the same sign as the very first
/// screen, now whole: the glass heart writes itself in, large, and closes with a heartbeat.
/// Only then their name, lit in the sign's pink as it lands and cooling to ink (the only
/// word that glows), one quiet line, and the way home. Nothing else; no glow from a corner.
struct ArrivalView: View {
    let member: CornerSnapshot.Member
    let kind: ConnectionKind
    let onClose: () -> Void

    @Environment(\.neonTint) private var tint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The heart is drawn by now; the words follow.
    private var heartDone: Double { reduceMotion ? 0.2 : 0.4 + 2.2 }

    private var first: String { member.name.split(separator: " ").first.map(String.init) ?? member.name }

    var body: some View {
        ZStack {
            SeniBackground(strength: 0)
            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: 0)
                ThreadMark(kind.figure, writesIn: !reduceMotion, delay: 0.4, duration: 2.2, width: 4.2,
                           span: .centered, tube: true, glints: false, hdr: true, vivid: true)
                    .frame(width: 360, height: 360 / ThreadFigure.aspect)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, -26)
                    .accessibilityHidden(true)
                Spacer(minLength: 0).frame(maxHeight: 54)

                (Text(verbatim: first).foregroundStyle(tint.mark.color)
                 + Text(verbatim: " ")
                 + Text("geldi.").foregroundStyle(Palette.ink))
                    .font(Typography.serif(52))
                    .tracking(-1.2)
                    .shadow(color: tint.bloom.color.opacity(0.3), radius: 14)
                    .fixedSize(horizontal: false, vertical: true)
                    .rise(0, base: heartDone, Entrance(duration: 1.2, distance: 12, blur: 9, stagger: 0))
                Text("Artık birbirinizin ekranındasınız.")
                    .font(Typography.body)
                    .foregroundStyle(Palette.mute)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
                    .rise(1, base: heartDone + 0.7)
                Spacer(minLength: 0)
                PrimaryButton(String(localized: "Ana ekrana geç"), action: onClose)
                    .rise(2, base: heartDone + 1.4)
                    .padding(.bottom, 30)
            }
            .padding(.horizontal, 26)
            .padding(.bottom, 14)
            Grain()
        }
        .preferredColorScheme(.dark)
        .task {
            // the heartbeat as the heart closes
            try? await Task.sleep(for: .seconds(heartDone - 0.15))
            Haptics.heartbeat()
        }
    }
}
#endif
