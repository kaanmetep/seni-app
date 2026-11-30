import SeniCore
import SeniDesign
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// "Ece'yi çağır." The key on a tile, the exact message they'll get, and one big way to send it.
struct InviteStep: View {
    let model: OnboardingModel
    @State private var copied = 0

    private var rawCode: String { model.inviteCode ?? model.draft.inviteCode }
    private var code: String { InviteCode.display(rawCode) }

    var body: some View {
        StepScaffold(model: model, showsWordmark: true) {
            VStack(alignment: .leading, spacing: 0) {
                ThreadMark(model.draft.kind.figure, writesIn: false, width: 3.2)
                    .frame(maxHeight: 150)
                    .padding(.horizontal, -28)
                    .padding(.top, 4)
                    .rise(0)
                Spacer(minLength: 8)
                Title(verbatim: model.copy.inviteTitle, size: 52)
                    .rise(0)
                Subtitle(model.copy.inviteSubtitle)
                    .padding(.top, 12)
                    .rise(1)
                keyTile
                    .padding(.top, 28)
                    .padding(.horizontal, -8)
                    .rise(2)
                messageTile
                    .padding(.top, 10)
                    .padding(.horizontal, -8)
                    .rise(3)
                Spacer(minLength: 20)
            }
        } aside: {
            TextAction("Sonra gönderirim", action: model.finish)
        } action: {
            ShareLink(item: model.copy.inviteURL(rawCode), message: Text(verbatim: model.copy.shareMessage(rawCode)),
                      preview: ShareInvite.preview(code: code)) {
                GoLabel("Davet et")
            }
            .buttonStyle(PressStyle())
        }
    }

    private var keyTile: some View {
        VStack(alignment: .leading, spacing: 0) {
            TileCaption("Anahtar")
            HStack(alignment: .lastTextBaseline) {
                Text(verbatim: code)
                    .font(Typography.serif(38))
                    .tracking(3)
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .textSelection(.enabled)
                Spacer(minLength: 10)
                Button {
                    #if canImport(UIKit)
                    UIPasteboard.general.string = model.copy.shareMessage(rawCode)
                    #endif
                    copied += 1
                } label: {
                    TileChip(copied > 0 ? "Kopyalandı" : "Kopyala", systemImage: copied > 0 ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(TilePressStyle())
                .sensoryFeedback(.success, trigger: copied)
            }
            .padding(.top, 4)
        }
        .tile(padding: 18, glow: 0.75, glowAt: .topTrailing)
        .fixedSize(horizontal: false, vertical: true)
        .animation(Motion.ease(0.4), value: copied)
    }

    /// The message exactly as it will arrive, so sending it feels safe.
    private var messageTile: some View {
        VStack(alignment: .leading, spacing: 8) {
            TileCaption("Gidecek mesaj")
            Text(verbatim: model.copy.shareMessage(rawCode))
                .font(.system(size: 13.5))
                .foregroundStyle(Palette.ink.opacity(0.78))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .tile(padding: 18)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// GoButton's look without the Button, for ShareLink and other wrappers.
struct GoLabel: View {
    let title: LocalizedStringKey
    @Environment(\.neonTint) private var tint
    init(_ title: LocalizedStringKey) { self.title = title }

    var body: some View {
        HStack(spacing: 16) {
            Text(title)
                .font(Typography.button)
                .foregroundStyle(Palette.ink)
            Circle()
                .fill(Palette.ink)
                .frame(width: 62, height: 62)
                .overlay(
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 19, weight: .light))
                        .foregroundStyle(Palette.background)
                )
                .shadow(color: tint.glow.color.opacity(0.22), radius: 23)
        }
    }
}
