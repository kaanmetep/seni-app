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
            GoButton("Köşemi kaydet", action: model.goNext)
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

    /// The home screen, in real iPhone points (393 wide): the pair widget, then a small widget
    /// for each tracker they chose, with iOS's labels underneath.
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
            WidgetLabel().padding(.top, 7)
            let rows = smallWidgets.chunked(2)
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(spacing: 22) {
                    ForEach(row) { widget in
                        VStack(spacing: 7) {
                            NumberWidget(top: widget.top, number: widget.number, bottom: widget.bottom)
                            WidgetLabel()
                        }
                    }
                    if row.count == 1 { Color.clear.frame(maxWidth: .infinity) }
                }
                .frame(width: 338)
                .padding(.top, 16)
                .rise(6 + index, base: 0.2)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 66)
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

    // MARK: Small widgets

    private struct Small: Identifiable {
        let id: String
        let top: String
        let number: String
        let bottom: String
    }

    /// Four small widgets: the trackers they chose first, then the kind's other suggestions,
    /// so the home screen always looks lived-in.
    private var smallWidgets: [Small] {
        var chosen = Array(trackers.prefix(4))
        for extra in TrackerCatalog.suggestions(for: kind) where chosen.count < 4 && !chosen.contains(where: { $0.id == extra.id }) {
            chosen.append(extra)
        }
        return chosen.map(sample)
    }

    private func sample(_ t: Tracker) -> Small {
        let me = draft.myName.trimmed.isEmpty ? String(localized: "sen") : draft.myName.trimmed
        let other = model.copy.otherDisplayName
        switch t.style {
        case .daysSince:
            let days = model.daysTogether
            if t.title.contains("yıl"), days >= 365 {
                return Small(id: t.id, top: t.title, number: "\(days / 365)", bottom: String(localized: "yıl"))
            }
            return Small(id: t.id, top: t.title, number: "\(days)", bottom: String(localized: "gün"))
        case .daysUntil:
            return Small(id: t.id, top: t.title, number: "12", bottom: String(localized: "gün kaldı"))
        case .versus:
            return Small(id: t.id, top: t.title, number: "3 · 5", bottom: kind == .crew ? String(localized: "sen · lider") : "\(me) · \(other)")
        case .distance:
            return Small(id: t.id, top: t.title, number: "348", bottom: String(localized: "km"))
        case .steps:
            return Small(id: t.id, top: t.title, number: "8.412", bottom: String(localized: "\(other) bugün"))
        }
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

private extension Array {
    func chunked(_ size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map { Array(self[$0..<Swift.min($0 + size, count)]) }
    }
}
