import Foundation
import SeniCore

/// Everything the app and the widgets show about the corner, as returned by the
/// `corner_snapshot()` RPC. Cached in the App Group so widgets render without the network.
public struct CornerSnapshot: Codable, Equatable, Sendable {
    public struct Status: Codable, Equatable, Sendable {
        public var state: String
        public var source: String
        public var since: Date
        public var updatedAt: Date
        public var battery: Double?
        public var charging: Bool?
        public var nextAlarm: Date?
        public var steps: Int?

        public init(state: String, source: String, since: Date, updatedAt: Date, battery: Double? = nil,
                    charging: Bool? = nil, nextAlarm: Date? = nil, steps: Int? = nil) {
            self.state = state; self.source = source; self.since = since; self.updatedAt = updatedAt
            self.battery = battery; self.charging = charging; self.nextAlarm = nextAlarm; self.steps = steps
        }

        public var presence: PresenceState? { PresenceState(rawValue: state) }
        public var isAuto: Bool { source == "auto" }
    }

    public struct Member: Codable, Equatable, Identifiable, Sendable {
        public var id: UUID
        public var name: String
        public var joinedAt: Date
        public var status: Status?
        /// Distance from me in km (nil for me, or when either side shares no location).
        public var km: Double?

        public init(id: UUID, name: String, joinedAt: Date, status: Status? = nil, km: Double? = nil) {
            self.id = id; self.name = name; self.joinedAt = joinedAt; self.status = status; self.km = km
        }
    }

    public struct TrackerState: Codable, Equatable, Identifiable, Sendable {
        public var id: String
        public var title: String
        public var style: Tracker.Style
        public var isCustom: Bool
        /// user id (lowercased uuid string) → count
        public var counts: [String: Int]

        public init(id: String, title: String, style: Tracker.Style, isCustom: Bool = false, counts: [String: Int] = [:]) {
            self.id = id; self.title = title; self.style = style; self.isCustom = isCustom; self.counts = counts
        }

        public func count(for member: UUID) -> Int { counts[member.uuidString.lowercased()] ?? 0 }
        public var tracker: Tracker { Tracker(id: id, title: title, style: style, isCustom: isCustom) }
    }

    public struct Nudge: Codable, Equatable, Sendable {
        public var from: UUID
        public var kind: String
        public var at: Date

        public init(from: UUID, kind: String, at: Date) {
            self.from = from; self.kind = kind; self.at = at
        }
    }

    public var id: UUID
    public var kind: ConnectionKind
    public var name: String?
    public var since: Date
    public var reunion: Date?
    public var inviteCode: String
    public var createdBy: UUID
    public var premiumUntil: Date?
    public var me: UUID
    /// Server time of the snapshot (for "x dk önce" without trusting the device clock alone).
    public var now: Date
    public var members: [Member]
    public var trackers: [TrackerState]
    public var lastNudge: Nudge?

    public init(id: UUID, kind: ConnectionKind, name: String?, since: Date, reunion: Date?, inviteCode: String,
                createdBy: UUID, premiumUntil: Date?, me: UUID, now: Date, members: [Member],
                trackers: [TrackerState], lastNudge: Nudge?) {
        self.id = id; self.kind = kind; self.name = name; self.since = since; self.reunion = reunion
        self.inviteCode = inviteCode; self.createdBy = createdBy; self.premiumUntil = premiumUntil; self.me = me
        self.now = now; self.members = members; self.trackers = trackers; self.lastNudge = lastNudge
    }

    // MARK: Derived

    public var myself: Member? { members.first { $0.id == me } }
    public var others: [Member] { members.filter { $0.id != me } }
    /// The partner / best friend (first other member); nil until someone joins.
    public var partner: Member? { others.first }
    public var capacity: Int { kind == .crew ? 6 : 2 }
    public var isWaitingForOthers: Bool { others.isEmpty }
    public var isFull: Bool { members.count >= capacity }

    public func isPremium(at date: Date = Date()) -> Bool {
        guard let premiumUntil else { return false }
        return premiumUntil > date
    }

    public var daysTogether: Int { DayCount.days(from: since) }

    public var daysUntilReunion: Int? {
        guard let reunion else { return nil }
        let cal = Calendar(identifier: .gregorian)
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: reunion)).day ?? 0
        return max(days, 0)
    }

    public func member(_ id: UUID) -> Member? { members.first { $0.id == id } }
}

// MARK: - Decoding

public extension CornerSnapshot {
    /// The JSON coming from Postgres mixes `date` ("2025-01-01") and `timestamptz`
    /// ("2026-11-30T07:12:45.123456+00:00") values.
    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { d in
            let raw = try d.singleValueContainer().decode(String.self)
            if let date = parseDate(raw) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: d.codingPath, debugDescription: "bad date \(raw)"))
        }
        return decoder
    }

    static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    static func parseDate(_ raw: String) -> Date? {
        if raw.count == 10 {
            let f = DateFormatter()
            f.calendar = Calendar(identifier: .gregorian)
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = TimeZone.current
            f.dateFormat = "yyyy-MM-dd"
            return f.date(from: raw)
        }
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = withFraction.date(from: raw) { return d }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: raw)
    }

    /// "2025-01-01" for date-only RPC arguments, in the device's calendar day.
    static func dayString(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone.current
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
}
