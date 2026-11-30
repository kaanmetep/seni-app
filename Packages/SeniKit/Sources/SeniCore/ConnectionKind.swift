import Foundation

/// Who the user shares their corner with. Chosen on the first onboarding screen,
/// changeable later in settings.
public enum ConnectionKind: String, Codable, CaseIterable, Sendable {
    /// Partner. Exactly one other person.
    case love
    /// Best friend. Exactly one other person.
    case bff
    /// Friend group. One invite link, up to `maxMembers` people in total.
    case crew

    /// Total people in the corner, including the user.
    public var maxMembers: Int {
        switch self {
        case .love, .bff: 2
        case .crew: 6
        }
    }

    public var isPair: Bool { maxMembers == 2 }
}
