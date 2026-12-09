import Foundation

/// Everything the user fills in during onboarding, before they have an account.
/// Persisted locally so a closed app resumes where it left off; uploaded on sign-up.
public struct OnboardingDraft: Codable, Equatable, Sendable {
    public var kind: ConnectionKind
    public var trackerIDs: Set<Tracker.ID>
    public var customTrackers: [Tracker]
    public var myName: String
    public var otherName: String
    public var since: Date
    public var inviteCode: String
    public var isFinished: Bool
    /// "Şu an." choices; nil = never touched (only "Konum" on). Optional so older drafts still decode.
    public var liveShares: Set<LiveShare>?

    public var chosenLive: Set<LiveShare> {
        get { liveShares ?? [.place] }
        set { liveShares = newValue }
    }

    public init(
        kind: ConnectionKind = .love,
        trackerIDs: Set<Tracker.ID>? = nil,
        customTrackers: [Tracker] = [],
        myName: String = "",
        otherName: String = "",
        since: Date = Calendar.current.date(byAdding: .year, value: -1, to: .now) ?? .now,
        inviteCode: String = InviteCode.make(),
        isFinished: Bool = false
    ) {
        self.kind = kind
        self.trackerIDs = trackerIDs ?? TrackerCatalog.defaultSelection(for: kind)
        self.customTrackers = customTrackers
        self.myName = myName
        self.otherName = otherName
        self.since = since
        self.inviteCode = inviteCode
        self.isFinished = isFinished
    }

    /// The trackers in the order they appear on screen.
    public var selectedTrackers: [Tracker] {
        (TrackerCatalog.suggestions(for: kind) + customTrackers).filter { trackerIDs.contains($0.id) }
    }
}

/// Short, unambiguous invite keys ("4F2Q K8MX", 8 like the server's). No 0/O, 1/I/L.
public enum InviteCode {
    static let alphabet = Array("23456789ABCDEFGHJKMNPQRSTUVWXYZ")

    public static func make(length: Int = 8) -> String {
        String((0..<length).map { _ in alphabet.randomElement()! })
    }

    /// "4F2QK8" → "4F2Q K8"
    public static func display(_ code: String) -> String {
        guard code.count > 4 else { return code }
        let i = code.index(code.startIndex, offsetBy: 4)
        return code[..<i] + " " + code[i...]
    }
}
