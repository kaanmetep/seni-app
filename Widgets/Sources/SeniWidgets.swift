import AppIntents
import SeniCloud
import SeniCore
import SeniDesign
import SwiftUI
import WidgetKit

@main
struct SeniWidgets: WidgetBundle {
    init() { Typography.registerFonts() }

    var body: some Widget {
        StatusWidget()
        DaysWidget()
        CountdownWidget()
        ScoreWidget()
        DistanceWidget()
    }
}

// MARK: - Timeline

struct CornerEntry: TimelineEntry {
    let date: Date
    let snapshot: CornerSnapshot?
}

/// Reads the snapshot the app cached, then tries a fresh one from the server (the widget shares
/// the app's session through the keychain group). Refreshes every 15 minutes; pushes and app
/// actions reload it sooner.
struct CornerProvider: TimelineProvider {
    func placeholder(in context: Context) -> CornerEntry { CornerEntry(date: Date(), snapshot: .sample) }

    func getSnapshot(in context: Context, completion: @escaping (CornerEntry) -> Void) {
        completion(CornerEntry(date: Date(), snapshot: context.isPreview ? (SnapshotCache.load() ?? .sample) : SnapshotCache.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CornerEntry>) -> Void) {
        Task {
            let fresh = try? await SeniCloud.shared.snapshot()
            let snap = fresh ?? SnapshotCache.load()
            let now = Date()
            // a few entries so "12 dk'dır" keeps counting between refreshes
            let entries = (0..<4).map { CornerEntry(date: now.addingTimeInterval(Double($0) * 300), snapshot: snap) }
            completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(15 * 60))))
        }
    }
}

// MARK: - Intent

/// The heart on the medium widget: sends "özledim" / "dürt" / "herkesi çağır" without opening the app.
struct SendNudgeIntent: AppIntent {
    static let title: LocalizedStringResource = "Özledim gönder"
    static let description = IntentDescription("Sevdiklerine tek dokunuşla haber verir.")

    func perform() async throws -> some IntentResult {
        guard let snap = SnapshotCache.load() else { return .result() }
        let kind = snap.kind == .love ? "miss" : (snap.kind == .bff ? "poke" : "call")
        try? await SeniCloud.shared.sendNudge(snap.id, kind: kind)
        return .result()
    }
}

// MARK: - Shared look

/// Aged black with the corner's light leaking in from the top corner.
struct WidgetBackdrop: View {
    let kind: ConnectionKind
    var body: some View {
        ZStack {
            Palette.background
            RadialGradient(colors: [kind.tint.bloom.color.opacity(0.28), .clear], center: .topLeading,
                           startRadius: 0, endRadius: 190)
        }
    }
}

private struct Caption: View {
    let text: String
    var body: some View {
        Text(verbatim: text.uppercased(with: Locale(identifier: "tr_TR")))
            .font(.system(size: 9.5, weight: .medium))
            .tracking(1.8)
            .foregroundStyle(Palette.ink.opacity(0.7))
            .lineLimit(1)
    }
}

private struct OpenAppHint: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Wordmark(size: 18)
            Text("Görmek için uygulamayı bir kez aç.")
                .font(.system(size: 11.5))
                .foregroundStyle(Palette.mute)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
    }
}

private func ago(_ date: Date?, now: Date) -> String {
    guard let date else { return "" }
    let mins = max(Int(now.timeIntervalSince(date) / 60), 0)
    if mins < 1 { return String(localized: "şimdi") }
    if mins < 60 { return String(localized: "\(mins) dk") }
    if mins < 1440 { return String(localized: "\(mins / 60) sa") }
    return String(localized: "\(mins / 1440) gün")
}

// MARK: - Status

struct StatusWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "status", provider: CornerProvider()) { entry in
            StatusWidgetView(entry: entry)
        }
        .configurationDisplayName("Durum")
        .description("Ne yaptığını gör: evde, yolda, uyuyor.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct StatusWidgetView: View {
    let entry: CornerEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let snap = entry.snapshot {
                switch family {
                case .systemMedium: medium(snap)
                case .accessoryRectangular: rectangular(snap)
                case .accessoryInline: inline(snap)
                default: small(snap)
                }
            } else {
                OpenAppHint()
            }
        }
        .containerBackground(for: .widget) { WidgetBackdrop(kind: entry.snapshot?.kind ?? .love) }
        .environment(\.neonTint, entry.snapshot?.kind.tint ?? .rose)
    }

    /// One person. Nobody yet = waiting for the invite; a person without a status says so plainly.
    private func tile(_ m: CornerSnapshot.Member?, snap: CornerSnapshot, dim: Bool = false, isMe: Bool = false) -> some View {
        let title: String = m == nil ? StatusLook.title(nil)
            : (m?.status == nil ? (isMe ? String(localized: "Durum seç") : String(localized: "Henüz yok")) : StatusLook.title(m?.status?.state))
        let meta: String = m == nil ? String(localized: "davet bekliyor")
            : (m?.status.map { ago($0.since, now: entry.date) } ?? (isMe ? String(localized: "uygulamada") : ""))
        return VStack(alignment: .leading, spacing: 0) {
            Caption(text: isMe ? String(localized: "Sen") : (m?.name ?? (snap.kind == .crew ? "Grup" : "O")))
            StatusLook.icon(m?.status?.state).view
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .padding(.vertical, 8)
            Text(verbatim: title)
                .font(Typography.serif(21))
                .tracking(-0.3)
                .foregroundStyle(Palette.ink.opacity(dim || m?.status == nil ? 0.5 : 1))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(verbatim: meta)
                .font(.system(size: 10.5))
                .foregroundStyle(Palette.ink.opacity(0.6))
                .lineLimit(1)
        }
    }

    private func small(_ snap: CornerSnapshot) -> some View {
        tile(snap.partner, snap: snap, dim: snap.partner == nil)
            .widgetURL(URL(string: "seni://home"))
    }

    private func medium(_ snap: CornerSnapshot) -> some View {
        HStack(spacing: 16) {
            tile(snap.partner, snap: snap, dim: snap.partner == nil)
            Rectangle().fill(Palette.hairline).frame(width: 1).padding(.vertical, 4)
            VStack(alignment: .leading, spacing: 0) {
                tile(snap.myself, snap: snap, isMe: true)
                if let n = snap.lastNudge, entry.date.timeIntervalSince(n.at) < 3 * 3600, let from = snap.member(n.from) {
                    // they just missed you: the heart glows with their name
                    HStack(spacing: 5) {
                        Image(systemName: "heart.fill").font(.system(size: 10))
                            .foregroundStyle(snap.kind.tint.mark.color)
                            .shadow(color: snap.kind.tint.glow.color, radius: 5)
                            .shadow(color: snap.kind.tint.bloom.color.opacity(0.7), radius: 10)
                        Text(verbatim: nudgeLine(n, from: from.name))
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(Palette.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .padding(.top, 6)
                } else if !snap.isWaitingForOthers {
                    Button(intent: SendNudgeIntent()) {
                        HStack(spacing: 6) {
                            Image(systemName: "heart.fill").font(.system(size: 10))
                                .foregroundStyle(snap.kind.tint.mark.color)
                                .shadow(color: snap.kind.tint.glow.color, radius: 4)
                            Text(verbatim: snap.kind == .love ? String(localized: "Özledim") :
                                    (snap.kind == .bff ? String(localized: "Dürt") : String(localized: "Çağır")))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Palette.ink)
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 6)
                }
            }
        }
    }

    private func nudgeLine(_ n: CornerSnapshot.Nudge, from name: String) -> String {
        let verb: String
        switch n.kind {
        case "miss": verb = String(localized: "seni özledi")
        case "poke": verb = String(localized: "dürttü")
        case "beat": verb = String(localized: "kalp atışını gönderdi")
        default: verb = String(localized: "çağırıyor")
        }
        return "\(name.split(separator: " ").first.map(String.init) ?? name) \(verb) · \(ago(n.at, now: entry.date))"
    }

    private func rectangular(_ snap: CornerSnapshot) -> some View {
        let m = snap.partner
        return VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: m?.name ?? "seni").font(.system(size: 12, weight: .semibold)).widgetAccentable()
            Text(verbatim: StatusLook.title(m?.status?.state)).font(Typography.serif(17))
            Text(verbatim: m?.status.map { ago($0.since, now: entry.date) } ?? "").font(.system(size: 11))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func inline(_ snap: CornerSnapshot) -> some View {
        let m = snap.partner
        return Text(verbatim: "\(m?.name ?? "seni") · \(StatusLook.title(m?.status?.state))")
    }
}

// MARK: - Numbers

/// One big serif number with its line, the house way (number, unit, a short neon underline).
private struct NumberFace: View {
    let top: String
    let number: String
    let unit: String?
    let kind: ConnectionKind
    /// A quiet line under the number ("Selin önde", "uygulamada tarih seç").
    var note: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: top)
                .font(.system(size: 11))
                .foregroundStyle(Palette.ink.opacity(0.65))
                .lineLimit(2)
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(verbatim: number)
                    .font(Typography.serif(44))
                    .tracking(-1.4)
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if let unit {
                    Text(verbatim: unit).font(.system(size: 11)).foregroundStyle(Palette.ink.opacity(0.6))
                }
            }
            if let note {
                Text(verbatim: note)
                    .font(.system(size: 10.5))
                    .foregroundStyle(Palette.ink.opacity(0.6))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Capsule()
                .fill(kind.tint.mark.color)
                .frame(width: 34, height: 2)
                .shadow(color: kind.tint.glow.color, radius: 4)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

/// The round lock-screen face: a number, its unit underneath, on iOS's own disc.
private struct CircularFace: View {
    /// What it counts, at a glance: heart = together, hourglass = until.
    let symbol: String
    let number: String
    let unit: String?
    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Image(systemName: symbol).font(.system(size: 10, weight: .semibold))
                Text(verbatim: number)
                    .font(Typography.serif(20))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                if let unit { Text(verbatim: unit).font(.system(size: 9, weight: .medium)).padding(.top, -2) }
            }
            .padding(4)
            .widgetAccentable()
        }
    }
}

struct DaysView: View {
    let entry: CornerEntry
    @Environment(\.widgetFamily) private var family
    var body: some View {
        if let s = entry.snapshot {
            if family == .accessoryCircular {
                CircularFace(symbol: "heart.fill", number: "\(s.daysTogether)", unit: String(localized: "gün"))
            } else {
                NumberFace(top: s.kind == .love ? String(localized: "Birlikte") : String(localized: "Kaç gündür"),
                           number: "\(s.daysTogether)", unit: String(localized: "gün"), kind: s.kind)
            }
        } else if family == .accessoryCircular {
            CircularFace(symbol: "heart.fill", number: "–", unit: nil)
        } else { OpenAppHint() }
    }
}

struct CountdownView: View {
    let entry: CornerEntry
    @Environment(\.widgetFamily) private var family
    var body: some View {
        if let s = entry.snapshot {
            let days = s.daysUntilReunion
            if family == .accessoryCircular {
                CircularFace(symbol: "hourglass", number: days.map { $0 == 0 ? String(localized: "Bugün") : "\($0)" } ?? "–",
                             unit: days.map { $0 == 0 ? nil : String(localized: "gün") } ?? nil)
            } else if let days {
                NumberFace(top: s.kind == .love ? String(localized: "Kavuşmaya") : String(localized: "Buluşmaya"),
                           number: days == 0 ? String(localized: "Bugün") : "\(days)",
                           unit: days == 0 ? nil : String(localized: "gün"), kind: s.kind)
            } else {
                NumberFace(top: s.kind == .love ? String(localized: "Kavuşma günü") : String(localized: "Buluşma günü"),
                           number: "–", unit: nil, kind: s.kind, note: String(localized: "uygulamada tarih seç"))
            }
        } else if family == .accessoryCircular {
            CircularFace(symbol: "hourglass", number: "–", unit: nil)
        } else { OpenAppHint() }
    }
}

struct DaysWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "days", provider: CornerProvider()) { entry in
            DaysView(entry: entry)
            .containerBackground(for: .widget) { WidgetBackdrop(kind: entry.snapshot?.kind ?? .love) }
        }
        .configurationDisplayName("Gün sayacı")
        .description("Kaç gündür birliktesiniz.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}

struct CountdownWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "countdown", provider: CornerProvider()) { entry in
            CountdownView(entry: entry)
            .containerBackground(for: .widget) { WidgetBackdrop(kind: entry.snapshot?.kind ?? .love) }
        }
        .configurationDisplayName("Geri sayım")
        .description("Kavuşmaya ya da buluşmaya kaç gün kaldı.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}

struct ScoreWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "score", provider: CornerProvider()) { entry in
            Group {
                if let s = entry.snapshot, let t = s.trackers.first(where: { $0.style == .versus }) {
                    let mine = t.count(for: s.me)
                    let rival = s.others.map { (name: $0.name.split(separator: " ").first.map(String.init) ?? $0.name,
                                                 count: t.count(for: $0.id)) }.max { $0.count < $1.count }
                    let theirs = rival?.count ?? 0
                    let note: String = mine == theirs ? String(localized: "Berabere")
                        : (mine > theirs ? String(localized: "Sen öndesin") : String(localized: "\(rival?.name ?? "") önde"))
                    NumberFace(top: t.title, number: "\(mine) · \(theirs)", unit: nil, kind: s.kind, note: note)
                } else if let s = entry.snapshot {
                    NumberFace(top: String(localized: "Skor"), number: "0 · 0", unit: nil, kind: s.kind)
                } else { OpenAppHint() }
            }
            .containerBackground(for: .widget) { WidgetBackdrop(kind: entry.snapshot?.kind ?? .love) }
        }
        .configurationDisplayName("Kim önde")
        .description("İlk \"kim önde\" sayacınız.")
        .supportedFamilies([.systemSmall])
    }
}

struct DistanceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "distance", provider: CornerProvider()) { entry in
            Group {
                if let s = entry.snapshot {
                    if let km = s.partner?.km {
                        NumberFace(top: String(localized: "Aranızda"),
                                   number: km < 10 ? km.formatted(.number.precision(.fractionLength(1))) : "\(Int(km.rounded()))",
                                   unit: "km", kind: s.kind)
                    } else {
                        NumberFace(top: String(localized: "Aranızda"), number: "–", unit: "km", kind: s.kind,
                                   note: String(localized: "ikiniz de açınca görünür"))
                    }
                } else { OpenAppHint() }
            }
            .containerBackground(for: .widget) { WidgetBackdrop(kind: entry.snapshot?.kind ?? .love) }
        }
        .configurationDisplayName("Mesafe")
        .description("Aranızda kaç km var (ikiniz de açarsanız).")
        .supportedFamilies([.systemSmall])
    }
}

// MARK: - Sample (gallery preview)

extension CornerSnapshot {
    static var sample: CornerSnapshot {
        let me = UUID(), other = UUID()
        let now = Date()
        return CornerSnapshot(
            id: UUID(), kind: .love, name: nil, since: now.addingTimeInterval(-412 * 86400),
            reunion: now.addingTimeInterval(12 * 86400), inviteCode: "ABCDEFGH", createdBy: me, premiumUntil: nil,
            me: me, now: now,
            members: [
                .init(id: me, name: "Kaan", joinedAt: now, status: .init(state: "home", source: "auto", since: now.addingTimeInterval(-3600), updatedAt: now)),
                .init(id: other, name: "Elif", joinedAt: now, status: .init(state: "onTheWay", source: "auto", since: now.addingTimeInterval(-720), updatedAt: now), km: 3.4),
            ],
            trackers: [.init(id: "poop", title: "Tuvalet ligi", style: .versus, counts: [me.uuidString.lowercased(): 3, other.uuidString.lowercased(): 5])],
            lastNudge: nil)
    }
}
