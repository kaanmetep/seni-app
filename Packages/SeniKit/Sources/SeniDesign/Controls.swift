import SwiftUI

/// The forward control: a round ink button with an arrow, optionally with a quiet label
/// ("Başlayalım") when the step needs one. Plain "continue" steps show the button alone.
/// Sits bottom-right on every step.
public struct GoButton: View {
    let title: LocalizedStringKey?
    let isEnabled: Bool
    let action: () -> Void
    @Environment(\.neonTint) private var tint

    public init(_ title: LocalizedStringKey? = nil, isEnabled: Bool = true, action: @escaping () -> Void) {
        self.title = title
        self.isEnabled = isEnabled
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                if let title {
                    Text(title)
                        .font(Typography.button)
                        .foregroundStyle(Palette.ink)
                        .lineLimit(1)
                        .fixedSize()
                }
                Circle()
                    .fill(Palette.ink)
                    .frame(width: 62, height: 62)
                    .overlay(
                        Image(systemName: "arrow.right")
                            .font(.system(size: 20, weight: .light))
                            .foregroundStyle(Palette.background)
                    )
                    .shadow(color: tint.glow.color.opacity(0.22), radius: 23)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .opacity(isEnabled ? 1 : 0.35)
        .disabled(!isEnabled)
        .accessibilityLabel(title.map { Text($0) } ?? Text("Devam"))
        .sensoryFeedback(.impact(weight: .light), trigger: isEnabled)
    }
}

/// A full-width pill used for sign-in providers.
public struct PillButton<Label: View>: View {
    public enum Kind { case filled, outline }
    let kind: Kind
    let action: () -> Void
    let label: Label

    public init(_ kind: Kind, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.kind = kind
        self.action = action
        self.label = label()
    }

    public var body: some View {
        Button(action: action) {
            label
                .font(.system(size: 16, weight: .medium))
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .foregroundStyle(kind == .filled ? Palette.background : Palette.ink)
                .background {
                    Capsule().fill(kind == .filled ? Palette.ink : .clear)
                }
                .overlay {
                    if kind == .outline { Capsule().strokeBorder(Palette.ink.opacity(0.2)) }
                }
        }
        .buttonStyle(PressStyle())
    }
}

/// Underlined inline text action ("Hesabım var", "Kopyala").
public struct TextAction: View {
    let title: LocalizedStringKey
    let action: () -> Void

    public init(_ title: LocalizedStringKey, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(title)
                .font(Typography.small)
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .padding(.bottom, 3)
                .overlay(alignment: .bottom) { Rectangle().fill(Palette.hairline).frame(height: 1) }
        }
        .buttonStyle(PressStyle())
    }
}

/// Gentle press: a slight scale, no color flash.
public struct PressStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(Motion.ease(0.35), value: configuration.isPressed)
    }
}

/// 1pt separator in the hairline color.
public struct Hairline: View {
    public init() {}
    public var body: some View {
        Rectangle().fill(Palette.hairline).frame(height: 1)
    }
}

/// The small pink selection dot used in lists.
public struct SelectionDot: View {
    let isOn: Bool
    @Environment(\.neonTint) private var tint
    public init(isOn: Bool) { self.isOn = isOn }
    public var body: some View {
        Circle()
            .fill(isOn ? tint.mark.color : .clear)
            .overlay(Circle().strokeBorder(isOn ? tint.mark.color : Palette.ink.opacity(0.3), lineWidth: 1))
            .frame(width: 9, height: 9)
            .shadow(color: isOn ? tint.glow.color.opacity(0.7) : .clear, radius: 6)
            .animation(Motion.ease(0.4), value: isOn)
    }
}
