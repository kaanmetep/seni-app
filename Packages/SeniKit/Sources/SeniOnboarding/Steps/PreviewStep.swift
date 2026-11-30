import SeniCore
import SeniDesign
import SwiftUI

/// The preview, without a headline: their own home screen, as it will look tomorrow morning.
/// A big iPhone rises from the bottom, its home screen wearing their widgets with believable
/// numbers: both of them side by side (the other one asleep, "alarmına 7 dk var"), then
/// two drawn day counters. Above the phone, two drawn choices switch it between the home
/// screen (app icons among the widgets, so it reads as one) and the lock screen (padlock,
/// date, big clock, their lock-screen widget, two notifications, flashlight and camera).
/// Your own tile changes place on its own every few seconds.
/// Bottom-left: an offer to switch the home-screen icon to the chosen kind's mark
/// (only shown when it differs from the current icon; iOS confirms the switch itself).
struct PreviewStep: View {
    let model: OnboardingModel
    @State private var iconDone = false
    @State private var place: Place = .home
    /// Home screen or lock screen, chosen above the phone.
    @State private var isUnlocked = true
    @Namespace private var underline

    enum Place: CaseIterable {
        case home, out, onTheWay
        var icon: StatusIcon {
            switch self {
            case .home: .home
            case .out: .out
            case .onTheWay: .onTheWay
            }
        }
        var status: String {
            switch self {
            case .home: String(localized: "Evde")
            case .out: String(localized: "Dışarıda")
            case .onTheWay: String(localized: "Yolda")
            }
        }
        var next: Place {
            let all = Place.allCases
            return all[(all.firstIndex(of: self)! + 1) % all.count]
        }
    }

    private var draft: OnboardingDraft { model.draft }
    private var trackers: [Tracker] { draft.selectedTrackers }

    var body: some View {
        StepScaffold(model: model, showsWordmark: true) {
            VStack(alignment: .leading, spacing: 0) {
                chooser
                    .padding(.top, 8)
                    .rise(1)
                phone
                    .padding(.top, 26)
                    .rise(2, base: 0.1, .phone)
            }
        } aside: {
            iconOffer
        } action: {
            GoButton("Hadi kuralım", action: model.goNext)
        }
        .task {
            // your tile lives on its own: every few seconds you're somewhere else
            try? await Task.sleep(for: .seconds(2.6))
            while !Task.isCancelled {
                if isUnlocked { withAnimation(Motion.ease(0.9)) { place = place.next } }
                try? await Task.sleep(for: .seconds(2.6))
            }
        }
    }

    // MARK: Ana ekran / Kilit ekranı

    private var chooser: some View {
        HStack(alignment: .bottom, spacing: 40) {
            option(isHome: true)
            option(isHome: false)
        }
        .frame(maxWidth: .infinity)
    }

    private func option(isHome: Bool) -> some View {
        let isOn = isUnlocked == isHome
        return Button {
            guard !isOn else { return }
            withAnimation(Motion.ease(0.9)) { isUnlocked = isHome }
        } label: {
            VStack(spacing: 8) {
                Group {
                    if isHome { HomeScreenDrawing() } else { LockScreenDrawing() }
                }
                .frame(width: 74, height: 44)
                Text(isHome ? "Ana ekran" : "Kilit ekranı")
                    .font(Typography.serif(18))
                    .tracking(-0.2)
                    .foregroundStyle(Palette.ink)
                    .padding(.bottom, 8)
                    .overlay(alignment: .bottom) {
                        if isOn {
                            NeonUnderline()
                                .padding(.bottom, 1)
                                .matchedGeometryEffect(id: "screen", in: underline)
                        }
                    }
            }
            .opacity(isOn ? 1 : 0.35)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .sensoryFeedback(.selection, trigger: isOn) { _, now in now }
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: The phone

    /// Laid out at full size and allowed to run off the bottom of the screen; it fades into
    /// the dark before it reaches the forward button.
    private var phone: some View {
        GeometryReader { geo in
            let width = min(geo.size.width + 16, 360)
            // room above and beside the phone so its glow isn't cut by the fade mask
            let room: CGFloat = 70
            PhoneMock(width: width, showsStatusTime: isUnlocked) { screens }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, room)
                .mask(alignment: .top) {
                    LinearGradient(stops: [.init(color: .black, location: 0),
                                           .init(color: .black, location: 0.62),
                                           .init(color: .black.opacity(0), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: room + geo.size.height + 30)
                        .padding(.horizontal, -room)
                }
                .padding(.top, -room)
        }
    }

    /// The lock screen slides up and away like a real unlock; the home screen is underneath,
    /// coming up from slightly smaller (iOS's zoom-in on unlock).
    private var screens: some View {
        ZStack(alignment: .top) {
            homeScreen
                .scaleEffect(isUnlocked ? 1 : 0.92)
                .opacity(isUnlocked ? 1 : 0)
            lockScreen
                .offset(y: isUnlocked ? -900 : 0)
                .opacity(isUnlocked ? 0 : 1)
        }
    }

    /// The home screen, in real iPhone points (393 wide): the pair widget, the two day
    /// counters drawn like the tracker shelf, and lower down two notifications, as if it were
    /// their phone a moment from now.
    private var homeScreen: some View {
        VStack(spacing: 0) {
            PairWidget(left: myTile, right: otherTile, height: 158)
                .frame(width: 338)
                .animation(Motion.ease(0.6), value: place)
                .sensoryFeedback(.selection, trigger: place)
            HStack(spacing: 22) {
                ArtWidget(tracker: sinceTracker, number: "\(model.daysTogether)", unit: String(localized: "gün"))
                ArtWidget(tracker: untilTracker, number: "12", unit: String(localized: "gün kaldı"))
            }
            .frame(width: 338)
            .padding(.top, 22)
            Spacer(minLength: 0)
        }
        .padding(.top, 66)
    }

    /// iOS's lock screen: the date, the big clock, their lock-screen widget under it, and
    /// the two notifications low on the screen.
    private var lockScreen: some View {
        VStack(spacing: 0) {
            Image(systemName: "lock.fill")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Palette.ink.opacity(0.85))
                .padding(.bottom, 8)
            // the date line with their inline widget beside it
            HStack(spacing: 7) {
                Text(Date.now, format: .dateTime.weekday(.abbreviated).day())
                    .environment(\.locale, Locale(identifier: "tr_TR"))
                Image(systemName: kind == .crew ? "house.fill" : "moon.fill")
                    .font(.system(size: 16, weight: .semibold))
                Text(verbatim: inlineText)
            }
            .font(.system(size: 21, weight: .semibold))
            .foregroundStyle(Palette.ink.opacity(0.78))
            .lineLimit(1)
            Text(verbatim: "9:41")
                .font(.system(size: 112, weight: .semibold))
                .tracking(-2)
                .foregroundStyle(Palette.ink.opacity(0.94))
                .shadow(color: kind.tint.glow.color.opacity(0.25), radius: 30)
                .padding(.top, -12)
            HStack(spacing: 12) {
                lockWidget
                LockCircle(symbol: "heart.fill", number: "\(model.daysTogether)")
                LockCircle(symbol: "hourglass", number: "12", ring: 0.6)
            }
            .padding(.top, 2)
            VStack(spacing: 8) {
                ForEach(Array(notes.enumerated()), id: \.offset) { index, note in
                    NoteCard(name: note.0, text: note.1, time: note.2, figure: kind.figure)
                        .frame(width: 358 / 1.22)
                        .scaleEffect(1.22)
                        .frame(height: 56)
                        .rise(8 + index * 3, base: 0.4)
                }
            }
            .padding(.top, 64)
            Spacer(minLength: 0)
            HStack {
                LockButton(symbol: "flashlight.off.fill")
                Spacer()
                LockButton(symbol: "camera.fill")
            }
            .padding(.horizontal, 46)
            .padding(.top, 26)
            Capsule()
                .fill(Palette.ink.opacity(0.85))
                .frame(width: 140, height: 5)
                .padding(.top, 20)
                .padding(.bottom, 9)
        }
        .padding(.top, 52)
        .frame(maxWidth: .infinity)
    }

    /// What the inline widget beside the date says.
    private var inlineText: String {
        kind == .crew ? String(localized: "3'ü evde") : String(localized: "\(model.copy.otherDisplayName) uyuyor")
    }

    /// The rectangular lock-screen widget: monochrome, as iOS tints it.
    private var lockWidget: some View {
        let sleeping = kind != .crew
        return HStack(spacing: 8) {
            (sleeping ? StatusIcon.sleeping : StatusIcon.home).view
                .frame(width: 36, height: 28)
                .saturation(0)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: model.copy.otherDisplayName)
                    .font(.system(size: 13, weight: .semibold))
                Text(verbatim: sleeping ? String(localized: "Uyuyor") : String(localized: "3'ü evde"))
                    .font(.system(size: 15, weight: .bold))
                Text(verbatim: sleeping ? String(localized: "alarmına 7 dk var") : String(localized: "2'si dışarıda"))
                    .font(.system(size: 13))
                    .opacity(0.8)
            }
            .lineLimit(1)
        }
        .foregroundStyle(Palette.ink.opacity(0.82))
        .padding(.horizontal, 10)
        .frame(width: 170, height: 72, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Palette.ink.opacity(0.08)))
    }

    private var sinceTracker: Tracker {
        trackers.first { $0.style == .daysSince }
            ?? TrackerCatalog.suggestions(for: kind).first { $0.style == .daysSince }!
    }

    private var untilTracker: Tracker {
        trackers.first { $0.style == .daysUntil }
            ?? TrackerCatalog.suggestions(for: kind).first { $0.style == .daysUntil }!
    }

    /// Three notifications, newest first: an alarm about to ring, the toilet league, a homecoming.
    private var notes: [(String, String, String)] {
        let other = kind == .crew ? String(localized: "Ece") : model.copy.otherDisplayName
        let app = String(localized: "Seni")
        return [(app, String(localized: "\(TurkishSuffix.genitive(other)) alarmının bitmesine 7 dk kaldı."), String(localized: "şimdi")),
                (app, String(localized: "\(other) Tuvalet liginde öne geçti. 5 · 3"), String(localized: "12 dk önce")),
                (app, String(localized: "\(other) eve vardı."), String(localized: "4 saat önce"))]
    }

    private var myTile: StatusTile {
        StatusTile(name: draft.myName.trimmed.isEmpty ? String(localized: "Sen") : draft.myName.trimmed,
                   icon: place.icon, status: place.status,
                   meta: place == .onTheWay ? String(localized: "eve 12 dk") : String(localized: "şimdi"))
    }

    /// The other side, as it would really look: asleep with an alarm in 7 minutes;
    /// a group shows how many are home.
    private var otherTile: StatusTile {
        if kind == .crew {
            return StatusTile(name: model.copy.otherDisplayName, icon: .home, status: String(localized: "3'ü evde"),
                              meta: String(localized: "2'si dışarıda"))
        }
        return StatusTile(name: model.copy.otherDisplayName, icon: .sleeping, status: String(localized: "Uyuyor"),
                          meta: String(localized: "alarmına 7 dk var"))
    }

    private var kind: ConnectionKind { draft.kind }

    @ViewBuilder
    private var iconOffer: some View {
        if iconDone {
            HStack(spacing: 10) {
                AppIconThumb(kind, size: 30)
                Text("İkonun hazır.")
                    .font(Typography.small)
                    .foregroundStyle(Palette.mute)
            }
            .transition(.opacity)
        } else if AppIconStyle.isSupported, !AppIconStyle.isCurrent(kind) {
            HStack(spacing: 10) {
                AppIconThumb(kind, size: 30)
                TextAction(iconOfferTitle) {
                    Task {
                        if await AppIconStyle.apply(kind) {
                            withAnimation(Motion.ease(0.5)) { iconDone = true }
                        }
                    }
                }
            }
            .transition(.opacity)
        }
    }

    private var iconOfferTitle: LocalizedStringKey {
        switch kind {
        case .love: "İkon da kalp olsun"
        case .bff: "İkon da halka olsun"
        case .crew: "İkon da ilmek olsun"
        }
    }
}

/// A small widget in the tracker shelf's language: the drawing set large and off-axis,
/// running out of the top-right corner (cropped by the widget's edge, lit from inside),
/// the number low on the left. Asymmetric on purpose.
private struct ArtWidget: View {
    let tracker: Tracker
    let number: String
    let unit: String
    @Environment(\.neonTint) private var tint

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 26, style: .continuous) }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // a little light where the drawing sits
            Circle()
                .fill(tint.glow.color.opacity(0.16))
                .frame(width: 120, height: 120)
                .blur(radius: 30)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .offset(x: 20, y: -24)
            TrackerArt(for: tracker, isLit: true)
                .frame(width: 96, height: 96)
                .rotationEffect(.degrees(-8))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .offset(x: 18, y: -14)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(verbatim: number)
                        .font(Typography.serif(42))
                        .tracking(-1.3)
                        .foregroundStyle(Palette.ink)
                    Text(verbatim: unit)
                        .font(.system(size: 11))
                        .foregroundStyle(Palette.ink.opacity(0.6))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                Text(verbatim: tracker.title)
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.ink.opacity(0.6))
                    .lineLimit(1)
            }
            .padding(15)
        }
        .aspectRatio(1, contentMode: .fit)
        .background(shape.fill(Palette.surface.opacity(0.92)))
        .clipShape(shape)
        .overlay(shape.strokeBorder(Palette.ink.opacity(0.08)))
        .background(shape.fill(.black.opacity(0.01)).shadow(color: .black.opacity(0.45), radius: 18, y: 12))
    }
}

/// Flashlight / camera at the bottom of the lock screen.
private struct LockButton: View {
    let symbol: String
    var body: some View {
        Circle()
            .fill(Palette.ink.opacity(0.12))
            .frame(width: 50, height: 50)
            .overlay(Image(systemName: symbol).font(.system(size: 19)).foregroundStyle(Palette.ink.opacity(0.9)))
    }
}

/// The "Ana ekran" choice: a phone standing on the line, its widget lit, icons as small squares.
private struct HomeScreenDrawing: View {
    @Environment(\.neonTint) private var tint
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let line = StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)
            var ground = Path()
            ground.move(to: CGPoint(x: 0, y: h - 1)); ground.addLine(to: CGPoint(x: w, y: h - 1))
            ctx.stroke(ground, with: .color(Palette.ink), style: line)
            let body = CGRect(x: w * 0.34, y: 1, width: w * 0.32, height: h - 2)
            ctx.stroke(Path(roundedRect: body, cornerRadius: 5), with: .color(Palette.ink), style: line)
            let gap = body.width * 0.1
            let left = body.minX + body.width * 0.15
            let cell = (body.width * 0.7 - gap) / 2
            let widget = CGRect(x: left, y: body.minY + 7, width: cell * 2 + gap, height: cell)
            var glow = ctx
            glow.addFilter(.shadow(color: tint.glow.color.opacity(0.9), radius: 4))
            glow.fill(Path(roundedRect: widget, cornerRadius: 1.6), with: .color(tint.mark.color))
            for row in 0..<2 {
                for col in 0..<2 {
                    let r = CGRect(x: left + CGFloat(col) * (cell + gap), y: widget.maxY + gap + CGFloat(row) * (cell + gap),
                                   width: cell, height: cell)
                    ctx.stroke(Path(roundedRect: r, cornerRadius: 1.4), with: .color(Palette.ink.opacity(0.85)), lineWidth: 1.1)
                }
            }
        }
    }
}

/// The "Kilit ekranı" choice: a padlock on the line, its keyhole lit.
private struct LockScreenDrawing: View {
    @Environment(\.neonTint) private var tint
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let line = StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)
            var ground = Path()
            ground.move(to: CGPoint(x: 0, y: h - 1)); ground.addLine(to: CGPoint(x: w, y: h - 1))
            ctx.stroke(ground, with: .color(Palette.ink), style: line)
            let lockBody = CGRect(x: w * 0.33, y: h * 0.44, width: w * 0.34, height: h * 0.56 - 1)
            ctx.stroke(Path(roundedRect: lockBody, cornerRadius: 4), with: .color(Palette.ink), style: line)
            let sx = lockBody.width * 0.2
            let radius = lockBody.width / 2 - sx
            var shackle = Path()
            shackle.move(to: CGPoint(x: lockBody.minX + sx, y: lockBody.minY))
            shackle.addLine(to: CGPoint(x: lockBody.minX + sx, y: h * 0.06 + radius))
            shackle.addArc(center: CGPoint(x: lockBody.midX, y: h * 0.06 + radius), radius: radius,
                           startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            shackle.addLine(to: CGPoint(x: lockBody.maxX - sx, y: lockBody.minY))
            ctx.stroke(shackle, with: .color(Palette.ink), style: line)
            var glow = ctx
            glow.addFilter(.shadow(color: tint.glow.color.opacity(0.9), radius: 4))
            let hole = CGRect(x: lockBody.midX - 2.4, y: lockBody.midY - 4, width: 4.8, height: 4.8)
            glow.fill(Path(ellipseIn: hole), with: .color(tint.mark.color))
            var stem = Path()
            stem.move(to: CGPoint(x: lockBody.midX, y: hole.maxY)); stem.addLine(to: CGPoint(x: lockBody.midX, y: hole.maxY + 5))
            glow.stroke(stem, with: .color(tint.mark.color), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
    }
}

/// A round lock-screen widget: iOS's soft disc, a small symbol saying what it counts
/// (heart = together, hourglass = until), the number, "gün"; optionally a ring filling up.
private struct LockCircle: View {
    let symbol: String
    let number: String
    var ring: Double? = nil

    var body: some View {
        ZStack {
            Circle().fill(Palette.ink.opacity(0.08))
            if let ring {
                Circle()
                    .trim(from: 0, to: ring)
                    .stroke(Palette.ink.opacity(0.82), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(4)
            }
            VStack(spacing: 0) {
                Image(systemName: symbol).font(.system(size: 11, weight: .semibold))
                Text(verbatim: number)
                    .font(Typography.serif(21))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("gün").font(.system(size: 9.5, weight: .medium)).padding(.top, -2)
            }
            .padding(8)
        }
        .foregroundStyle(Palette.ink.opacity(0.85))
        .frame(width: 72, height: 72)
    }
}
