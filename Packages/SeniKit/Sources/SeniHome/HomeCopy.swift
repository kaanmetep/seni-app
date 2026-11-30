#if os(iOS)
import Foundation
import SeniCloud
import SeniCore
import SeniDesign

/// Every kind- and name-dependent sentence on the home screen.
enum HomeCopy {
    static func title(_ s: CornerSnapshot) -> String {
        if s.kind == .crew { return s.name?.isEmpty == false ? s.name! : String(localized: "Grubumuz") }
        let me = first(s.myself?.name ?? "")
        if let other = s.partner?.name { return "\(me) & \(first(other))" }
        if let waiting = DraftStore().load()?.otherName.trimmingCharacters(in: .whitespacesAndNewlines), !waiting.isEmpty {
            return "\(me) & \(first(waiting))"
        }
        return me
    }

    /// "Muhammed Emirhan" → "Muhammed" (the header stays one calm line).
    static func first(_ name: String) -> String {
        name.split(separator: " ").first.map(String.init) ?? name
    }

    /// The caption on the days tile.
    static func daysCaption(_ kind: ConnectionKind) -> String {
        switch kind {
        case .love: String(localized: "Birlikte")
        case .bff: String(localized: "Arkadaşlık")
        case .crew: String(localized: "Bir arada")
        }
    }

    /// Under the big day count: "14 Ekim 2025'ten beri", or "3 yıl 85 gün" once it's past a year.
    static func daysDetail(_ s: CornerSnapshot) -> String {
        let n = s.daysTogether
        if n == 0 { return String(localized: "bugün başladı") }
        if n >= 365 {
            let years = n / 365, days = n % 365
            return days == 0 ? String(localized: "tam \(years) yıl") : String(localized: "\(years) yıl \(days) gün")
        }
        return String(localized: "\(s.since.formatted(.dateTime.day().month(.wide).year())) itibarıyla")
    }

    static func countdownCaption(_ kind: ConnectionKind) -> String {
        kind == .love ? String(localized: "Kavuşmaya") : String(localized: "Buluşmaya")
    }

    /// What the heart does, as a verb on its tile.
    static func heartVerb(_ kind: ConnectionKind) -> String {
        switch kind {
        case .love: String(localized: "Özledim")
        case .bff: String(localized: "Dürt")
        case .crew: String(localized: "Herkesi çağır")
        }
    }

    static func heartHint(_ kind: ConnectionKind) -> String {
        switch kind {
        case .love, .bff: String(localized: "basılı tut: kalp atışı")
        case .crew: String(localized: "dokun, herkese gitsin")
        }
    }

    static func heartSent(_ kind: ConnectionKind, heartbeat: Bool) -> String {
        if heartbeat { return String(localized: "kalbin gitti") }
        switch kind {
        case .love: return String(localized: "özlediğini biliyor")
        case .bff: return String(localized: "dürtüldü")
        case .crew: return String(localized: "herkes çağrıldı")
        }
    }

    /// "Ece seni özledi" (the time goes on its own line).
    static func nudgeLine(_ n: CornerSnapshot.Nudge, from name: String) -> String {
        switch n.kind {
        case "miss": String(localized: "\(name) seni özledi")
        case "poke": String(localized: "\(name) seni dürttü")
        case "beat": String(localized: "\(name) kalp atışını gönderdi")
        default: String(localized: "\(name) herkesi çağırdı")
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
        guard let s = m.status else { return String(localized: "Durumunu paylaşınca burada görünür.") }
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
        let key = InviteCode.display(s.inviteCode)
        if s.kind == .crew {
            let group = s.name?.isEmpty == false ? s.name! : String(localized: "Grubumuz")
            return String(localized: "seni'de \(group) seni bekliyor. Uygulamayı indir, \"Davet kodum var\"a dokun ve şu anahtarı yaz: \(key)")
        }
        return String(localized: "seni'de seni bekliyorum. Uygulamayı indir, \"Davet kodum var\"a dokun ve şu anahtarı yaz: \(key)")
    }

    static func inviteURL(_ s: CornerSnapshot) -> URL { URL(string: "https://getseni.app/j/\(s.inviteCode)")! }

    static func steps(_ n: Int) -> String { n.formatted(.number.grouping(.automatic).locale(Locale(identifier: "tr_TR"))) }

    static func km(_ km: Double) -> String {
        km < 10 ? km.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "tr_TR"))) : "\(Int(km.rounded()))"
    }

    /// "Pazartesi, 30 Kasım" under the names.
    static func today(_ date: Date = Date()) -> String {
        date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "tr_TR")))
    }

    /// "Yolda" etc. with the waiting-for-a-first-status fallback.
    static func statusTitle(_ m: CornerSnapshot.Member?) -> String {
        guard let state = m?.status?.state else { return String(localized: "Henüz yok") }
        return StatusLook.title(state)
    }
}
#endif
