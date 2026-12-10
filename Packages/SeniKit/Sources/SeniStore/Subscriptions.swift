import Foundation
import Observation
import StoreKit

/// Seni Premium: one subscription group, monthly and yearly, both with a 3-day free trial
/// (introductory offer). Hard paywall: nothing works without an active subscription, but a
/// subscription of any member covers the whole corner (the app writes its expiry to the corner).
@MainActor
@Observable
public final class Subscriptions {
    public static let shared = Subscriptions()

    public enum Plan: String, CaseIterable, Sendable {
        case yearly = "app.getseni.ios.premium.yearly"
        case monthly = "app.getseni.ios.premium.monthly"
    }

    public private(set) var products: [Plan: Product] = [:]
    /// Expiry of this Apple ID's active Seni subscription (nil = none).
    public private(set) var activeUntil: Date?
    public private(set) var activePlan: Plan?
    /// Whether this Apple ID can still get the free trial.
    public private(set) var isTrialEligible = true
    public private(set) var isLoading = false
    public private(set) var lastError: String?

    /// Called whenever `activeUntil` moves forward (the app pushes it to the corner).
    @ObservationIgnored public var onRenewal: ((Date) -> Void)?
    @ObservationIgnored private var updates: Task<Void, Never>?

    public init() {}

    public var isSubscribed: Bool { (activeUntil ?? .distantPast) > Date() }

    /// Call once at launch.
    public func start() {
        guard updates == nil else { return }
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let t) = result { await t.finish() }
                await self?.refreshEntitlement()
            }
        }
        Task {
            await loadProducts()
            await refreshEntitlement()
        }
    }

    public func loadProducts() async {
        guard products.isEmpty else { return }
        do {
            let list = try await Product.products(for: Plan.allCases.map(\.rawValue))
            var map: [Plan: Product] = [:]
            for p in list { if let plan = Plan(rawValue: p.id) { map[plan] = p } }
            products = map
            if let any = list.first, let sub = any.subscription {
                isTrialEligible = await sub.isEligibleForIntroOffer
            }
        } catch {
            lastError = "Planlar yüklenemedi. İnternet bağlantını kontrol et."
        }
    }

    public func refreshEntitlement() async {
        #if DEBUG
        // a dev phone back to "never subscribed": `-seniResetPremium` forgets a fake purchase
        // and revokes nothing else (Xcode StoreKit-testing purchases go with the app's deletion)
        if ProcessInfo.processInfo.arguments.contains("-seniResetPremium") {
            UserDefaults.standard.removeObject(forKey: Self.debugFakeKey)
        }
        // simulator E2E without StoreKit: `-seniFakePremium`
        if ProcessInfo.processInfo.arguments.contains("-seniFakePremium") {
            activeUntil = Date().addingTimeInterval(3 * 86400)
            activePlan = .yearly
            return
        }
        // a dev build "bought" without App Store products (see purchase): keep it across launches
        if let until = UserDefaults.standard.object(forKey: Self.debugFakeKey) as? Date, until > Date() {
            let previous = activeUntil
            activeUntil = until
            activePlan = .yearly
            if until > (previous ?? .distantPast) { onRenewal?(until) }
            return
        }
        #endif
        var best: (Date, Plan)?
        for await result in Transaction.currentEntitlements {
            guard case .verified(let t) = result, let plan = Plan(rawValue: t.productID),
                  t.revocationDate == nil, let exp = t.expirationDate else { continue }
            if best == nil || exp > best!.0 { best = (exp, plan) }
        }
        let previous = activeUntil
        activeUntil = best?.0
        activePlan = best?.1
        #if DEBUG
        print("seni.subs: active until \(String(describing: best?.0)), plan \(String(describing: best?.1))")
        #endif
        if let until = best?.0, until > (previous ?? .distantPast) { onRenewal?(until) }
    }

    public enum PurchaseOutcome: Sendable { case purchased, cancelled, pending, failed }

    #if DEBUG
    private static let debugFakeKey = "seni.debug.fakePremiumUntil"
    #endif

    public func purchase(_ plan: Plan) async -> PurchaseOutcome {
        #if DEBUG
        // Dev builds installed outside Xcode have no StoreKit products (they don't exist in App Store
        // Connect yet): act as if the trial started, so the rest of the app can be used. Never in Release.
        if products[plan] == nil {
            UserDefaults.standard.set(Date().addingTimeInterval(3 * 86400), forKey: Self.debugFakeKey)
            lastError = nil
            await refreshEntitlement()
            return .purchased
        }
        #endif
        guard let product = products[plan] else {
            lastError = "Plan şu an yüklenemedi. Birazdan tekrar dene."
            return .failed
        }
        isLoading = true
        defer { isLoading = false }
        lastError = nil
        do {
            switch try await product.purchase() {
            case .success(let verification):
                guard case .verified(let t) = verification else {
                    lastError = "Satın alma doğrulanamadı."
                    return .failed
                }
                await t.finish()
                await refreshEntitlement()
                return .purchased
            case .userCancelled: return .cancelled
            case .pending: return .pending
            @unknown default: return .failed
            }
        } catch {
            lastError = "Satın alma tamamlanamadı. Tekrar dener misin?"
            return .failed
        }
    }

    /// "Satın alımları geri yükle".
    public func restore() async {
        isLoading = true
        defer { isLoading = false }
        try? await AppStore.sync()
        await refreshEntitlement()
        if !isSubscribed { lastError = "Bu Apple kimliğinde aktif bir seni aboneliği bulamadık." }
    }

    // MARK: Display helpers

    /// The real localized price, or the list price while products are still loading.
    public func price(_ plan: Plan) -> String? {
        products[plan]?.displayPrice ?? (plan == .yearly ? "$29.99" : "$4.99")
    }

    /// Yearly price per month, e.g. "₺104,99/ay" style: shown under the yearly plan.
    public func yearlyPerMonth() -> String? {
        guard let p = products[.yearly] else { return "$2.50" } // matches the fallback prices
        let monthly = p.price / 12
        return monthly.formatted(p.priceFormatStyle)
    }

    /// "%50 tasarruf" from the real prices.
    public func yearlySavingPercent() -> Int? {
        guard let y = products[.yearly]?.price, let m = products[.monthly]?.price, m > 0 else { return 50 } // $29.99 vs 12 × $4.99
        let full = m * 12
        let saving = (full - y) / full * 100
        return Int(NSDecimalNumber(decimal: saving).doubleValue.rounded())
    }
}
