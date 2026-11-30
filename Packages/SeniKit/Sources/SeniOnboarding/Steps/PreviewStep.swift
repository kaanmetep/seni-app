import SeniCore
import SeniDesign
import SwiftUI

/// The preview, without a headline: their own home screen, as it will look tomorrow morning.
/// A big iPhone rises from the bottom, its home screen wearing their widgets with believable
/// numbers: both of them side by side (the other one asleep, "alarmına 7 dk var"), then one
/// small widget per tracker they chose. Tapping your own tile changes your status; touching
/// the phone lifts it a little towards you, like picking it up.
/// Bottom-left: an offer to switch the home-screen icon to the chosen kind's mark
/// (only shown when it differs from the current icon; iOS confirms the switch itself).
struct PreviewStep: View {
    let model: OnboardingModel
    @State private var iconDone = false
    @State private var place: Place = .home
    @State private var isLifted = false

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
                HStack(spacing: 8) {
                    LiveDot()
                    Text("Kutuna dokun, durumun değişsin.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(Palette.mute)
                }
                .padding(.top, 10)
                .rise(1)
                phone
                    .padding(.top, 14)
                    .rise(2, base: 0.1, .phone)
            }
        } aside: {
            iconOffer
        } action: {
            GoButton("Hadi kuralım", action: model.goNext)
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
            PhoneMock(width: width) { homeScreen }
                .offset(y: isLifted ? -16 : 0)
                .scaleEffect(isLifted ? 1.012 : 1, anchor: .bottom)
                .shadow(color: .black.opacity(isLifted ? 0.55 : 0), radius: 30, y: 24)
                .animation(Motion.ease(0.5), value: isLifted)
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
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in if !isLifted { isLifted = true } }
                        .onEnded { _ in isLifted = false }
                )
                .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: isLifted) { _, now in now }
        }
    }

    /// The home screen, in real iPhone points (393 wide): the pair widget, the two day
    /// counters drawn like the tracker shelf, and lower down two notifications, as if it were
    /// their phone a moment from now.
    private var homeScreen: some View {
        VStack(spacing: 0) {
            PairWidget(left: myTile, right: otherTile, height: 150)
                .frame(width: 338)
                .overlay(alignment: .leading) {
                    // your own tile is the switch
                    Color.clear
                        .frame(width: 169)
                        .contentShape(Rectangle())
                        .onTapGesture { withAnimation(Motion.ease(0.6)) { place = place.next } }
                }
                .animation(Motion.ease(0.6), value: place)
                .sensoryFeedback(.selection, trigger: place)
                .rise(5, base: 0.2)
            HStack(spacing: 22) {
                ArtWidget(tracker: sinceTracker, number: "\(model.daysTogether)", unit: String(localized: "gün"))
                ArtWidget(tracker: untilTracker, number: "12", unit: String(localized: "gün kaldı"))
            }
            .frame(width: 338)
            .padding(.top, 22)
            .rise(6, base: 0.2)
            VStack(spacing: 8) {
                ForEach(Array(notes.enumerated()), id: \.offset) { index, note in
                    NoteCard(name: note.0, text: note.1, time: note.2, figure: kind.figure)
                        .frame(width: 338 / 1.22)
                        .scaleEffect(1.22)
                        .frame(height: 56)
                        .rise(8 + index * 3, base: 0.3)
                }
            }
            .padding(.top, 54)
            Spacer(minLength: 0)
        }
        .padding(.top, 66)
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
        let other = model.copy.otherDisplayName
        switch kind {
        case .love:
            return [(other, String(localized: "seni özledi."), String(localized: "şimdi")),
                    (other, String(localized: "eve vardı."), String(localized: "4 dk önce"))]
        case .bff:
            return [(other, String(localized: "seni dürttü."), String(localized: "şimdi")),
                    (other, String(localized: "eve vardı."), String(localized: "4 dk önce"))]
        case .crew:
            return [(other, String(localized: "Ece herkesi çağırıyor."), String(localized: "şimdi")),
                    (other, String(localized: "Can eve vardı."), String(localized: "4 dk önce"))]
        }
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

/// A small widget in the tracker shelf's language: the drawing, lit, over one serif number.
private struct ArtWidget: View {
    let tracker: Tracker
    let number: String
    let unit: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TrackerArt(for: tracker, isLit: true)
                .frame(height: 50)
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 6)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(verbatim: number)
                    .font(Typography.serif(40))
                    .tracking(-1.2)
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
                .padding(.top, 3)
        }
        .padding(15)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .aspectRatio(1, contentMode: .fit)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Palette.surface.opacity(0.92))
                .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(Palette.ink.opacity(0.08)))
                .shadow(color: .black.opacity(0.45), radius: 18, y: 12)
        )
    }
}
