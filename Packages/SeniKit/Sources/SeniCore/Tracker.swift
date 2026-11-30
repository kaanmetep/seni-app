import Foundation

/// Something the corner counts together ("Birlikte kaç gün", "Kim daha çok özledi"…).
public struct Tracker: Identifiable, Codable, Hashable, Sendable {
    public enum Style: String, Codable, Sendable {
        /// Days since a date (together counter).
        case daysSince
        /// Days until a date (next meeting).
        case daysUntil
        /// Each member taps +1; the widget shows who leads.
        case versus
        /// Live distance between the two of them (needs location).
        case distance
        /// Today's steps, side by side (needs Motion/Health).
        case steps
    }

    public let id: String
    public var title: String
    public var style: Style
    /// User-written tracker ("Kendin yaz").
    public var isCustom: Bool

    public init(id: String, title: String, style: Style, isCustom: Bool = false) {
        self.id = id
        self.title = title
        self.style = style
        self.isCustom = isCustom
    }

    public static func custom(title: String) -> Tracker {
        Tracker(id: "custom-" + UUID().uuidString.prefix(8).lowercased(), title: title, style: .versus, isCustom: true)
    }
}

/// The built-in trackers offered during onboarding, per connection kind.
/// Order matters: it is the order shown on screen.
public enum TrackerCatalog {
    public static func suggestions(for kind: ConnectionKind) -> [Tracker] {
        switch kind {
        case .love:
            [
                Tracker(id: "together", title: "Birlikte kaç gün", style: .daysSince),
                Tracker(id: "reunion", title: "Kavuşmaya kaç gün", style: .daysUntil),
                Tracker(id: "poop", title: "Tuvalet ligi", style: .versus),
                Tracker(id: "distance", title: "Aranızda kaç km", style: .distance),
                Tracker(id: "steps", title: "Adım sayısı", style: .steps),
            ]
        case .bff:
            [
                Tracker(id: "friends-since", title: "Kaç yıllık arkadaşız", style: .daysSince),
                Tracker(id: "meetup", title: "Buluşmaya kaç gün", style: .daysUntil),
                Tracker(id: "poop", title: "Tuvalet ligi", style: .versus),
                Tracker(id: "late", title: "Kim kaç kez geç kaldı", style: .versus),
                Tracker(id: "coffee", title: "Kahve", style: .versus),
                Tracker(id: "voice", title: "Sesli mesaj", style: .versus),
            ]
        case .crew:
            [
                Tracker(id: "crew-since", title: "Grup kaç yıllık", style: .daysSince),
                Tracker(id: "meetup", title: "Buluşmaya kaç gün", style: .daysUntil),
                Tracker(id: "late", title: "Kim hep geç kalıyor", style: .versus),
                Tracker(id: "bill", title: "Hesabı kim ödedi", style: .versus),
                Tracker(id: "poop", title: "Tuvalet ligi", style: .versus),
                Tracker(id: "coffee", title: "Kahve", style: .versus),
            ]
        }
    }

    /// Pre-selected on first view so the screen never starts empty: only the "since" counter
    /// (the countdown sits right next to it but waits to be chosen).
    public static func defaultSelection(for kind: ConnectionKind) -> Set<Tracker.ID> {
        Set(suggestions(for: kind).filter { $0.style == .daysSince }.prefix(1).map(\.id))
    }
}
