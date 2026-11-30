import SeniCore
import SeniDesign
import SwiftUI

/// "İşte köşeniz." A real iPhone rises from the bottom of the screen (only its top half
/// shows), its home screen already wearing their widgets. Above it, two line drawings:
/// Evde / Dışarıda. Choosing one changes their tile on the phone, live.
/// Bottom-left: an offer to switch the home-screen icon to the chosen kind's mark
/// (only shown when it differs from the current icon; iOS confirms the switch itself).
struct PreviewStep: View {
    let model: OnboardingModel
    @State private var iconDone = false
    @State private var place: Place = .home

    enum Place: CaseIterable {
        case home, out
        var icon: StatusIcon { self == .home ? .home : .out }
        var title: LocalizedStringKey { self == .home ? "Evde" : "Dışarıda" }
        var status: String { self == .home ? String(localized: "Evde") : String(localized: "Dışarıda") }
    }

    private var draft: OnboardingDraft { model.draft }
    private var trackers: [Tracker] { draft.selectedTrackers }
    @Namespace private var underline

    var body: some View {
        StepScaffold(model: model, showsWordmark: true) {
            VStack(alignment: .leading, spacing: 0) {
                Title("İşte\nköşeniz.", size: 46)
                    .padding(.top, 14)
                    .rise(1)
                Subtitle("Birine dokun, ana ekranında nasıl değiştiğini gör.")
                    .padding(.top, 10)
                    .rise(2)
                chooser
                    .padding(.top, 20)
                    .rise(3)
                HStack(spacing: 8) {
                    LiveDot()
                    Text("Gerçekte konumunla kendiliğinden değişir.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(Palette.mute)
                }
                .padding(.top, 12)
                .rise(4)
                phone
                    .padding(.top, 22)
                    .rise(5, base: 0.15, .phone)
            }
        } aside: {
            iconOffer
        } action: {
            GoButton("Köşemi kaydet", action: model.goNext)
        }
    }

    // MARK: Evde / Dışarıda

    private var chooser: some View {
        HStack(alignment: .bottom, spacing: 44) {
            ForEach(Place.allCases, id: \.self) { option in
                let isOn = option == place
                Button {
                    guard !isOn else { return }
                    withAnimation(Motion.ease(0.6)) { place = option }
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        option.icon.view
                            .frame(width: 96)
                        Text(option.title)
                            .font(Typography.serif(22))
                            .tracking(-0.3)
                            .foregroundStyle(Palette.ink)
                            .padding(.bottom, 9)
                            .overlay(alignment: .bottom) {
                                if isOn {
                                    NeonUnderline()
                                        .padding(.bottom, 2)
                                        .matchedGeometryEffect(id: "place", in: underline)
                                }
                            }
                    }
                    .opacity(isOn ? 1 : 0.3)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .sensoryFeedback(.selection, trigger: isOn) { _, now in now }
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    // MARK: The phone

    /// Laid out at full size and allowed to run off the bottom of the screen; it fades into
    /// the dark before it reaches the forward button.
    private var phone: some View {
        GeometryReader { geo in
            let width = min(geo.size.width + 10, 340)
            // room above and beside the phone so its glow isn't cut by the fade mask
            let room: CGFloat = 70
            PhoneMock(width: width) { homeScreen }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, room)
                .mask(alignment: .top) {
                    LinearGradient(stops: [.init(color: .black, location: 0),
                                           .init(color: .black, location: 0.45),
                                           .init(color: .black.opacity(0), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: room + geo.size.height + 40)
                        .padding(.horizontal, -room)
                }
                .padding(.top, -room)
        }
    }

    /// The home screen, in real iPhone points (393 wide): their medium widget, then two
    /// small ones, with iOS's labels underneath.
    private var homeScreen: some View {
        VStack(spacing: 0) {
            PairWidget(
                left: StatusTile(name: draft.myName.trimmed, icon: place.icon, status: place.status, meta: String(localized: "şimdi")),
                right: StatusTile(name: model.copy.otherDisplayName, icon: .waiting, status: String(localized: "Bekleniyor"),
                                  meta: String(localized: "Gelince ışığı yanacak"), isDimmed: true),
                height: 144
            )
            .frame(width: 338)
            .animation(Motion.ease(0.6), value: place)
            WidgetLabel().padding(.top, 7)
            HStack(spacing: 22) {
                VStack(spacing: 7) { dayWidget; WidgetLabel() }
                VStack(spacing: 7) { versusWidget; WidgetLabel() }
            }
            .frame(width: 338)
            .padding(.top, 16)
            Spacer(minLength: 0)
        }
        .padding(.top, 70)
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

    @ViewBuilder
    private var dayWidget: some View {
        if let since = trackers.first(where: { $0.style == .daysSince }) {
            NumberWidget(top: since.title, number: "\(model.daysTogether)", bottom: String(localized: "gün"))
        } else if let until = trackers.first(where: { $0.style == .daysUntil }) {
            NumberWidget(top: until.title, number: "–", bottom: String(localized: "tarih seçince"))
        } else {
            NumberWidget(top: String(localized: "birlikte"), number: "\(model.daysTogether)", bottom: String(localized: "gün"))
        }
    }

    /// The second small widget: another tracker they chose (a score, or the countdown);
    /// with nothing else chosen, the countdown as an example.
    @ViewBuilder
    private var versusWidget: some View {
        let hasSince = trackers.contains { $0.style == .daysSince }
        let versus = trackers.first { $0.style == .versus }
        let until = hasSince ? trackers.first { $0.style == .daysUntil } : nil
        if let versus {
            NumberWidget(top: versus.title, number: "0 · 0", bottom: String(localized: "bu hafta"))
        } else {
            let countdown = until ?? TrackerCatalog.suggestions(for: kind).first { $0.style == .daysUntil }
            NumberWidget(top: countdown?.title ?? String(localized: "Kavuşmaya kaç gün"), number: "–", bottom: String(localized: "tarih seçince"))
        }
    }
}
