import Foundation

/// The onboarding screens, in order. To add a screen: add a case here, a view in Steps/,
/// and a line in `OnboardingFlow.screen(for:)`.
enum OnboardingStep: Int, CaseIterable {
    case who        // welcome: the heart draws in, "Sevgilin, hep yanında." (WelcomeStep)
    case groups     // Sayaçlar. Hedefler. Ligler. — introduced, then chosen one group at a time
    case preview    // the phone: home screen + lock screen with their widgets
    case paywall    // hard paywall (3-day trial), injected by the app
    case about      // names + since when (after the paywall: the investment before sign-up)
    case save       // Sign in with Apple → the corner is created on the server
    case invite     // send the key to the other person

    var next: OnboardingStep? { OnboardingStep(rawValue: rawValue + 1) }
    var previous: OnboardingStep? { OnboardingStep(rawValue: rawValue - 1) }

    /// The small "01 — 02" counter shown on the question screens.
    var counter: (current: Int, total: Int)? {
        switch self {
        default: nil
        }
    }

    var showsBack: Bool {
        switch self {
        case .who, .invite: false
        default: true
        }
    }
}
