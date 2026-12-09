import Foundation

/// Who the user shares their corner with.
///
/// v1 is couples only (Kaan, 2026-12-08). The best-friend (`bff`, 2 people) and friend-group
/// (`crew`, up to 6) modes were built and then taken out of the app for v1; they may come back.
/// What to restore when they do:
///  - here: `case bff` / `case crew`, `maxMembers` 2 / 6, `isPair`;
///  - SeniDesign/KindStyle.swift: figure `.rings` (bff) / `.loops` (crew), tint `.mint` / `.amber`.
///    Those drawings and tints are still in SeniDesign/Neon.swift, unchanged, on purpose;
///  - the first onboarding screen offered "Sevgilimle. / Arkadaşımla. / Arkadaş grubumla." and the
///    mark rewrote itself as heart / rings / loops (git history before 2026-12-08: WhoVariants.swift);
///  - the server still accepts 'bff' and 'crew' (supabase/migrations/0001_init.sql, capacity 6 for crew).
public enum ConnectionKind: String, Codable, CaseIterable, Sendable {
    /// Partner. Exactly one other person.
    case love

    /// Total people in the corner, including the user.
    public var maxMembers: Int { 2 }
}
