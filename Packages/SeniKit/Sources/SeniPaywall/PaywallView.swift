#if os(iOS)
import SeniCore
import SeniDesign
import SeniStore
import SwiftUI
import UserNotifications

/// The hard paywall, in the house language (v2, Kaan 2026-12-09: the first was empty and vague):
/// a title like every step's, the three things that open, two plan cards, the trial's promise,
/// one button.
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
                .padding(.top, 10)
            Spacer(minLength: 20)
            features
                .rise(2)
            Spacer(minLength: 20)
            plans
                .rise(3)
            Spacer(minLength: 16)
            footer
                .rise(4)
        }
        .padding(.horizontal, 24)
        .background { light.ignoresSafeArea() }
        .task { await subs.loadProducts() }
        .onChange(of: subs.isSubscribed) { _, now in if now { unlockOnce() } }
    }

    // MARK: Copy

    /// The title, its last mark lit like every step's (Kaan 2026-12-09: the paywall has to sit at
    /// the level of the rest).
    private var title: (words: String, mark: String) {
        switch mode {
        case .onboarding: (String(localized: "Her şey hazır"), ".")
        case .locked: (String(localized: "Kaldığınız yerden devam edin"), ".")
        }
    }

    private var subtitle: LocalizedStringKey { "Tek abonelik, ikinizi de kapsar." }

    /// What opens, in their words: three lines, no more.
    private var included: [(symbol: String, title: LocalizedStringKey, detail: LocalizedStringKey)] {
        [
            ("rectangle.stack.fill", "Kilit ekranında, ana ekranında", "Bütün widget'lar, istediğin kadar"),
            ("location.fill", "Evde mi, yolda mı, uyuyor mu", "Şu an ne yaptığı, kendiliğinden"),
            ("trophy.fill", "Sayaçlar, hedefler, ligler", "Sınırsız, ikiniz için"),
        ]
    }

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
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(Typography.body)
                .foregroundStyle(Palette.ink.opacity(0.62))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .rise(1)
    }

    /// What they get: a small lit symbol, a line, a quieter line under it.
    private var features: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(Array(included.enumerated()), id: \.offset) { _, item in
                HStack(spacing: 14) {
                    Image(systemName: item.symbol)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(tint.mark.color)
                        .shadow(color: tint.glow.color.opacity(0.5), radius: 4)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Palette.surface.opacity(0.9)))
                        .overlay(Circle().strokeBorder(Palette.hairline))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Palette.ink)
                        Text(item.detail)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Palette.ink.opacity(0.5))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Two plans, one above the other; the chosen one lit at its edge.
    private var plans: some View {
        VStack(spacing: 10) {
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
            .padding(.vertical, 16)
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
