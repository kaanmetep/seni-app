import SeniCore
import SeniDesign
import SwiftUI

/// "Biraz sizden." Two names and a date. The day count appears big as soon as
/// the date is known, so the user gets something back for typing.
struct AboutStep: View {
    @Bindable var model: OnboardingModel
    @FocusState private var focus: Field?
    @State private var isPickingDate = false
    @Environment(\.neonTint) private var tint

    private enum Field { case me, other }

    var body: some View {
        StepScaffold(model: model, showsWordmark: true) {
            VStack(alignment: .leading, spacing: 0) {
                Title("Biraz sizden\nbahsedelim.", size: 46)
                    .padding(.top, 14)
                    .rise(1)

                VStack(alignment: .leading, spacing: 30) {
                    // the two names side by side, joined by Caslon's ampersand
                    HStack(alignment: .bottom, spacing: 12) {
                        SerifField(label: "Sen", placeholder: "Adın", text: $model.draft.myName, isFocused: focus == .me)
                            .focused($focus, equals: .me)
                            .submitLabel(.next)
                            .onSubmit { focus = .other }
                            .rise(2)
                        Text(verbatim: "&")
                            .font(Typography.serifRegular(30))
                            .foregroundStyle(Palette.faint)
                            .padding(.bottom, 12)
                            .rise(3)
                        SerifField(label: model.copy.otherNameLabel, placeholder: model.copy.otherNamePlaceholder, text: $model.draft.otherName, isFocused: focus == .other)
                            .focused($focus, equals: .other)
                            .submitLabel(.done)
                            .onSubmit { focus = nil }
                            .rise(4)
                    }
                    dateField.rise(5)
                }
                .padding(.top, 40)

                // the count is a way into the date too: tap it, the wheel opens
                Button {
                    focus = nil
                    isPickingDate = true
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 14) {
                        Text("\(model.daysTogether)")
                            .font(Typography.serif(84))
                            .tracking(-2.9)
                            .foregroundStyle(Palette.ink)
                            .contentTransition(.numericText())
                        Text(model.copy.sinceResult)
                            .font(.system(size: 14.5))
                            .foregroundStyle(Palette.mute)
                            .lineSpacing(3)
                    }
                    .padding(.top, 40)
                    .background(alignment: .leading) {
                        // the count sits in a little of the neon light
                        Ellipse()
                            .fill(tint.bloom.color)
                            .frame(width: 220, height: 90)
                            .blur(radius: 40)
                            .opacity(0.16)
                            .offset(x: -20, y: 14)
                    }
                    .animation(Motion.ease(0.6), value: model.daysTogether)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityHint(Text("Tarihi değiştir"))
                .rise(6)
                Spacer()
            }
            .background {
                // Tapping empty space closes the keyboard without stealing taps from the fields.
                Color.clear.contentShape(Rectangle()).onTapGesture { focus = nil }
            }
        } action: {
            GoButton(isEnabled: model.canContinue) {
                focus = nil
                model.goNext()
            }
        }
        .sheet(isPresented: $isPickingDate) {
            DateSheet(date: $model.draft.since)
        }
    }

    private var dateField: some View {
        Button {
            focus = nil
            isPickingDate = true
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                Text(model.copy.sinceLabel).captionStyle()
                Text(model.draft.since, format: .dateTime.day().month(.wide).year())
                    .font(Typography.serif(30))
                    .tracking(-0.45)
                    .foregroundStyle(Palette.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, 10)
                    .overlay(alignment: .bottom) { Hairline() }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Label, a serif text field, a hairline that turns pink while focused.
struct SerifField: View {
    let label: LocalizedStringKey
    let placeholder: LocalizedStringKey
    @Binding var text: String
    let isFocused: Bool
    @Environment(\.neonTint) private var tint

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(label).captionStyle()
            TextField(text: $text) {
                Text(placeholder).foregroundStyle(Palette.faint)
            }
                .font(Typography.serif(30))
                .tracking(-0.45)
                .foregroundStyle(Palette.ink)
                .tint(tint.mark.color)
                .autocorrectionDisabled()
                .nameInput()
                .padding(.bottom, 10)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(isFocused ? tint.mark.color.opacity(0.75) : Palette.hairline)
                        .frame(height: 1)
                        .animation(Motion.ease(0.4), value: isFocused)
                }
        }
    }
}

private struct DateSheet: View {
    @Binding var date: Date
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Tamam") { dismiss() }
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Palette.ink)
            }
            .padding(.horizontal, 24)
            .padding(.top, 18)
            DatePicker("", selection: $date, in: ...Date.now, displayedComponents: .date)
                .wheelStyle()
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "tr_TR"))
        }
        .presentationDetents([.height(300)])
        .presentationBackground(Palette.surface)
        .preferredColorScheme(.dark)
    }
}

// iOS-only input traits, guarded so SeniKit still builds for the macOS unit-test run.
private extension View {
    @ViewBuilder func nameInput() -> some View {
        #if os(iOS)
        textInputAutocapitalization(.words).textContentType(.givenName)
        #else
        self
        #endif
    }

    @ViewBuilder func wheelStyle() -> some View {
        #if os(iOS)
        datePickerStyle(.wheel)
        #else
        datePickerStyle(.graphical)
        #endif
    }
}
