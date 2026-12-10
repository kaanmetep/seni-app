import SeniCore
import SeniDesign
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// "Ece'yi çağır." v2 (Kaan 2026-12-10: "not good at all; no heart here"), in the sign-in
/// screen's language: one group in the middle with a clear order. The title, a quieter second
/// line saying what the key does, the key itself set big as the centre of the screen (tap to
/// copy), one wide button to send it, and a small way to do it later.
struct InviteStep: View {
    let model: OnboardingModel
    @State private var copied = 0

    private var rawCode: String { model.inviteCode ?? model.draft.inviteCode }
    private var code: String { InviteCode.display(rawCode) }
    private var other: String { model.draft.otherName.trimmed }

    var body: some View {
        StepScaffold(model: model, showsWordmark: true) {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                VStack(spacing: 10) {
                    GroupWord(text: model.copy.inviteTitle.replacingOccurrences(of: "\n", with: " "),
                              size: 44, lit: false, delay: 0.3)
                    Text("Kodu girdiği an birbirinizi görmeye başlarsınız.")
                        .font(Typography.serif(21))
                        .foregroundStyle(Palette.ink.opacity(0.7))
                        .multilineTextAlignment(.center)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 12)
                        .rise(0, base: 0.8)
                }
                key
                    .padding(.top, 34)
                    .rise(1, base: 1.0)
                ShareLink(item: model.copy.inviteURL(rawCode), message: Text(verbatim: model.copy.shareMessage(rawCode)),
                          preview: ShareInvite.preview(code: code)) {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 15, weight: .medium))
                        Text("Davet gönder")
                    }
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Palette.background)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(Capsule().fill(Palette.ink))
                    .shadow(color: model.tint.glow.color.opacity(0.22), radius: 22)
                }
                .buttonStyle(PressStyle())
                .padding(.top, 28)
                .rise(2, base: 1.0)
                TextAction("Sonra gönderirim", action: model.finish)
                    .padding(.top, 20)
                    .rise(3, base: 1.0)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
        } action: {
            EmptyView()
        }
    }

    /// The key, big, the one thing to look at; a tap copies the whole message.
    private var key: some View {
        Button {
            #if canImport(UIKit)
            UIPasteboard.general.string = model.copy.shareMessage(rawCode)
            #endif
            copied += 1
        } label: {
            VStack(spacing: 10) {
                Text("Anahtar").captionStyle()
                Text(verbatim: code)
                    .font(Typography.serif(40))
                    .tracking(4)
                    .foregroundStyle(Palette.ink)
                    .shadow(color: model.tint.glow.color.opacity(0.28), radius: 26)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                HStack(spacing: 6) {
                    Image(systemName: copied > 0 ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 11, weight: .semibold))
                    Text(copied > 0 ? "Kopyalandı" : "Dokun, kopyala")
                        .font(.system(size: 13, weight: .medium))
                }
                .foregroundStyle(copied > 0 ? model.tint.mark.color : Palette.mute)
                .contentTransition(.opacity)
            }
            .padding(.vertical, 22)
            .frame(maxWidth: .infinity)
            .background(TileSurface(glow: 0.6, glowAt: .top))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .sensoryFeedback(.success, trigger: copied)
        .animation(Motion.ease(0.35), value: copied)
        .accessibilityLabel(Text("Anahtar \(code), kopyala"))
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
