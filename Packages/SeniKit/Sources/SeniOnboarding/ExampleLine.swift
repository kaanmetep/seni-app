import SeniCore
import SeniDesign
import SwiftUI

/// A tiny live example of what the app does, under the choices: "● Elif şu an uyuyor · alarmına 7 dk var".
/// It types itself in quietly whenever it appears (each choice gets a fresh line).
struct ExampleLine: View {
    let kind: ConnectionKind
    var delay: Double = 0

    @State private var shown = 0

    private var parts: (who: String, rest: String) {
        switch kind {
        case .love: ("Elif", String(localized: " şu an uyuyor · alarmına 7 dk var"))
        case .bff: ("Zeynep", String(localized: " 10 dk'ya kapında"))
        case .crew: (String(localized: "3 kişi"), String(localized: " şu an dışarıda · biri yolda"))
        }
    }

    var body: some View {
        let full = parts.who + parts.rest
        let visible = min(shown, full.count)
        let whoCount = min(visible, parts.who.count)
        HStack(spacing: 10) {
            LiveDot()
            (Text(verbatim: String(full.prefix(whoCount))).foregroundStyle(Palette.ink.opacity(0.85))
             + Text(verbatim: String(full.dropFirst(parts.who.count).prefix(max(0, visible - parts.who.count))))
                .foregroundStyle(Palette.mute))
                .font(Typography.body)
                .lineLimit(1)
        }
        // keep the line's height so nothing below shifts while typing
        .frame(height: 22, alignment: .leading)
        .task(id: kind) {
            shown = 0
            try? await Task.sleep(for: .seconds(delay))
            for i in 1...full.count {
                guard !Task.isCancelled else { return }
                shown = i
                try? await Task.sleep(for: .milliseconds(28))
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: full))
    }
}
