#if os(iOS)
import Foundation
import SeniCloud
import SeniCore

/// Every kind- and name-dependent sentence on the home screen.
enum HomeCopy {
    static func title(_ s: CornerSnapshot) -> String {
        if s.kind == .crew { return s.name?.isEmpty == false ? s.name! : String(localized: "Grubumuz") }
        let me = s.myself?.name ?? ""
        guard let other = s.partner?.name else { return me }
        return "\(me) & \(other)"
    }

    static func daysLine(_ s: CornerSnapshot) -> String {
        let n = s.daysTogether
        switch s.kind {
        case .love: return String(localized: "\(n) gündür birlikte.")
        case .bff: return String(localized: "\(n) gündür arkadaş.")
        case .crew: return String(localized: "\(n) gündür bir arada.")
        }
    }

    static func heartHint(_ kind: ConnectionKind) -> String {
        switch kind {
        case .love: String(localized: "Dokun, özlediğini bilsin. Basılı tut, kalbin atsın.")
        case .bff: String(localized: "Dokun, dürt. Basılı tut, kalbin atsın.")
        case .crew: String(localized: "Dokun, herkesi çağır.")
        }
    }

    static func lastNudge(_ n: CornerSnapshot.Nudge, from name: String, now: Date) -> String {
        let when = ago(n.at, now: now)
        switch n.kind {
        case "miss": return String(localized: "\(name) seni özledi · \(when)")
        case "poke": return String(localized: "\(name) seni dürttü · \(when)")
        case "beat": return String(localized: "\(name) kalp atışını gönderdi · \(when)")
        default: return String(localized: "\(name) herkesi çağırdı · \(when)")
        }
    }

    /// "12 dk'dır yolda · otomatik · pil %42 · 348 km"
    static func statusMeta(_ m: CornerSnapshot.Member, now: Date) -> String {
        guard let s = m.status else { return String(localized: "Henüz bir durum yok") }
        var parts = [String(localized: "\(duration(since: s.since, now: now))")]
        if let alarm = s.nextAlarm, alarm > now, s.state == "sleeping" {
            let mins = Int(alarm.timeIntervalSince(now) / 60)
            parts.append(mins < 60 ? String(localized: "alarmına \(mins) dk var") : String(localized: "alarmı \(alarm.formatted(date: .omitted, time: .shortened))"))
        }
        if let battery = s.battery, battery < 0.2 { parts.append(String(localized: "pili %\(Int(battery * 100))")) }
        if let km = m.km { parts.append(distance(km)) }
        return parts.joined(separator: " · ")
    }

    static func distance(_ km: Double) -> String {
        if km < 0.3 { return String(localized: "yanında") }
        if km < 10 { return String(localized: "\(km.formatted(.number.precision(.fractionLength(1)))) km uzakta") }
        return String(localized: "\(Int(km.rounded())) km uzakta")
    }

    /// "şimdi", "5 dk'dır", "2 sa'dir", "dünden beri"
    static func duration(since: Date, now: Date) -> String {
        let mins = max(Int(now.timeIntervalSince(since) / 60), 0)
        if mins < 1 { return String(localized: "az önce") }
        if mins < 60 { return String(localized: "\(mins) dk'dır") }
        let hours = mins / 60
        if hours < 24 { return String(localized: "\(hours) saattir") }
        return String(localized: "\(hours / 24) gündür")
    }

    static func ago(_ date: Date?, now: Date) -> String {
        guard let date else { return "" }
        let mins = max(Int(now.timeIntervalSince(date) / 60), 0)
        if mins < 1 { return String(localized: "şimdi") }
        if mins < 60 { return String(localized: "\(mins) dk önce") }
        let hours = mins / 60
        if hours < 24 { return String(localized: "\(hours) sa önce") }
        return String(localized: "\(hours / 24) gün önce")
    }

    /// "Arda'yı bekliyoruz." with the name typed during onboarding (kept on this phone only).
    static func waitingTitle(_ s: CornerSnapshot) -> String {
        if s.kind == .crew { return String(localized: "Grubunu bekliyoruz.") }
        if let other = DraftStore().load()?.otherName.trimmingCharacters(in: .whitespacesAndNewlines), !other.isEmpty {
            return TurkishSuffix.accusative(other) + " " + String(localized: "bekliyoruz.")
        }
        return String(localized: "Onu bekliyoruz.")
    }

    static func shareMessage(_ s: CornerSnapshot) -> String {
        String(localized: "seni'de bize bir köşe açtım. Uygulamayı indir, \"Davetim var\"a dokun ve şu anahtarı yaz: \(InviteCode.display(s.inviteCode))")
    }

    static func inviteURL(_ s: CornerSnapshot) -> URL { URL(string: "https://getseni.app/j/\(s.inviteCode)")! }

    static func steps(_ n: Int) -> String { n.formatted(.number.grouping(.automatic)) }
}
#endif
