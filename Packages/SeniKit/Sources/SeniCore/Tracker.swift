import Foundation

/// Something the corner counts together ("Birlikte kaç gün", "Tuvalet ligi"…).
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
        /// A goal each member keeps (gym days, study…): they mark the days they did it;
        /// shown as this week's seven days side by side.
        case goal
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

    /// A user-written one: a goal (days marked) or a league (taps counted).
    public static func custom(title: String, in group: TrackerGroup = .leagues) -> Tracker {
        Tracker(id: "custom-" + UUID().uuidString.prefix(8).lowercased(), title: title,
                style: group == .goals ? .goal : .versus, isCustom: true)
    }

    /// Which of the three groups this tracker lives in.
    public var group: TrackerGroup {
        switch style {
        case .daysSince, .daysUntil, .distance, .steps: .numbers
        case .goal: .goals
        case .versus: .leagues
        }
    }
}

/// The four places everything in seni lives (onboarding introduces them one by one).
public enum TrackerGroup: Int, CaseIterable, Codable, Sendable, Identifiable {
    /// "Şu an.": live status (home/out, on the way, asleep, battery). Not trackers: `LiveShare`.
    case now
    /// Days together, days until, distance, steps.
    case numbers
    /// Things each of them keeps up (gym days, study time…), side by side.
    case goals
    /// Friendly scores: who did it more.
    case leagues

    public var id: Int { rawValue }
}

/// The built-in trackers offered during onboarding, per connection kind and group.
/// Order matters: it is the order shown on screen.
public enum TrackerCatalog {
    /// Every built-in suggestion for a kind, group by group.
    public static func suggestions(for kind: ConnectionKind) -> [Tracker] {
        TrackerGroup.allCases.flatMap { suggestions(for: kind, in: $0) }
    }

    public static func suggestions(for kind: ConnectionKind, in group: TrackerGroup) -> [Tracker] {
        switch group {
        case .now:
            []
        case .numbers:
            switch kind {
            case .love:
                [
                    Tracker(id: "together", title: "Birlikte kaç gün", style: .daysSince),
                    Tracker(id: "reunion", title: "Kavuşmaya kaç gün", style: .daysUntil),
                    Tracker(id: "distance", title: "Aranızda kaç km", style: .distance),
                    Tracker(id: "steps", title: "Adım sayısı", style: .steps),
                ]
            }
        case .goals:
            [
                Tracker(id: "gym", title: "Spor günleri", style: .goal),
                Tracker(id: "study", title: "Ders çalışma", style: .goal),
                Tracker(id: "read", title: "Kitap okuma", style: .goal),
                Tracker(id: "early", title: "Erken kalkmak", style: .goal),
            ]
        case .leagues:
            switch kind {
            case .love:
                [
                    Tracker(id: "poop", title: "Tuvalet ligi", style: .versus),
                    Tracker(id: "morning", title: "Günaydını kim önce attı", style: .versus),
                    Tracker(id: "dishes", title: "Bulaşığı kim yıkadı", style: .versus),
                    Tracker(id: "dinner", title: "Ne yesek'te kim karar verdi", style: .versus),
                    Tracker(id: "late", title: "Kim kaç kez geç kaldı", style: .versus),
                    Tracker(id: "coffee", title: "Kahveyi kim ısmarladı", style: .versus),
                ]
            }
        }
    }

    /// Pre-selected on first view so the screen never starts empty: only the "since" counter
    /// (the countdown sits right next to it but waits to be chosen).
    public static func defaultSelection(for kind: ConnectionKind) -> Set<Tracker.ID> {
        Set(suggestions(for: kind).filter { $0.style == .daysSince }.prefix(1).map(\.id))
    }
}
