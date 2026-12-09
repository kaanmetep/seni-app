#if os(iOS)
import SeniCore
import SeniDesign
import SwiftUI

// The sleep and lock-screen steps' pictures: like WidgetHowTo, a line-language iPhone plays the
// moves on a loop, one move per numbered line under the title (`stage` is shared with the list).
// Everything iOS draws is drawn here in the house language (no screenshots): dark rows, hairlines,
// the thing to tap lit with the neon underline.

/// Ayarlar › Odak › Uyku → bottom of the page › Filtre Ekle → seni → Durum: Uyuyor › Ekle.
struct SleepHowTo: View {
    @Binding var stage: Int
    let lit: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.neonTint) private var tint

    private let hold: [Double] = [2.2, 2.6, 2.0, 2.6]

    var body: some View {
        HowToPhone(label: "Uyku filtresi gösterimi") { screen }
            .task {
                await loop(count: hold.count, hold: hold, lit: lit) { s in
                    withAnimation(Motion.ease(0.55)) { stage = s }
                }
            }
    }

    private var screen: some View {
        ZStack(alignment: .top) {
            switch stage {
            case 0:
                SettingsPage(title: "Odak", rows: [
                    .init(icon: "moon.zzz", title: "Rahatsız Etme"),
                    .init(icon: "person", title: "Kişisel"),
                    .init(icon: "bed.double", title: "Uyku", lit: true),
                    .init(icon: "briefcase", title: "İş"),
                ])
                .transition(.opacity)
            case 1:
                // the long Uyku page, scrolled to its last section
                SettingsPage(title: "Uyku", rows: [
                    .init(icon: nil, title: "Kişiler", faded: true),
                    .init(icon: nil, title: "Uygulamalar", faded: true),
                    .init(icon: nil, title: "Otomatik olarak aç", faded: true),
                ], section: "ODAK FİLTRELERİ", tail: [.init(icon: "plus", title: "Filtre Ekle", lit: true)], scrolled: true)
                .transition(.opacity)
            case 2:
                AddFilterSheet()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            default:
                FilterDetailSheet()
                    .transition(.opacity)
            }
        }
        .frame(width: 393, height: 852, alignment: .top)
    }
}

/// Lock screen: hold → Özelleştir → Kilit Ekranı → the box under the clock → seni.
struct LockHowTo: View {
    @Binding var stage: Int
    let partner: String?
    let lit: Bool

    @Environment(\.neonTint) private var tint

    private let hold: [Double] = [1.9, 2.0, 2.4, 2.6]

    var body: some View {
        HowToPhone(label: "Kilit ekranı widget gösterimi", showsStatusTime: false) { screen }
            .task {
                if lit { stage = 4; return }
                await loop(count: hold.count + 1, hold: hold + [2.4], lit: lit) { s in
                    withAnimation(Motion.ease(0.55)) { stage = s }
                }
            }
    }

    private var screen: some View {
        ZStack(alignment: .top) {
            switch stage {
            case 0:
                lockFace(widget: false)
                    .overlay { HowToFinger().position(x: 196, y: 520) }
                    .transition(.opacity)
            case 1:
                VStack(spacing: 40) {
                    lockFace(widget: false)
                        .frame(width: 393, height: 600, alignment: .top)
                        .clipShape(RoundedRectangle(cornerRadius: 46, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 46, style: .continuous).strokeBorder(Palette.hairline))
                        .scaleEffect(0.72)
                        .frame(height: 440)
                    LitPill(title: "Özelleştir")
                }
                .padding(.top, 70)
                .transition(.opacity)
            case 2:
                HStack(spacing: 22) {
                    previewCard("Kilit Ekranı", lit: true, clock: true)
                    previewCard("Ana Ekran", lit: false, clock: false)
                }
                .padding(.top, 220)
                .transition(.opacity)
            case 3:
                ZStack(alignment: .bottom) {
                    VStack(spacing: 0) {
                        clock
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(tint.mark.color, style: StrokeStyle(lineWidth: 2.5, dash: [9, 7]))
                            .frame(width: 330, height: 80)
                            .shadow(color: tint.glow.color.opacity(0.7), radius: 10)
                            .padding(.top, 18)
                        Spacer()
                    }
                    .padding(.top, 70)
                    // the list comes up high enough that seni's row is inside the unfaded part
                    appSheet
                        .frame(maxHeight: .infinity, alignment: .top)
                        .padding(.top, 350)
                }
                .transition(.opacity)
            default:
                lockFace(widget: true)
                    .transition(.opacity)
            }
        }
        .frame(width: 393, height: 852, alignment: .top)
    }

    private var clock: some View {
        VStack(spacing: 2) {
            Text(verbatim: "Salı 8 Aralık")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Palette.ink.opacity(0.8))
            Text(verbatim: "9:41")
                .font(.system(size: 108, weight: .bold, design: .rounded))
                .foregroundStyle(Palette.ink.opacity(0.92))
        }
    }

    private func lockFace(widget: Bool) -> some View {
        VStack(spacing: 0) {
            clock
            if widget {
                HStack(spacing: 14) {
                    StatusIcon.onTheWay.view.frame(width: 56, height: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: partner ?? String(localized: "O"))
                            .font(.system(size: 21, weight: .semibold))
                        Text("Yolda · 12 dk").font(.system(size: 19))
                            .opacity(0.75)
                    }
                    .foregroundStyle(Palette.ink)
                    Spacer()
                }
                .padding(.horizontal, 22)
                .frame(width: 330, height: 80)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.ink.opacity(0.1)))
                .shadow(color: tint.glow.color.opacity(0.45), radius: 16)
                .padding(.top, 18)
                .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }
            Spacer()
        }
        .padding(.top, 120)
        .frame(width: 393, height: 852)
    }

    private func previewCard(_ title: LocalizedStringKey, lit: Bool, clock: Bool) -> some View {
        VStack(spacing: 18) {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Palette.ink.opacity(0.06))
                .overlay {
                    if clock {
                        Text(verbatim: "9:41").font(.system(size: 44, weight: .bold, design: .rounded))
                            .foregroundStyle(Palette.ink.opacity(0.85)).padding(.top, 34)
                            .frame(maxHeight: .infinity, alignment: .top)
                    } else {
                        LazyVGrid(columns: Array(repeating: GridItem(.fixed(26), spacing: 12), count: 4), spacing: 14) {
                            ForEach(0..<16, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: 7).fill(Palette.ink.opacity(0.1)).frame(width: 26, height: 26)
                            }
                        }
                        .padding(.top, 30)
                        .frame(maxHeight: .infinity, alignment: .top)
                    }
                }
                .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(lit ? tint.mark.color : Palette.hairline, lineWidth: lit ? 2.5 : 1))
                .shadow(color: lit ? tint.glow.color.opacity(0.6) : .clear, radius: 14)
                .frame(width: 160, height: 320)
            Text(title)
                .font(.system(size: 21, weight: lit ? .semibold : .regular))
                .foregroundStyle(Palette.ink.opacity(lit ? 1 : 0.5))
                .overlay(alignment: .bottom) { if lit { NeonUnderline().frame(width: 90).offset(y: 10) } }
        }
    }

    /// The list of apps iOS slides up when the box is tapped.
    private var appSheet: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule().fill(Palette.ink.opacity(0.25)).frame(width: 60, height: 6)
                .frame(maxWidth: .infinity).padding(.vertical, 12)
            ForEach(["seni", "Hava Durumu", "Takvim"], id: \.self) { name in
                let on = name == "seni"
                HStack(spacing: 16) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(on ? Palette.background : Palette.ink.opacity(0.1))
                        .overlay { if on { Wordmark(size: 13) } }
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Palette.hairline))
                        .frame(width: 44, height: 44)
                    Text(verbatim: name)
                        .font(.system(size: 21, weight: on ? .semibold : .regular))
                        .foregroundStyle(Palette.ink.opacity(on ? 1 : 0.45))
                    Spacer()
                }
                .padding(.horizontal, 26)
                .frame(height: 70)
                .overlay(alignment: .bottomLeading) { if on { NeonUnderline().frame(width: 60).padding(.leading, 86).padding(.bottom, 12) } }
            }
            Spacer()
        }
        .frame(width: 393, height: 360)
        .background(RoundedRectangle(cornerRadius: 34, style: .continuous).fill(Color(hex: 0x1E1A1B)))
    }
}

// MARK: - Shared pieces

/// The phone, cut off at the bottom and faded, like the widget demo.
private struct HowToPhone<Screen: View>: View {
    let label: LocalizedStringKey
    var showsStatusTime = true
    @ViewBuilder let screen: () -> Screen

    var body: some View {
        PhoneMock(width: 176, showsStatusTime: showsStatusTime, screen: screen)
            .frame(height: 260, alignment: .top)
            .clipped()
            .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.72),
                                         .init(color: .black.opacity(0), location: 1)],
                                 startPoint: .top, endPoint: .bottom))
            .accessibilityElement()
            .accessibilityLabel(Text(label))
    }
}

/// Plays stages 0..<count for ever (or stops on the last one when the step is done).
@MainActor
private func loop(count: Int, hold: [Double], lit: Bool, show: (Int) -> Void) async {
    if lit { show(count - 1); return }
    while !Task.isCancelled {
        for s in 0..<count {
            show(s)
            try? await Task.sleep(for: .seconds(hold[s]))
            if Task.isCancelled { return }
        }
    }
}

private struct HowToFinger: View {
    @Environment(\.neonTint) private var tint
    var body: some View {
        ZStack {
            Circle().fill(tint.glow.color.opacity(0.18)).frame(width: 96, height: 96)
            Circle().strokeBorder(tint.mark.color.opacity(0.7), lineWidth: 2).frame(width: 64, height: 64)
            Circle().fill(tint.mark.color).frame(width: 22, height: 22).shadow(color: tint.glow.color, radius: 12)
        }
    }
}

private struct LitPill: View {
    let title: LocalizedStringKey
    @Environment(\.neonTint) private var tint
    var body: some View {
        Text(title)
            .font(.system(size: 22, weight: .semibold))
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 26)
            .frame(height: 52)
            .background(Capsule().fill(Palette.ink.opacity(0.16)))
            .shadow(color: tint.glow.color.opacity(0.6), radius: 12)
            .overlay(alignment: .bottom) { NeonUnderline().frame(width: 90).offset(y: 12) }
    }
}

/// A dark Settings page: big title, grouped rows; the one to tap is lit.
private struct SettingsPage: View {
    struct Row: Identifiable {
        let icon: String?
        let title: LocalizedStringKey
        var lit = false
        var faded = false
        var id: String { "\(title)" }
    }

    let title: LocalizedStringKey
    let rows: [Row]
    var section: LocalizedStringKey? = nil
    var tail: [Row] = []
    var scrolled = false

    @State private var drift = false
    @Environment(\.neonTint) private var tint

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(Palette.ink)
                .padding(.horizontal, 26)
                .padding(.bottom, 18)
            group(rows)
            if let section {
                Text(section)
                    .font(.system(size: 16, weight: .medium))
                    .tracking(0.6)
                    .foregroundStyle(Palette.ink.opacity(0.55))
                    .padding(.horizontal, 40)
                    .padding(.top, 30)
                    .padding(.bottom, 10)
                group(tail)
            }
        }
        .padding(.top, 120)
        // "scroll to the end": the page slides up a little, as if flicked
        .offset(y: scrolled ? (drift ? -40 : 60) : 0)
        .onAppear { if scrolled { withAnimation(.easeOut(duration: 1.1).delay(0.2)) { drift = true } } }
    }

    private func group(_ rows: [Row]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in
                if i > 0 { Rectangle().fill(Palette.hairline).frame(height: 1).padding(.leading, row.icon == nil ? 22 : 72) }
                HStack(spacing: 16) {
                    if let icon = row.icon {
                        Image(systemName: icon)
                            .font(.system(size: 20))
                            .foregroundStyle(row.lit ? tint.core.color : Palette.ink.opacity(0.7))
                            .frame(width: 36, height: 36)
                            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Palette.ink.opacity(0.1)))
                    }
                    Text(row.title)
                        .font(.system(size: 21, weight: row.lit ? .semibold : .regular))
                        .foregroundStyle(Palette.ink.opacity(row.lit ? 1 : (row.faded ? 0.35 : 0.6)))
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Palette.ink.opacity(0.3))
                }
                .padding(.horizontal, 22)
                .frame(height: 64)
                .background(row.lit ? tint.glow.color.opacity(0.1) : .clear)
                .overlay(alignment: .bottomLeading) {
                    if row.lit { NeonUnderline().frame(width: 80).padding(.leading, row.icon == nil ? 22 : 74).padding(.bottom, 10) }
                }
            }
        }
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Palette.ink.opacity(0.06)))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(.horizontal, 18)
    }
}

/// "Odak Filtresi Ekle": a grid of apps, seni lit.
private struct AddFilterSheet: View {
    @Environment(\.neonTint) private var tint
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Capsule().fill(Palette.ink.opacity(0.25)).frame(width: 60, height: 6).frame(maxWidth: .infinity).padding(.top, 12)
            Text("Odak Filtresi Ekle").font(.system(size: 24, weight: .bold)).foregroundStyle(Palette.ink)
                .frame(maxWidth: .infinity)
            Text("UYGULAMA FİLTRELERİ").font(.system(size: 16, weight: .medium)).tracking(0.6)
                .foregroundStyle(Palette.ink.opacity(0.55))
                .padding(.horizontal, 30)
            HStack(spacing: 22) {
                ForEach(0..<4, id: \.self) { i in
                    let on = i == 2
                    VStack(spacing: 10) {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(on ? Palette.background : Palette.ink.opacity(0.1))
                            .overlay { if on { Wordmark(size: 17) } }
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(on ? tint.mark.color : Palette.hairline, lineWidth: on ? 2.5 : 1))
                            .shadow(color: on ? tint.glow.color.opacity(0.7) : .clear, radius: 12)
                            .frame(width: 66, height: 66)
                        Text(verbatim: ["Takvim", "Mail", "seni", "Mesajlar"][i])
                            .font(.system(size: 16, weight: on ? .semibold : .regular))
                            .foregroundStyle(Palette.ink.opacity(on ? 1 : 0.45))
                    }
                }
            }
            .frame(maxWidth: .infinity)
            Spacer()
        }
        .frame(width: 393, height: 640)
        .background(RoundedRectangle(cornerRadius: 34, style: .continuous).fill(Color(hex: 0x1E1A1B)))
        .frame(maxHeight: .infinity, alignment: .bottom)
        .padding(.top, 150)
    }
}

/// seni's filter: Durum = Uyuyor, then Ekle in the top right.
private struct FilterDetailSheet: View {
    @Environment(\.neonTint) private var tint
    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            HStack {
                Text("Vazgeç").font(.system(size: 20)).foregroundStyle(Palette.ink.opacity(0.5))
                Spacer()
                Text("Ekle").font(.system(size: 21, weight: .semibold)).foregroundStyle(Palette.ink)
                    .shadow(color: tint.glow.color, radius: 8)
                    .overlay(alignment: .bottom) { NeonUnderline().frame(width: 46).offset(y: 9) }
            }
            .padding(.horizontal, 26)
            .padding(.top, 26)
            Text("seni durumu").font(.system(size: 26, weight: .bold)).foregroundStyle(Palette.ink)
                .padding(.horizontal, 26)
            HStack {
                Text("Durum").font(.system(size: 21)).foregroundStyle(Palette.ink.opacity(0.7))
                Spacer()
                Text("Uyuyor").font(.system(size: 21, weight: .semibold)).foregroundStyle(tint.core.color)
                    .shadow(color: tint.glow.color, radius: 8)
            }
            .padding(.horizontal, 22)
            .frame(height: 66)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Palette.ink.opacity(0.08)))
            .padding(.horizontal, 18)
            Spacer()
        }
        .frame(width: 393, height: 680)
        .background(RoundedRectangle(cornerRadius: 34, style: .continuous).fill(Color(hex: 0x1E1A1B)))
        .frame(maxHeight: .infinity, alignment: .bottom)
        .padding(.top, 120)
    }
}
#endif
