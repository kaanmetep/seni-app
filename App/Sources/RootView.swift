import SeniCore
import SeniDesign
import SeniOnboarding
import SwiftUI

/// Decides what the app shows: onboarding until it is finished, then the corner.
/// New top-level areas (home, settings, paywall) are routed from here.
struct RootView: View {
    private let store = DraftStore()
    @State private var draft: OnboardingDraft?

    var body: some View {
        ZStack {
            if let draft, draft.isFinished {
                CornerPlaceholder(draft: draft) {
                    store.reset()
                    withAnimation(Motion.ease(0.6)) { self.draft = nil }
                }
                .transition(Motion.screen)
            } else {
                OnboardingFlow(store: store) { finished in
                    withAnimation(Motion.ease(0.6)) { draft = finished }
                }
                .transition(Motion.screen)
            }
        }
        .onAppear { draft = store.load() }
        // Turkish casing rules everywhere (KİMİNLE, not KIMINLE), even on non-Turkish phones,
        // until the English localization ships.
        .environment(\.locale, Locale(identifier: "tr_TR"))
    }
}

/// Stand-in for the home screen until it is built. Lets us restart onboarding while testing.
private struct CornerPlaceholder: View {
    let draft: OnboardingDraft
    let onRestart: () -> Void
    @State private var showsPresenceDebug = false

    var body: some View {
        ZStack {
            SeniBackground()
            VStack(alignment: .leading, spacing: 0) {
                Spacer()
                Text("Köşen\nhazır.")
                    .displayStyle()
                    .rise(0)
                Text(verbatim: draft.selectedTrackers.map(\.title).joined(separator: " · "))
                    .font(Typography.body)
                    .foregroundStyle(Palette.mute)
                    .padding(.top, 16)
                    .rise(1)
                Spacer()
                HStack {
                    TextAction("Baştan başla", action: onRestart)
                    #if DEBUG
                    Spacer()
                    TextAction("Durum testi") { showsPresenceDebug = true }
                    #endif
                }
                .padding(.bottom, 24)
                .rise(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 28)
            Grain()
        }
        .preferredColorScheme(.dark)
        #if DEBUG
        .sheet(isPresented: $showsPresenceDebug) { PresenceDebugView() }
        #endif
    }
}
