import SeniCore
import SeniDesign
import SeniHome
import SeniOnboarding
import SeniPaywall
import SwiftUI

/// Routes between the four phases (see AppModel). Everything else lives in feature targets.
struct RootView: View {
    @Bindable var app: AppModel
    private let draftStore = DraftStore()

    var body: some View {
        ZStack {
            switch app.phase {
            case .launching:
                ZStack { SeniBackground(); Grain() }
                    .transition(.opacity)
            case .onboarding:
                OnboardingFlow(store: draftStore, services: services, startJoinCode: app.pendingJoinCode) { _ in
                    Task { await app.onboardingFinished() }
                }
                .id(app.pendingJoinCode ?? "onboarding")
                .transition(Motion.screen)
            case .locked:
                ZStack {
                    SeniBackground()
                    PaywallView(kind: app.corner.kind, mode: .locked, onUnlocked: { Task { await app.unlocked() } },
                                onSignOut: { Task { await app.corner.signOut() } })
                    Grain()
                }
                .environment(\.neonTint, app.corner.kind.tint)
                .preferredColorScheme(.dark)
                .transition(Motion.screen)
            case .home:
                HomeView(model: app.corner)
                    .transition(Motion.screen)
            }
        }
        // Turkish casing rules everywhere (KİMİNLE, not KIMINLE), even on non-Turkish phones.
        .environment(\.locale, Locale(identifier: "tr_TR"))
        .task { await app.boot() }
    }

    private var services: OnboardingServices {
        OnboardingServices(
            paywall: { kind, onUnlocked, onBack in
                AnyView(PaywallView(kind: kind, mode: .onboarding, onUnlocked: onUnlocked, onBack: onBack))
            },
            isSubscribed: { app.subs.isSubscribed },
            subscriptionExpiry: { app.subs.activeUntil }
        )
    }
}
