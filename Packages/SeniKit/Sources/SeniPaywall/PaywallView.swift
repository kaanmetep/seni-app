#if os(iOS)
import SeniCore
import SeniDesign
import SeniStore
import SwiftUI
import UserNotifications

/// The hard paywall, in the house language (v2, Kaan 2026-12-09: the first was empty and vague):
/// a title like every step's, their phone's home screen with the widgets on it (v3: the bullet
/// list said nothing), two plan cards, the trial's promise, one button.
/// Used as an onboarding step and as the lock when a corner's subscription has lapsed.
public struct PaywallView: View {
    public enum Mode: Equatable {
        /// After the preview, before sign-up.
        case onboarding
        /// The corner exists but nobody's subscription is active.
        case locked
    }

    let kind: ConnectionKind
    let mode: Mode
    let onUnlocked: () -> Void
    let onBack: (() -> Void)?
    /// Locked mode only: a quiet way out ("Çıkış yap").
    let onSignOut: (() -> Void)?

    @State private var subs = Subscriptions.shared
    @State private var plan: Subscriptions.Plan = .yearly
    /// Both the buy button and the subscription watcher can report success: unlock only once,
    /// or onboarding would step twice (past sign-in).
    @State private var didUnlock = false
    /// How many widgets are on the phone so far (they arrive one by one).
    @State private var widgetsIn = 0
    /// The little life on the phone: a notification drops in, then the widget it's about changes.
    /// The notifications on screen, newest first.
    @State private var banners: [Banner] = []
    @State private var onTheWay = true
    @State private var herScore = 4
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.neonTint) private var tint
    @Environment(\.openURL) private var openURL

    public init(kind: ConnectionKind, mode: Mode, onUnlocked: @escaping () -> Void,
                onBack: (() -> Void)? = nil, onSignOut: (() -> Void)? = nil) {
        self.kind = kind
        self.mode = mode
        self.onUnlocked = onUnlocked
        self.onBack = onBack
        self.onSignOut = onSignOut
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            topBar
            header
                .padding(.top, 6)
            showcase
                .padding(.top, Self.isCompact ? 10 : 18)
                .rise(2)
            plans
                .rise(3)
            Spacer(minLength: 16)
            footer
                .rise(4)
        }
        .padding(.horizontal, 24)
        .background { light.ignoresSafeArea() }
        .task { await subs.loadProducts() }
        .task { await fillPhone(); await live() }
        .onChange(of: subs.isSubscribed) { _, now in if now { unlockOnce() } }
    }

    // MARK: Copy

    /// The title, its last mark lit like every step's (Kaan 2026-12-09: the paywall has to sit at
    /// the level of the rest).
    private var title: (words: String, mark: String) {
        switch mode {
        case .onboarding: (String(localized: "Hep ekranında"), ".")
        case .locked: (String(localized: "Kaldığınız yerden devam edin"), ".")
        }
    }

    private var subtitle: LocalizedStringKey { "Tek abonelik, ikinizi de kapsar." }

    // MARK: Pieces

    /// A wide, soft pool of warm light, so the page reads lit, not black.
    private var light: some View {
        ZStack {
            RadialGradient(colors: [Palette.lamp.opacity(0.07), .clear], center: UnitPoint(x: 0.5, y: 0.3),
                           startRadius: 0, endRadius: 420)
            RadialGradient(colors: [tint.glow.color.opacity(0.12), .clear], center: UnitPoint(x: 0.5, y: 0.72),
                           startRadius: 0, endRadius: 340)
        }
        .allowsHitTesting(false)
    }

    private var topBar: some View {
        HStack {
            if let onBack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(Palette.mute)
                        .frame(width: 30, height: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(Text("Geri"))
            }
            Spacer()
            Wordmark(size: 21).rise(0)
        }
        .frame(height: 40)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            (Text(verbatim: title.words) + Text(verbatim: title.mark).foregroundColor(tint.mark.color))
                .displayStyle(44)
                .lineLimit(mode == .onboarding ? 1 : 2)
                .minimumScaleFactor(0.6)
            Text(subtitle)
                .font(Typography.body)
                .foregroundStyle(Palette.ink.opacity(0.62))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .rise(1)
    }

    /// The point of it all, shown, not listed (Kaan 2026-12-09: "nobody reads bullet points;
    /// show how good the widgets look on the phone"): the top of their phone, its home screen
    /// with the goals, where they are and who's ahead, the widgets settling in one by one. It
    /// fades out downwards into the plans.
    private var showcase: some View {
        GeometryReader { geo in
            // as large as the room allows: the phone's top ~55% is what shows
            let width = min(geo.size.width * 0.86, geo.size.height / (PhoneMock<EmptyView>.aspect * 0.55))
            PhoneMock(width: width, glows: false) { homeScreen }
                .background {
                    // the screen's light, round and soft, never boxed in by the crop
                    Ellipse()
                        .fill(tint.bloom.color.opacity(0.13))
                        .frame(width: width * 0.9, height: width * 0.9)
                        .blur(radius: 40)
                        .offset(y: width * 0.2)
                }
                .frame(width: width, height: geo.size.height, alignment: .top)
                .clipped()
                .mask(LinearGradient(stops: [.init(color: .white, location: 0),
                                             .init(color: .white, location: 0.72),
                                             .init(color: .clear, location: 1)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(maxWidth: .infinity)
        }
        .frame(maxHeight: .infinity)
    }

    /// A home screen, in real iPhone points (see `PhoneMock`).
    private var homeScreen: some View {
        ZStack(alignment: .top) {
            widgets
            // notifications the way iOS shows them: each drops from above the screen, the newest
            // on top pushing the last down; they leave together, up and away
            VStack(spacing: 8) {
                ForEach(banners) { banner in
                    NoteCard(name: banner.title, text: banner.body, time: String(localized: "şimdi"), figure: kind.figure)
                        .frame(width: 362 / 1.22)
                        .scaleEffect(1.22)
                        .frame(height: 66)
                        .transition(.modifier(active: BannerAway(gone: true), identity: BannerAway(gone: false)))
                }
            }
            .padding(.top, 62)
        }
    }

    private var widgets: some View {
        VStack(alignment: .leading, spacing: 22) {
            WeekWidget(title: String(localized: "Spor"), me: [true, false, true, true],
                       them: [true, true, false, true], otherName: Self.other)
                .frame(width: 338, height: 158)
                .modifier(Settle(shown: widgetsIn > 0))
            HStack(spacing: 22) {
                ZStack {
                    if onTheWay {
                        PersonWidget(StatusTile(name: Self.other, icon: .onTheWay, status: String(localized: "Yolda"),
                                                meta: String(localized: "eve 12 dk")))
                            .transition(.opacity)
                    } else {
                        PersonWidget(StatusTile(name: Self.other, icon: .home, status: String(localized: "Evde"),
                                                meta: String(localized: "4 saattir")))
                            .transition(.opacity)
                    }
                }
                    .frame(width: 158, height: 158)
                    .modifier(Settle(shown: widgetsIn > 1))
                LeagueWidget(title: String(localized: "Bulaşık"), them: herScore, me: 4, otherName: Self.other)
                    .frame(width: 158, height: 158)
                    .modifier(Settle(shown: widgetsIn > 2))
            }
        }
        .frame(width: 338, alignment: .leading)
        .padding(.top, 66)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// A short screen (SE): tighter rows so the phone keeps its room.
    private static let isCompact = UIScreen.main.bounds.height < 700

    /// The example person (their names come after the paywall).
    private static let other = "Ece"

    /// Once the widgets are in, the pushes the app really sends (supabase/functions/notify), two
    /// at a time (Kaan 2026-12-09): one drops in, then the next above it, both stay a while, and
    /// they leave together. A widget follows what a notification says. Then the phone rests.
    private func live() async {
        guard !reduceMotion else { return }
        let o = Self.other
        let rounds: [[(Banner, (() -> Void)?)]] = [
            [(Banner(title: o, body: String(localized: "eve vardı")), { onTheWay = false }),
             (Banner(title: "seni", body: String(localized: "\(o) Bulaşık liginde öne geçti. 5 · 4")), { herScore = 5 })],
            [(Banner(title: o, body: String(localized: "seni özledi")), nil),
             (Banner(title: o, body: String(localized: "sana kalp atışını gönderdi")), nil)],
        ]
        try? await Task.sleep(for: .seconds(1.4))
        while !Task.isCancelled {
            for round in rounds {
                for (banner, change) in round {
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.82)) { banners.insert(banner, at: 0) }
                    if let change {
                        try? await Task.sleep(for: .seconds(0.8))
                        guard !Task.isCancelled else { return }
                        withAnimation(.easeInOut(duration: 0.7)) { change() }
                        try? await Task.sleep(for: .seconds(0.9))
                    } else {
                        try? await Task.sleep(for: .seconds(1.7))
                    }
                    guard !Task.isCancelled else { return }
                }
                try? await Task.sleep(for: .seconds(1.6))
                guard !Task.isCancelled else { return }
                withAnimation(.easeIn(duration: 0.35)) { banners.removeAll() }
                try? await Task.sleep(for: .seconds(2.6))
                guard !Task.isCancelled else { return }
            }
            // she heads out again, the league evens up: softly, with nothing on screen
            withAnimation(.easeInOut(duration: 0.8)) { onTheWay = true; herScore = 4 }
            try? await Task.sleep(for: .seconds(1.4))
        }
    }

    private func fillPhone() async {
        guard widgetsIn == 0 else { return }
        if reduceMotion { widgetsIn = 3; return }
        try? await Task.sleep(for: .seconds(0.6))
        for i in 1...3 {
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.9)) { widgetsIn = i }
            try? await Task.sleep(for: .seconds(0.45))
        }
    }

    /// Two plans, one above the other; the chosen one lit at its edge.
    private var plans: some View {
        VStack(spacing: Self.isCompact ? 8 : 10) {
            planRow(.yearly)
            planRow(.monthly)
        }
    }

    private func planRow(_ option: Subscriptions.Plan) -> some View {
        let isOn = plan == option
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        return Button {
            withAnimation(Motion.ease(0.35)) { plan = option }
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle().strokeBorder(isOn ? tint.mark.color : Palette.ink.opacity(0.28), lineWidth: 1.5)
                    Circle().fill(tint.mark.color).padding(5)
                        .shadow(color: tint.glow.color.opacity(0.7), radius: 4)
                        .opacity(isOn ? 1 : 0)
                        .scaleEffect(isOn ? 1 : 0.4)
                }
                .frame(width: 22, height: 22)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(option == .yearly ? "Yıllık" : "Aylık")
                            .font(Typography.serif(20))
                            .foregroundStyle(Palette.ink)
                        if option == .yearly, let saving = subs.yearlySavingPercent(), saving > 0 {
                            Text(verbatim: "%\(saving) daha az")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(tint.mark.color)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(tint.mark.color.opacity(0.14)))
                        }
                    }
                    Text(verbatim: detail(option))
                        .font(.system(size: 12.5))
                        .foregroundStyle(Palette.ink.opacity(0.5))
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(verbatim: subs.price(option) ?? "–")
                        .font(Typography.serif(22))
                        .tracking(-0.3)
                        .foregroundStyle(Palette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(option == .yearly ? "yılda bir" : "her ay")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Palette.ink.opacity(0.45))
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, Self.isCompact ? 11 : 16)
            .background(shape.fill(Palette.surface.opacity(isOn ? 0.95 : 0.45)))
            .overlay(shape.strokeBorder(isOn ? tint.mark.color.opacity(0.85) : Palette.hairline, lineWidth: isOn ? 1.2 : 1))
            .shadow(color: tint.glow.color.opacity(isOn ? 0.22 : 0), radius: 16)
            .contentShape(shape)
        }
        .buttonStyle(PressStyle())
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func detail(_ option: Subscriptions.Plan) -> String {
        switch option {
        case .yearly:
            if let perMonth = subs.yearlyPerMonth() { return String(localized: "ayda yalnızca \(perMonth)") }
            return String(localized: "12 ay")
        case .monthly:
            return String(localized: "istediğin an iptal")
        }
    }

    private var footer: some View {
        VStack(spacing: 12) {
            if let error = subs.lastError {
                Text(verbatim: error)
                    .font(Typography.small)
                    .foregroundStyle(Palette.ink.opacity(0.85))
                    .multilineTextAlignment(.center)
            }
            if subs.isTrialEligible {
                // the trial's promise, in one quiet line over the button
                HStack(spacing: 7) {
                    Image(systemName: "bell.fill")
                        .font(.system(size: 10.5))
                        .foregroundStyle(tint.mark.color)
                    Text("Bugün ücret yok · bitmeden bir gün önce hatırlatırız")
                        .font(.system(size: 12.5))
                        .foregroundStyle(Palette.ink.opacity(0.7))
                }
                .frame(maxWidth: .infinity)
            }
            PillButton(.filled) { Task { await buy() } } label: {
                ZStack {
                    Text(subs.isTrialEligible ? "3 gün ücretsiz başla" : "Devam et")
                        .opacity(subs.isLoading ? 0 : 1)
                    if subs.isLoading { ProgressView().tint(Palette.background) }
                }
            }
            .shadow(color: tint.glow.color.opacity(0.25), radius: 24)
            .opacity(canBuy ? 1 : 0.4)
            .disabled(!canBuy)
            Text(verbatim: disclosure)
                .font(.system(size: 11))
                .foregroundStyle(Palette.ink.opacity(0.4))
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 14) {
                Button("Geri yükle") { Task { await subs.restore() } }
                Text(verbatim: "·")
                Link("Koşullar", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                Text(verbatim: "·")
                Link("Gizlilik", destination: URL(string: "https://getseni.app/privacy")!)
                if mode == .locked, let onSignOut {
                    Text(verbatim: "·")
                    Button("Çıkış yap", action: onSignOut)
                }
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Palette.ink.opacity(0.45))
            .tint(Palette.ink.opacity(0.45))
            .buttonStyle(.plain)
        }
        .padding(.bottom, 8)
    }

    private var canBuy: Bool { !subs.isLoading } // a missing product shows a message on tap

    private var disclosure: String {
        let price = subs.price(plan) ?? ""
        let period = plan == .yearly ? String(localized: "yıllık") : String(localized: "aylık")
        if subs.isTrialEligible {
            return String(localized: "3 gün ücretsiz, sonra \(period) \(price). İstediğin an App Store'dan iptal edebilirsin.")
        }
        return String(localized: "\(period.capitalized(with: Locale(identifier: "tr_TR"))) \(price), otomatik yenilenir. İstediğin an iptal edebilirsin.")
    }

    private func buy() async {
        let wasTrial = subs.isTrialEligible
        let outcome = await subs.purchase(plan)
        guard outcome == .purchased else { return }
        if wasTrial { await TrialReminder.schedule() }
        unlockOnce()
    }

    private func unlockOnce() {
        guard !didUnlock else { return }
        didUnlock = true
        onUnlocked()
    }
}

/// One notification on the paywall's phone.
private struct Banner: Identifiable {
    let id = UUID()
    let title: String
    let body: String
}

/// A banner off the top of the screen: where it comes from and where it goes, as iOS does.
private struct BannerAway: ViewModifier {
    let gone: Bool
    func body(content: Content) -> some View {
        content
            .offset(y: gone ? -150 : 0)
            .scaleEffect(gone ? 0.96 : 1, anchor: .top)
            .opacity(gone ? 0 : 1)
    }
}

/// A widget settling onto the phone: a quiet fade as it rises a few points into place.
private struct Settle: ViewModifier {
    let shown: Bool
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 10)
    }
}

/// A local reminder one day before the trial ends (the promise on the paywall).
enum TrialReminder {
    static func schedule() async {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        guard granted else { return }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Denemenin bitmesine 1 gün var")
        content.body = String(localized: "Yarın aboneliğin başlıyor. Devam etmek istemezsen Ayarlar > Abonelikler'den iptal edebilirsin.")
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 2 * 24 * 3600, repeats: false)
        try? await center.add(UNNotificationRequest(identifier: "trial-reminder", content: content, trigger: trigger))
    }
}
#endif
