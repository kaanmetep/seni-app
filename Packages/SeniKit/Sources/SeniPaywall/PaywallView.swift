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
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    ThreadMark(kind.figure, delay: 0.15, duration: 1.6, width: 3.4)
                        .frame(height: 104)
                        .padding(.horizontal, -28)
                        .rise(0)
                    Text(title)
                        .displayStyle(44)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 6)
                        .rise(1)
                    Text(subtitle)
                        .font(Typography.body)
                        .foregroundStyle(Palette.mute)
                        .padding(.top, 10)
                        .rise(2)
                    if subs.isTrialEligible {
                        TrialThread()
                            .padding(.top, 28)
                            .rise(3)
                    } else {
                        perks
                            .padding(.top, 28)
                            .rise(3)
                    }
                    plans
                        .padding(.top, 26)
                        .rise(4)
                }
                .padding(.bottom, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
            footer
                .rise(5)
        }
        .padding(.horizontal, 28)
        .task { await subs.loadProducts() }
        .onChange(of: subs.isSubscribed) { _, now in if now { onUnlocked() } }
    }

    // MARK: Copy

    private var title: LocalizedStringKey {
        switch mode {
        case .onboarding: "Köşeniz\nhazır."
        case .locked: "Köşeniz sizi\nbekliyor."
        }
    }

    private var subtitle: LocalizedStringKey {
        switch kind {
        case .love: "Tek abonelik, ikinizi de kapsar."
        case .bff: "Tek abonelik, ikinizi de kapsar."
        case .crew: "Tek abonelik, bütün grubu kapsar."
        }
    }

    // MARK: Pieces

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

    /// For people who already used their trial: what they get, as a quiet list.
    private var perks: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(["Canlı durum ve widget'lar", "Otomatik evde / yolda / uyuyor", "Sınırsız sayaç ve özledim dokunuşu"], id: \.self) { line in
                HStack(spacing: 12) {
                    Circle().fill(tint.mark.color).frame(width: 5, height: 5)
                        .shadow(color: tint.glow.color, radius: 4)
                    Text(LocalizedStringKey(line)).font(Typography.body).foregroundStyle(Palette.ink.opacity(0.9))
                }
            }
        }
    }

    private var plans: some View {
        VStack(spacing: 0) {
            planRow(.yearly)
            planRow(.monthly)
            Hairline()
        }
    }

    private func planRow(_ option: Subscriptions.Plan) -> some View {
        let isOn = plan == option
        return Button {
            withAnimation(Motion.ease(0.4)) { plan = option }
        } label: {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(option == .yearly ? "Yıllık" : "Aylık")
                            .font(Typography.serif(24))
                            .tracking(-0.3)
                            .foregroundStyle(Palette.ink)
                        if option == .yearly, let saving = subs.yearlySavingPercent(), saving > 0 {
                            Text(verbatim: "%\(saving) daha az")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(tint.mark.color)
                                .shadow(color: tint.glow.color.opacity(0.6), radius: 5)
                        }
                    }
                    Text(verbatim: detail(option))
                        .font(.system(size: 13))
                        .foregroundStyle(Palette.mute)
                }
                Spacer()
                SelectionDot(isOn: isOn)
            }
            .padding(.vertical, 16)
            .opacity(isOn ? 1 : 0.45)
            .overlay(alignment: .top) { Hairline() }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func detail(_ option: Subscriptions.Plan) -> String {
        let price = subs.price(option) ?? "–"
        switch option {
        case .yearly:
            if let perMonth = subs.yearlyPerMonth() { return String(localized: "\(price) / yıl · ayda \(perMonth)") }
            return String(localized: "\(price) / yıl")
        case .monthly:
            return String(localized: "\(price) / ay")
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let error = subs.lastError {
                Text(verbatim: error).font(Typography.small).foregroundStyle(Palette.ink.opacity(0.85))
            }
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: disclosure)
                        .font(.system(size: 11))
                        .foregroundStyle(Palette.mute.opacity(0.85))
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 14)
                GoButton(subs.isTrialEligible ? "3 gün ücretsiz" : "Devam et", isEnabled: !subs.isLoading && subs.products[plan] != nil) {
                    Task { await buy() }
                }
                .overlay(alignment: .trailing) {
                    if subs.isLoading {
                        ProgressView().tint(Palette.background).frame(width: 62)
                    }
                }
            }
            HStack(spacing: 14) {
                Button("Geri yükle") { Task { await subs.restore() } }
                Text(verbatim: "·").foregroundStyle(Palette.faint)
                Link("Koşullar", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                Text(verbatim: "·").foregroundStyle(Palette.faint)
                Link("Gizlilik", destination: URL(string: "https://getseni.app/privacy")!)
                if mode == .locked, let onSignOut {
                    Spacer()
                    Button("Çıkış yap", action: onSignOut)
                }
            }
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(Palette.mute)
            .tint(Palette.mute)
            .buttonStyle(.plain)
        }
        .padding(.bottom, 12)
        .padding(.top, 8)
    }

    private var disclosure: String {
        let price = subs.price(plan) ?? ""
        let period = plan == .yearly ? String(localized: "yıllık") : String(localized: "aylık")
        if subs.isTrialEligible {
            return String(localized: "3 gün ücretsiz, sonra \(period) \(price). Otomatik yenilenir; App Store ayarlarından istediğin an iptal edebilirsin.")
        }
        return String(localized: "\(period.capitalized(with: Locale(identifier: "tr_TR"))) \(price). Otomatik yenilenir; istediğin an iptal edebilirsin.")
    }

    private func buy() async {
        let wasTrial = subs.isTrialEligible
        let outcome = await subs.purchase(plan)
        guard outcome == .purchased else { return }
        if wasTrial { await TrialReminder.schedule() }
        onUnlocked()
    }
}

/// Today → day 2 → day 3, on a thin thread of light: exactly what the trial means.
private struct TrialThread: View {
    @Environment(\.neonTint) private var tint

    private let rows: [(LocalizedStringKey, LocalizedStringKey)] = [
        ("Bugün", "Her şey açılır: widget'lar, otomatik durum, sayaçlar."),
        ("2. gün", "Deneme bitmeden sana haber veririz."),
        ("3. gün", "Abonelik başlar. Öncesinde tek dokunuşla iptal edebilirsin."),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    Circle()
                        .fill(index == 0 ? tint.mark.color : Palette.ink.opacity(0.35))
                        .frame(width: 7, height: 7)
                        .shadow(color: index == 0 ? tint.glow.color : .clear, radius: 5)
                        .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(row.0)
                            .font(Typography.serif(17))
                            .foregroundStyle(Palette.ink)
                        Text(row.1)
                            .font(.system(size: 13.5))
                            .foregroundStyle(Palette.mute)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .background(alignment: .leading) {
            // the thread joining the three days
            LinearGradient(colors: [tint.glow.color.opacity(0.7), Palette.ink.opacity(0.12)], startPoint: .top, endPoint: .bottom)
                .frame(width: 1)
                .padding(.leading, 3)
                .padding(.vertical, 10)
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
