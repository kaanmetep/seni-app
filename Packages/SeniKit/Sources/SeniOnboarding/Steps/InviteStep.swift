import SeniCore
import SeniDesign
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// "Ece'yi çağır." The invite code is presented as a key that belongs to them.
struct InviteStep: View {
    let model: OnboardingModel
    @State private var copied = false

    private var rawCode: String { model.inviteCode ?? model.draft.inviteCode }
    private var code: String { InviteCode.display(rawCode) }

    var body: some View {
        StepScaffold(model: model, showsWordmark: true) {
            VStack(alignment: .leading, spacing: 0) {
                ThreadMark(model.draft.kind.figure, writesIn: false, width: 3.2)
                    .frame(width: 300)
                    .padding(.leading, -28)
                    .padding(.top, 30)
                    .rise(0)
                Spacer()
                Title(verbatim: model.copy.inviteTitle)
                    .rise(1)
                Subtitle(model.copy.inviteSubtitle)
                    .padding(.top, 14)
                    .rise(2)
                keyBlock
                    .padding(.top, 34)
                    .rise(3)
                Spacer().frame(height: 26)
            }
        } aside: {
            TextAction("Köşeme geç", action: model.finish)
        } action: {
            ShareLink(item: model.copy.inviteURL(rawCode), message: Text(verbatim: model.copy.shareMessage(rawCode))) {
                GoLabel("Davet et")
            }
            .buttonStyle(PressStyle())
        }
    }

    private var keyBlock: some View {
        VStack(spacing: 0) {
            Hairline()
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 9) {
                    Text("Anahtar").captionStyle()
                    Text(verbatim: code)
                        .font(Typography.serif(35))
                        .tracking(2.4)
                        .foregroundStyle(Palette.ink)
                }
                Spacer()
                TextAction(copied ? "Kopyalandı" : "Kopyala") {
                    #if canImport(UIKit)
                    UIPasteboard.general.string = model.copy.shareMessage(rawCode)
                    #endif
                    withAnimation(Motion.ease(0.4)) { copied = true }
                }
                .sensoryFeedback(.success, trigger: copied)
            }
            .padding(.vertical, 16)
            Hairline()
        }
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
