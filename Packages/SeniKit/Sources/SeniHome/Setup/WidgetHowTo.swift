#if os(iOS)
import SeniCore
import SeniDesign
import SwiftUI

/// The widget step's picture, rebuilt as a screen recording with touches shown (Kaan 2026-12-08:
/// "show exactly what to do, step by step, live"). That is the one language everyone already
/// reads as "do this": a finger glides to each thing, presses it, and the phone answers. Every
/// move is slow enough to follow, and the numbered list under the title lights the same step.
///
///   0  hold an empty spot: a ring fills round the finger, the apps start to jiggle
///   1  tap "Düzenle" top left, then "Widget Ekle" in its menu
///   2  the gallery comes up: tap the search field, "seni" types itself, tap the seni row
///   3  one widget per group: swipe from "Şu an" to "Sayaçlar", tap "Widget Ekle"
///   4  it lands, turning through its numbers; hold it › "Widget'ı Düzenle" › pick one: pinned
///   5  the result; a breath, then it plays again
///
/// `stage` is shared with the numbered list (0…4 light its lines; 5 is the result).
struct WidgetHowTo: View {
    @Binding var stage: Int
    let kind: ConnectionKind
    let partner: String?
    let lit: Bool

    /// Where the finger is (phone screen points, 393 × 852); nil = lifted, not shown.
    @State private var finger: CGPoint?
    @State private var pressing = false
    /// The long press's ring, 0…1.
    @State private var hold: CGFloat = 0
    /// A tap's ripple; bumped on every tap.
    @State private var taps = 0
    @State private var jiggle = false
    @State private var menu = false
    @State private var gallery = false
    @State private var typed = 0
    @State private var row = false
    @State private var preview = false
    @State private var placed = false
    /// The gallery page: 0 = Şu an, 1 = Sayaçlar.
    @State private var page = 0
    @State private var widgetMenu = false
    @State private var config = false
    /// Pinned to one number (the countdown) instead of turning.
    @State private var pinned = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.neonTint) private var tint

    var body: some View {
        PhoneMock(width: 196) { screen }
            .frame(height: 300, alignment: .top)
            .clipped()
            .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.88),
                                         .init(color: .black.opacity(0), location: 1)],
                                 startPoint: .top, endPoint: .bottom))
            .task { await play() }
            .accessibilityElement()
            .accessibilityLabel(Text("Widget ekleme gösterimi"))
    }

    // MARK: The film

    private func wait(_ s: Double) async -> Bool {
        try? await Task.sleep(for: .seconds(s))
        return !Task.isCancelled
    }

    /// The finger glides to a point (or appears there).
    private func move(to p: CGPoint, _ duration: Double = 0.75) async -> Bool {
        if finger == nil {
            var t = Transaction(); t.disablesAnimations = true
            withTransaction(t) { finger = CGPoint(x: p.x + 40, y: p.y + 60) }
        }
        withAnimation(.spring(duration: duration, bounce: 0)) { finger = p }
        return await wait(duration + 0.1)
    }

    private func tap() async -> Bool {
        withAnimation(.easeOut(duration: 0.12)) { pressing = true }
        taps += 1
        guard await wait(0.16) else { return false }
        withAnimation(.easeOut(duration: 0.25)) { pressing = false }
        return await wait(0.3)
    }

    private func lift() {
        withAnimation(.easeOut(duration: 0.35)) { finger = nil; pressing = false }
    }

    private func reset() {
        var t = Transaction(); t.disablesAnimations = true
        withTransaction(t) {
            finger = nil; pressing = false; hold = 0; jiggle = false; menu = false
            gallery = false; typed = 0; row = false; preview = false; placed = false
            page = 0; widgetMenu = false; config = false; pinned = false
        }
    }

    private func play() async {
        if lit || reduceMotion {
            stage = lit ? 5 : 0
            placed = lit
            return
        }
        while !Task.isCancelled {
            reset()
            withAnimation(Motion.ease(0.5)) { stage = 0 }
            guard await wait(0.6) else { return }

            // 0: press and hold an empty spot
            guard await move(to: CGPoint(x: 196, y: 500), 0.9) else { return }
            withAnimation(.easeOut(duration: 0.15)) { pressing = true }
            withAnimation(.linear(duration: 1.0)) { hold = 1 }
            guard await wait(1.0) else { return }
            jiggle = true
            withAnimation(.easeOut(duration: 0.3)) { pressing = false; hold = 0 }
            guard await wait(0.8) else { return }

            // 1: Düzenle, then Widget Ekle
            withAnimation(Motion.ease(0.5)) { stage = 1 }
            guard await move(to: CGPoint(x: 74, y: 74)), await tap() else { return }
            withAnimation(.spring(duration: 0.45, bounce: 0)) { menu = true }
            guard await wait(0.6), await move(to: CGPoint(x: 100, y: 120), 0.55), await tap() else { return }
            withAnimation(Motion.ease(0.3)) { menu = false }

            // 2: the gallery; type "seni", tap it
            withAnimation(Motion.ease(0.5)) { stage = 2 }
            withAnimation(.spring(duration: 0.6, bounce: 0)) { gallery = true }
            guard await wait(0.7), await move(to: CGPoint(x: 196, y: 295), 0.6), await tap() else { return }
            for i in 1...4 {
                guard await wait(0.22) else { return }
                typed = i
            }
            withAnimation(Motion.ease(0.4)) { row = true }
            guard await wait(0.5), await move(to: CGPoint(x: 150, y: 364), 0.6), await tap() else { return }

            // 3: a widget per group: swipe Şu an › Sayaçlar, "Widget Ekle"
            withAnimation(Motion.ease(0.5)) { stage = 3; row = false; preview = true }
            guard await wait(0.9), await move(to: CGPoint(x: 300, y: 400), 0.6) else { return }
            withAnimation(.easeOut(duration: 0.1)) { pressing = true }
            withAnimation(.spring(duration: 0.6, bounce: 0)) { finger = CGPoint(x: 110, y: 400); page = 1 }
            guard await wait(0.6) else { return }
            withAnimation(.easeOut(duration: 0.2)) { pressing = false }
            guard await wait(0.9), await move(to: CGPoint(x: 196, y: 522), 0.7), await tap() else { return }
            lift()

            // 4: home screen, the group widget turning; then pin one thing
            withAnimation(.spring(duration: 0.6, bounce: 0)) { gallery = false; preview = false }
            jiggle = false
            withAnimation(.spring(duration: 0.8, bounce: 0).delay(0.25)) { placed = true }
            guard await wait(3.4) else { return }
            withAnimation(Motion.ease(0.5)) { stage = 4 }
            guard await move(to: CGPoint(x: 105, y: 189), 0.8) else { return }
            withAnimation(.easeOut(duration: 0.15)) { pressing = true }
            withAnimation(.linear(duration: 0.7)) { hold = 1 }
            guard await wait(0.7) else { return }
            withAnimation(.spring(duration: 0.4, bounce: 0)) { pressing = false; hold = 0; widgetMenu = true }
            guard await wait(0.6), await move(to: CGPoint(x: 140, y: 296), 0.55), await tap() else { return }
            withAnimation(.spring(duration: 0.5, bounce: 0)) { widgetMenu = false; config = true }
            guard await wait(0.9), await move(to: CGPoint(x: 196, y: 478), 0.7), await tap() else { return }
            withAnimation(Motion.ease(0.3)) { pinned = true }
            guard await wait(0.5) else { return }
            lift()
            withAnimation(.spring(duration: 0.5, bounce: 0)) { config = false }

            // 5: the result
            withAnimation(Motion.ease(0.5)) { stage = 5 }
            guard await wait(3.0) else { return }
        }
    }

    // MARK: The phone's screen (laid out at 393 × 852)

    private var screen: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 30) {
                if placed {
                    HStack(spacing: 29) {
                        NumbersMini(pinned: pinned, glow: true)
                            .transition(.opacity.combined(with: .scale(scale: 1.08)))
                        grid(rows: 2, columns: 2)
                    }
                }
                grid(rows: placed ? 2 : 4)
            }
            .padding(.top, 112)

            if config {
                Color.black.opacity(0.55).transition(.opacity)
            }
            if widgetMenu {
                editWidgetMenu.position(x: 150, y: 322).transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .top)))
            }
            if config {
                configCard.position(x: 196, y: 420).transition(.opacity.combined(with: .scale(scale: 0.94)))
            }

            if jiggle || menu {
                editPill.position(x: 74, y: 74).transition(.opacity)
            }
            if menu {
                addMenu.position(x: 128, y: 146).transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .topLeading)))
            }
            if gallery {
                sheet.transition(.move(edge: .bottom))
            }
            if let finger {
                touch.position(finger).transition(.opacity)
            }
        }
        .frame(width: 393, height: 852, alignment: .top)
    }

    private func grid(rows: Int, columns: Int = 4) -> some View {
        VStack(spacing: 30) {
            ForEach(0..<rows, id: \.self) { r in
                HStack(spacing: 29) {
                    ForEach(0..<columns, id: \.self) { c in
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(Palette.ink.opacity(0.07))
                            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(Palette.hairline))
                            .frame(width: 62, height: 62)
                            .rotationEffect(.degrees(jiggle ? ((r + c) % 2 == 0 ? 1.8 : -1.8) : 0))
                            .animation(jiggle ? .easeInOut(duration: 0.13).repeatForever(autoreverses: true) : .default,
                                       value: jiggle)
                    }
                }
            }
        }
    }

    /// The touch, as a screen recording shows it: a soft disc, pressed a little smaller, a ripple
    /// on each tap and a ring that fills while it is held.
    private var touch: some View {
        ZStack {
            Circle().fill(Palette.ink.opacity(0.28)).frame(width: 58, height: 58)
            Circle().strokeBorder(Palette.ink.opacity(0.75), lineWidth: 2.5).frame(width: 58, height: 58)
            Circle().trim(from: 0, to: hold)
                .stroke(tint.mark.color, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .frame(width: 76, height: 76)
                .shadow(color: tint.glow.color, radius: 8)
            Ripple(trigger: taps, color: tint.mark.color)
        }
        .scaleEffect(pressing ? 0.86 : 1)
    }

    private var editPill: some View {
        Text("Düzenle")
            .font(.system(size: 22, weight: .semibold))
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 20)
            .frame(height: 46)
            .background(Capsule().fill(Palette.ink.opacity(0.16)))
    }

    private var addMenu: some View {
        VStack(alignment: .leading, spacing: 0) {
            menuRow("Widget Ekle", lit: true)
            Rectangle().fill(Palette.hairline).frame(height: 1)
            menuRow("Özelleştir", lit: false)
        }
        .frame(width: 220)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(hex: 0x2A2526)))
        .shadow(color: .black.opacity(0.5), radius: 20, y: 8)
    }

    private func menuRow(_ title: LocalizedStringKey, lit: Bool) -> some View {
        Text(title)
            .font(.system(size: 20, weight: lit ? .semibold : .regular))
            .foregroundStyle(Palette.ink.opacity(lit ? 1 : 0.5))
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 52)
    }

    /// The widget gallery: the search field, the seni row, then seni's wide widget and its button.
    private var sheet: some View {
        VStack(spacing: 18) {
            Capsule().fill(Palette.ink.opacity(0.25)).frame(width: 60, height: 6).padding(.top, 12)
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").font(.system(size: 20))
                Text(verbatim: typed == 0 ? String(localized: "Widget ara") : String("seni".prefix(typed)))
                    .font(.system(size: 22))
                    .foregroundStyle(typed == 0 ? Palette.mute : Palette.ink)
                if typed > 0 && typed < 4 || stage == 2 && !row && typed == 4 {
                    Rectangle().fill(tint.mark.color).frame(width: 2, height: 24)
                }
                Spacer()
            }
            .foregroundStyle(Palette.mute)
            .padding(.horizontal, 18)
            .frame(height: 54)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Palette.ink.opacity(0.09)))
            .padding(.horizontal, 24)

            if row {
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Color(hex: 0x1A1416))
                        .overlay(Image(systemName: "heart").font(.system(size: 20, weight: .medium)).foregroundStyle(tint.mark.color))
                        .frame(width: 48, height: 48)
                    Text(verbatim: "seni").font(.system(size: 22, weight: .semibold)).foregroundStyle(Palette.ink)
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 18)).foregroundStyle(Palette.mute)
                }
                .padding(.horizontal, 30)
                .transition(.opacity.combined(with: .offset(y: 8)))
            }
            if preview {
                VStack(spacing: 12) {
                    // one page per group, as the real gallery shows them
                    HStack(spacing: 0) {
                        galleryPage(String(localized: "Şu an")) { widget(height: 128).padding(.horizontal, 30) }
                        galleryPage(String(localized: "Sayaçlar")) { NumbersMini(pinned: false, glow: false) }
                    }
                    .frame(width: 393, alignment: .leading)
                    .offset(x: -393 * CGFloat(page))
                    .frame(width: 393, height: 186, alignment: .leading)
                    .clipped()
                    HStack(spacing: 7) {
                        ForEach(0..<5, id: \.self) { i in
                            Circle().fill(Palette.ink.opacity(i == page ? 0.85 : 0.25)).frame(width: 7, height: 7)
                        }
                    }
                    Text("Widget Ekle")
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(Palette.background)
                        .frame(width: 250, height: 58)
                        .background(Capsule().fill(Palette.ink))
                }
                .transition(.opacity.combined(with: .offset(y: 12)))
            }
            Spacer()
        }
        .frame(width: 393, height: 620)
        .background(RoundedRectangle(cornerRadius: 34, style: .continuous).fill(Color(hex: 0x1E1A1B)))
        .frame(maxHeight: .infinity, alignment: .bottom)
    }

    private func galleryPage(_ title: String, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(spacing: 12) {
            Text(verbatim: title).font(.system(size: 21, weight: .semibold)).foregroundStyle(Palette.ink)
            content()
            Spacer(minLength: 0)
        }
        .frame(width: 393, height: 186)
    }

    /// Long-press on a placed widget: iOS's menu.
    private var editWidgetMenu: some View {
        VStack(alignment: .leading, spacing: 0) {
            menuRow("Widget'ı Düzenle", lit: true)
            Rectangle().fill(Palette.hairline).frame(height: 1)
            menuRow("Widget'ı Kaldır", lit: false)
        }
        .frame(width: 250)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(hex: 0x2A2526)))
        .shadow(color: .black.opacity(0.5), radius: 20, y: 8)
    }

    /// "Widget'ı Düzenle": the group's things; empty = all in turn.
    private var configCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Göster")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Palette.mute)
                .padding(.horizontal, 20)
                .frame(height: 64, alignment: .bottomLeading)
                .padding(.bottom, 6)
            configRow(String(localized: "Hepsi sırayla"), checked: !pinned)
            configRow(String(localized: "Birlikte"), checked: false)
            configRow(String(localized: "Kavuşmaya kalan"), checked: pinned)
            configRow(String(localized: "Aradaki mesafe"), checked: false)
        }
        .frame(width: 330, height: 272, alignment: .top)
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Color(hex: 0x242021)))
        .shadow(color: .black.opacity(0.5), radius: 24, y: 10)
    }

    private func configRow(_ title: String, checked: Bool) -> some View {
        HStack {
            Text(verbatim: title).font(.system(size: 20)).foregroundStyle(Palette.ink)
            Spacer()
            if checked {
                Image(systemName: "checkmark").font(.system(size: 18, weight: .semibold)).foregroundStyle(tint.mark.color)
            }
        }
        .padding(.horizontal, 20)
        .frame(height: 52)
    }

    private func widget(height: CGFloat) -> some View {
        PairWidget(left: StatusTile(name: partner ?? String(localized: "O"), icon: .home, status: String(localized: "Evde"), meta: String(localized: "2 sa")),
                   right: StatusTile(name: String(localized: "Sen"), icon: .onTheWay, status: String(localized: "Yolda"), meta: String(localized: "şimdi")),
                   height: height)
            .shadow(color: placed ? tint.glow.color.opacity(0.45) : .clear, radius: 18)
    }
}

/// The Sayaçlar group's small widget: its numbers one after another, with dots; pinned, just
/// the countdown.
private struct NumbersMini: View {
    let pinned: Bool
    let glow: Bool
    @Environment(\.neonTint) private var tint

    private static let items: [(String, String, String)] = [
        ("412", String(localized: "gün"), String(localized: "birlikte")),
        ("12", String(localized: "gün"), String(localized: "kavuşmaya")),
        ("384", "km", String(localized: "aranızda")),
    ]
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 26, style: .continuous) }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.5)) { ctx in
            let i = pinned ? 1 : Int(ctx.date.timeIntervalSinceReferenceDate / 1.5) % Self.items.count
            let item = Self.items[i]
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    if !pinned {
                        ForEach(0..<Self.items.count, id: \.self) { k in
                            Circle().fill(Palette.ink.opacity(k == i ? 0.85 : 0.25)).frame(width: 6, height: 6)
                        }
                    }
                }
                .frame(height: 8)
                Spacer(minLength: 0)
                ZStack(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(verbatim: item.0).font(Typography.serif(46)).tracking(-1.4).foregroundStyle(Palette.ink)
                            Text(verbatim: item.1).font(.system(size: 13)).foregroundStyle(Palette.ink.opacity(0.6))
                        }
                        Text(verbatim: item.2).font(.system(size: 13)).foregroundStyle(Palette.ink.opacity(0.6))
                    }
                    .id(i)
                    .transition(.opacity.combined(with: .offset(y: 6)))
                }
                .animation(Motion.ease(0.5), value: i)
                Capsule().fill(tint.mark.color).frame(width: 34, height: 2.5).padding(.top, 6)
            }
            .padding(16)
            .frame(width: 153, height: 154, alignment: .leading)
            .background(shape.fill(Palette.surface))
            .overlay(shape.strokeBorder(Palette.ink.opacity(0.08)))
            .shadow(color: glow ? tint.glow.color.opacity(0.45) : .clear, radius: 18)
        }
    }
}

/// One expanding ring per tap.
private struct Ripple: View {
    let trigger: Int
    let color: Color
    @State private var grow = false

    var body: some View {
        Circle()
            .strokeBorder(color.opacity(grow ? 0 : 0.9), lineWidth: 3)
            .frame(width: 58, height: 58)
            .scaleEffect(grow ? 1.9 : 1)
            .opacity(trigger == 0 ? 0 : 1)
            .onChange(of: trigger) {
                var t = Transaction(); t.disablesAnimations = true
                withTransaction(t) { grow = false }
                withAnimation(.easeOut(duration: 0.55)) { grow = true }
            }
    }
}
#endif
