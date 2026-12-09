import SeniDesign
import SwiftUI

/// Shared frame for every step: top bar (wordmark or counter + back), free content area,
/// bottom row (quiet note on the left, forward control on the right).
struct StepScaffold<Content: View, Aside: View, Action: View>: View {
    let model: OnboardingModel
    var showsWordmark = false
    /// When the wordmark's heart switches on (seconds); `nil` = already lit.
    var wordmarkLightsAt: Double? = nil
    /// When the wordmark itself enters (seconds).
    var wordmarkDelay: Double = 0
    /// When the bottom row (note + forward button) starts to enter, and how.
    var bottomDelay: Double = 0
    var bottomEntrance: Entrance = .standard
    /// Replaces the back button's default (previous step), e.g. to step back inside a screen.
    var onBack: (() -> Void)? = nil
    @ViewBuilder let content: () -> Content
    @ViewBuilder let aside: () -> Aside
    @ViewBuilder let action: () -> Action

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            topBar
                .frame(height: 40)
            // minHeight 0: tall content never pushes the top bar (and the wordmark) up, so the
            // wordmark sits in the same place on every step
            content()
                .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
            HStack(alignment: .center) {
                aside().rise(5, base: bottomDelay, bottomEntrance)
                Spacer(minLength: 16)
                action().rise(6, base: bottomDelay, bottomEntrance)
            }
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 28)
    }

    @ViewBuilder
    private var topBar: some View {
        HStack(spacing: 14) {
            if model.step.showsBack {
                Button(action: onBack ?? model.goBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(Palette.mute)
                        .frame(width: 30, height: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(Text("Geri"))
            }
            if let counter = model.step.counter {
                (Text(String(format: "%02d", counter.current)).foregroundStyle(Palette.ink)
                 + Text(verbatim: "  —  ")
                 + Text(String(format: "%02d", counter.total)))
                    .font(Typography.mono)
                    .foregroundStyle(Palette.faint)
                    .rise(0)
            }
            Spacer()
            // wordmark sits top-right
            if showsWordmark {
                Wordmark(size: 21, lightsAt: wordmarkLightsAt)
                    .rise(0, base: wordmarkDelay)
            }
        }
    }
}

extension StepScaffold where Aside == EmptyView {
    init(model: OnboardingModel, showsWordmark: Bool = false, wordmarkLightsAt: Double? = nil,
         bottomDelay: Double = 0, bottomEntrance: Entrance = .standard,
         @ViewBuilder content: @escaping () -> Content,
         @ViewBuilder action: @escaping () -> Action) {
        self.init(model: model, showsWordmark: showsWordmark, wordmarkLightsAt: wordmarkLightsAt, bottomDelay: bottomDelay, bottomEntrance: bottomEntrance,
                  content: content, aside: { EmptyView() }, action: action)
    }
}

/// Big serif title with the house tracking.
struct Title: View {
    let text: LocalizedStringKey?
    let verbatim: String?
    var size: CGFloat = 58

    init(_ text: LocalizedStringKey, size: CGFloat = 58) {
        self.text = text; self.verbatim = nil; self.size = size
    }

    init(verbatim: String, size: CGFloat = 58) {
        self.text = nil; self.verbatim = verbatim; self.size = size
    }

    var body: some View {
        Group {
            if let text { Text(text) } else { Text(verbatim: verbatim ?? "") }
        }
        .displayStyle(size)
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct Subtitle: View {
    let text: Text
    init(_ key: LocalizedStringKey) { text = Text(key) }
    init(verbatim: String) { text = Text(verbatim: verbatim) }

    var body: some View {
        text
            .font(Typography.body)
            .foregroundStyle(Palette.mute)
            .lineSpacing(4)
            .fixedSize(horizontal: false, vertical: true)
    }
}
