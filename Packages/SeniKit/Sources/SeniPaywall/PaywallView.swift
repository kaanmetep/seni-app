#if os(iOS)
import SeniCore
import SeniDesign
import SeniStore
import SwiftUI
import UserNotifications

/// The hard paywall, in the house language: the mark writes itself in, a three-day thread shows
/// exactly what happens during the trial, two plans as typographic rows, one forward button.
/// Used as an onboarding step and as the lock when a corner's subscription has lapsed.
public struct PaywallView: View {
    public enum Mode: Equatable {
        /// After "İşte köşeniz.", before sign-up.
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
        VStack(spacing: 0) {
            topBar
            header
                .padding(.top, 14)
            Spacer(minLength: 18)
            plans
                .rise(2)
            if subs.isTrialEligible {
                TrialLine()
                    .padding(.top, 34)
                    .rise(3)
            }
            Spacer(minLength: 18)
            footer
                .rise(4)
        }
        .padding(.horizontal, 24)
        .background { light.ignoresSafeArea() }
        .task { await subs.loadProducts() }
        .onChange(of: subs.isSubscribed) { _, now in if now { unlockOnce() } }
    }

    // MARK: Copy

    private var title: LocalizedStringKey {
        switch mode {
        case .onboarding: "Her şey hazır."
        case .locked: "Kaldığınız yerden\ndevam edin."
        }
    }

    private var subtitle: LocalizedStringKey {
        switch kind {
        case .love, .bff: "Tek abonelik, ikinizi de kapsar."
        case .crew: "Tek abonelik, bütün grubu kapsar."
        }
    }

    // MARK: Pieces

    /// A wide, soft pool of warm light in the middle of the screen, so the page reads lit, not black.
    private var light: some View {
        ZStack {
            RadialGradient(colors: [Palette.lamp.opacity(0.10), .clear], center: UnitPoint(x: 0.5, y: 0.42),
                           startRadius: 0, endRadius: 420)
            RadialGradient(colors: [tint.glow.color.opacity(0.16), .clear], center: UnitPoint(x: 0.5, y: 0.5),
                           startRadius: 0, endRadius: 300)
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
        VStack(spacing: 10) {
            Text(title)
                .displayStyle(38)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(Typography.body)
                .foregroundStyle(Palette.ink.opacity(0.62))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .rise(1)
    }

    /// Two plans side by side, a hairline between them; the chosen one sits in a pool of light
    /// that glides across when the choice changes. No boxes.
    private var plans: some View {
        HStack(spacing: 0) {
            planColumn(.yearly)
            Rectangle().fill(Palette.hairline).frame(width: 1).padding(.vertical, 18)
            planColumn(.monthly)
        }
        .fixedSize(horizontal: false, vertical: true)
        .background {
            GeometryReader { geo in
                Ellipse()
                    .fill(RadialGradient(colors: [tint.glow.color.opacity(0.22), tint.glow.color.opacity(0)],
                                         center: .center, startRadius: 0, endRadius: geo.size.width * 0.3))
                    .frame(width: geo.size.width * 0.62, height: geo.size.height * 1.25)
                    .position(x: geo.size.width * (plan == .yearly ? 0.25 : 0.75), y: geo.size.height / 2)
                    .blur(radius: 8)
            }
            .allowsHitTesting(false)
        }
        .animation(Motion.ease(0.55), value: plan)
    }

    private func planColumn(_ option: Subscriptions.Plan) -> some View {
        let isOn = plan == option
        return Button {
            withAnimation(Motion.ease(0.45)) { plan = option }
        } label: {
            VStack(spacing: 0) {
                Group {
                    if option == .yearly, let saving = subs.yearlySavingPercent(), saving > 0 {
                        Text(verbatim: "%\(saving) daha az")
                            .foregroundStyle(tint.mark.color)
                            .shadow(color: tint.glow.color.opacity(0.6), radius: 5)
                    } else {
                        Text(verbatim: " ")
                    }
                }
                .font(.system(size: 11.5, weight: .medium))
                .tracking(0.3)
                Text(option == .yearly ? "Yıllık" : "Aylık")
                    .font(Typography.serif(19))
                    .foregroundStyle(Palette.ink.opacity(0.85))
                    .padding(.top, 10)
                Text(verbatim: subs.price(option) ?? "–")
                    .font(Typography.serif(34))
                    .tracking(-0.6)
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.top, 6)
                Text(verbatim: detail(option))
                    .font(.system(size: 12.5))
                    .foregroundStyle(Palette.ink.opacity(0.55))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.top, 4)
                NeonUnderline()
                    .frame(width: 34)
                    .opacity(isOn ? 1 : 0)
                    .padding(.top, 16)
            }
            .padding(.vertical, 22)
            .frame(maxWidth: .infinity)
            .opacity(isOn ? 1 : 0.42)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func detail(_ option: Subscriptions.Plan) -> String {
        switch option {
        case .yearly:
            if let perMonth = subs.yearlyPerMonth() { return String(localized: "yılda bir · ayda \(perMonth)") }
            return String(localized: "yılda bir")
        case .monthly:
            return String(localized: "her ay")
        }
    }

    private var footer: some View {
        VStack(spacing: 14) {
            if let error = subs.lastError {
                Text(verbatim: error)
                    .font(Typography.small)
                    .foregroundStyle(Palette.ink.opacity(0.85))
                    .multilineTextAlignment(.center)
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
                .font(.system(size: 11.5))
                .foregroundStyle(Palette.ink.opacity(0.45))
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
            .foregroundStyle(Palette.ink.opacity(0.5))
            .tint(Palette.ink.opacity(0.5))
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

/// The trial in one quiet line: three points on a thread of light. Bugün → 2. gün → 3. gün.
private struct TrialLine: View {
    @Environment(\.neonTint) private var tint

    private let points: [(LocalizedStringKey, LocalizedStringKey)] = [
        ("Bugün", "Her şey açık"),
        ("2. gün", "Hatırlatırız"),
        ("3. gün", "Abonelik başlar"),
    ]

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                VStack(spacing: 9) {
                    Circle()
                        .fill(index == 0 ? tint.mark.color : Palette.ink.opacity(0.4))
                        .frame(width: 6, height: 6)
                        .shadow(color: index == 0 ? tint.glow.color : .clear, radius: 5)
                    Text(point.0)
                        .font(Typography.serif(15))
                        .foregroundStyle(Palette.ink.opacity(index == 0 ? 1 : 0.8))
                    Text(point.1)
                        .font(.system(size: 11.5))
                        .foregroundStyle(Palette.ink.opacity(0.5))
                }
                .frame(maxWidth: .infinity)
            }
        }
        .background(alignment: .top) {
            // the thread joining the three days, from the first dot's center to the last
            GeometryReader { geo in
                LinearGradient(colors: [tint.glow.color.opacity(0.7), Palette.ink.opacity(0.14)],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: geo.size.width * 2 / 3, height: 1)
                    .offset(x: geo.size.width / 6, y: 2.5)
            }
        }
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
