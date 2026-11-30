import Foundation

/// The onboarding screens, in order. To add a screen: add a case here, a view in Steps/,
/// and a line in `OnboardingFlow.screen(for:)`.
enum OnboardingStep: Int, CaseIterable {
    case who        // heart draws in, "Bu kalp kimin için?" + word wheel
    case hero       // the line that lands, tailored to the choice
    case trackers   // "Neyi sayalım?"
    case about      // names + since when
    case preview    // "İşte köşeniz."
    case save       // sign up
    case invite     // send the key to the other person

    var next: OnboardingStep? { OnboardingStep(rawValue: rawValue + 1) }
    var previous: OnboardingStep? { OnboardingStep(rawValue: rawValue - 1) }

    /// The small "01 — 02" counter shown on the question screens.
    var counter: (current: Int, total: Int)? {
        switch self {
        case .trackers: (1, 2)
        case .about: (2, 2)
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
