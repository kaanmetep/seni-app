import SeniCore
import SeniDesign
import SwiftUI

/// The preview, without a headline: their own home screen, as it will look tomorrow morning.
/// A big iPhone rises from the bottom, its home screen wearing their widgets with believable
/// numbers: both of them side by side (the other one asleep, "alarmına 7 dk var"), then
/// two drawn day counters. It opens locked (date, big clock, their lock-screen widget, two
/// notifications) and unlocks by itself; tapping the phone locks/unlocks it. Your own tile
/// changes place on its own every few seconds.
/// Bottom-left: an offer to switch the home-screen icon to the chosen kind's mark
/// (only shown when it differs from the current icon; iOS confirms the switch itself).
struct PreviewStep: View {
    let model: OnboardingModel
    @State private var iconDone = false
    @State private var place: Place = .home
    /// The phone opens locked (big clock, lock-screen widget, notifications), then unlocks
    /// to the home screen. Tapping the phone switches between the two.
    @State private var isUnlocked = false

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
                phone
                    .padding(.top, 18)
                    .rise(2, base: 0.1, .phone)
            }
        } aside: {
            iconOffer
        } action: {
            GoButton("Hadi kuralım", action: model.goNext)
        }
        .task {
            // locked first: long enough to read the clock and the two notifications
            try? await Task.sleep(for: .seconds(4.2))
            withAnimation(Motion.ease(1.0)) { isUnlocked = true }
            // then your tile lives on its own: every few seconds you're somewhere else
            try? await Task.sleep(for: .seconds(2.6))
            while !Task.isCancelled {
                if isUnlocked { withAnimation(Motion.ease(0.9)) { place = place.next } }
                try? await Task.sleep(for: .seconds(2.6))
            }
        }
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
                .contentShape(Rectangle())
                .onTapGesture { withAnimation(Motion.ease(0.9)) { isUnlocked.toggle() } }
                .sensoryFeedback(.impact(weight: .light, intensity: 0.7), trigger: isUnlocked)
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
            Text(Date.now, format: .dateTime.day().month(.wide).weekday(.wide))
                .font(.system(size: 21, weight: .semibold))
                .foregroundStyle(Palette.ink.opacity(0.78))
                .environment(\.locale, Locale(identifier: "tr_TR"))
            Text(verbatim: "9:41")
                .font(.system(size: 112, weight: .semibold))
                .tracking(-2)
                .foregroundStyle(Palette.ink.opacity(0.94))
                .shadow(color: kind.tint.glow.color.opacity(0.25), radius: 30)
                .padding(.top, -12)
            lockWidget
                .padding(.top, 2)
            Spacer(minLength: 0)
            VStack(spacing: 8) {
                ForEach(Array(notes.enumerated()), id: \.offset) { index, note in
                    NoteCard(name: note.0, text: note.1, time: note.2, figure: kind.figure)
                        .frame(width: 358 / 1.22)
                        .scaleEffect(1.22)
                        .frame(height: 56)
                        .rise(8 + index * 3, base: 0.4)
                }
            }
            .padding(.bottom, 270)
        }
        .padding(.top, 62)
        .frame(maxWidth: .infinity)
    }

    /// The rectangular lock-screen widget: monochrome, as iOS tints it.
    private var lockWidget: some View {
        let sleeping = kind != .crew
        return HStack(spacing: 10) {
            (sleeping ? StatusIcon.sleeping : StatusIcon.home).view
                .frame(width: 44, height: 34)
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
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.ink.opacity(0.08)))
    }

    private var sinceTracker: Tracker {
        trackers.first { $0.style == .daysSince }
            ?? TrackerCatalog.suggestions(for: kind).first { $0.style == .daysSince }!
    }

    private var untilTracker: Tracker {
        trackers.first { $0.style == .daysUntil }
            ?? TrackerCatalog.suggestions(for: kind).first { $0.style == .daysUntil }!
    }

    /// Two notifications, newest first: what the other side does without typing a word.
    private var notes: [(String, String, String)] {
        let other = kind == .crew ? String(localized: "Ece") : model.copy.otherDisplayName
        let app = String(localized: "Seni")
        return [(app, String(localized: "\(TurkishSuffix.genitive(other)) alarmının bitmesine 7 dk kaldı."), String(localized: "şimdi")),
                (app, String(localized: "\(other) eve vardı."), String(localized: "4 dk önce"))]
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
