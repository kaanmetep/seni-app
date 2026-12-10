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
        // One widget per group (Kaan 2026-12-08: not one widget per tracked thing). Each shows
        // everything in its group in turn, a few minutes each; "Widget'ı Düzenle" pins one
        // thing instead (GroupWidgets below). "Biz" is the overview, first in the gallery.
        UsWidget()
        NowGroupWidget()
        NumbersGroupWidget()
        GoalsGroupWidget()
        LeaguesGroupWidget()
        if #available(iOS 26.0, *) { WakeAlarmActivity() }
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
            Caption(text: isMe ? String(localized: "Sen") : (m?.name ?? "O"))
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
            }
        }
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

// MARK: - Us (wide + large)

/// The big one: their status with the numbers that matter beside or under it.
/// Medium = their status | together · until · km. Large = their status big, mine, then the numbers.
struct UsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "us", provider: CornerProvider()) { entry in
            UsWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetBackdrop(kind: entry.snapshot?.kind ?? .love) }
                .environment(\.neonTint, entry.snapshot?.kind.tint ?? .rose)
        }
        .configurationDisplayName("Biz")
        .description("Ne yaptığı ve sayılarınız, tek bakışta.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct UsWidgetView: View {
    let entry: CornerEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let snap = entry.snapshot {
            Group {
                if family == .systemLarge { large(snap) } else { medium(snap) }
            }
            .widgetURL(URL(string: "seni://home"))
        } else {
            OpenAppHint()
        }
    }

    private struct Figure: Identifiable { let id: String; let number: String; let unit: String }

    /// Together, until, km: only the ones that have a value.
    private func figures(_ s: CornerSnapshot) -> [Figure] {
        var out = [Figure(id: "days", number: "\(s.daysTogether)",
                          unit: s.kind == .love ? String(localized: "gün birlikte") : String(localized: "gündür"))]
        if let d = s.daysUntilReunion {
            out.append(Figure(id: "until", number: d == 0 ? String(localized: "Bugün") : "\(d)",
                              unit: d == 0 ? (s.kind == .love ? String(localized: "kavuşuyorsunuz") : String(localized: "buluşuyorsunuz"))
                                           : (s.kind == .love ? String(localized: "gün kavuşmaya") : String(localized: "gün buluşmaya"))))
        }
        if let km = s.partner?.km {
            out.append(Figure(id: "km", number: km < 10 ? km.formatted(.number.precision(.fractionLength(1))) : "\(Int(km.rounded()))",
                              unit: String(localized: "km aranızda")))
        }
        return out
    }

    private func who(_ s: CornerSnapshot) -> String {
        s.partner.map { $0.name.split(separator: " ").first.map(String.init) ?? $0.name } ?? String(localized: "O")
    }

    private func statusTitle(_ m: CornerSnapshot.Member?) -> String {
        m == nil ? String(localized: "Davet bekleniyor") : (m?.status == nil ? String(localized: "Henüz yok") : StatusLook.title(m?.status?.state))
    }

    private func meta(_ m: CornerSnapshot.Member?) -> String {
        guard let st = m?.status else { return "" }
        return String(localized: "\(ago(st.since, now: entry.date))'dır")
    }

    // MARK: Medium

    private func medium(_ s: CornerSnapshot) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                Caption(text: who(s))
                StatusLook.icon(s.partner?.status?.state).view
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
                Text(verbatim: statusTitle(s.partner))
                    .font(Typography.serif(24)).tracking(-0.4)
                    .foregroundStyle(Palette.ink.opacity(s.partner?.status == nil ? 0.5 : 1))
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(verbatim: meta(s.partner))
                    .font(.system(size: 10.5)).foregroundStyle(Palette.ink.opacity(0.6)).lineLimit(1)
            }
            Rectangle().fill(Palette.hairline).frame(width: 1).padding(.vertical, 4)
            VStack(alignment: .leading, spacing: 0) {
                let figs = Array(figures(s).prefix(3))
                ForEach(Array(figs.enumerated()), id: \.element.id) { i, f in
                    if i > 0 { Spacer(minLength: 4) }
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(verbatim: f.number).font(Typography.serif(22)).tracking(-0.5)
                            .foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.6)
                        Text(verbatim: f.unit).font(.system(size: 10.5)).foregroundStyle(Palette.ink.opacity(0.6))
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    // MARK: Large

    private func large(_ s: CornerSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Caption(text: who(s))
            StatusLook.icon(s.partner?.status?.state).view
                .frame(height: 64, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 14)
            Text(verbatim: statusTitle(s.partner))
                .font(Typography.serif(44)).tracking(-1.2)
                .foregroundStyle(Palette.ink.opacity(s.partner?.status == nil ? 0.5 : 1))
                .lineLimit(1).minimumScaleFactor(0.5)
                .padding(.top, 10)
            Text(verbatim: meta(s.partner))
                .font(.system(size: 12)).foregroundStyle(Palette.ink.opacity(0.6)).lineLimit(1)
            Spacer(minLength: 10)
            // me, one quiet line
            HStack(spacing: 6) {
                Text("Sen").font(.system(size: 11.5, weight: .medium)).foregroundStyle(Palette.ink.opacity(0.6))
                Text(verbatim: s.myself?.status == nil ? String(localized: "durum seç") : StatusLook.title(s.myself?.status?.state))
                    .font(.system(size: 12.5, weight: .medium)).foregroundStyle(Palette.ink)
                Text(verbatim: meta(s.myself)).font(.system(size: 11.5)).foregroundStyle(Palette.ink.opacity(0.5))
            }
            .lineLimit(1)
            Rectangle().fill(Palette.hairline).frame(height: 1).padding(.vertical, 12)
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(figures(s)) { f in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: f.number).font(Typography.serif(28)).tracking(-0.8)
                            .foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.5)
                        Text(verbatim: f.unit).font(.system(size: 10.5)).foregroundStyle(Palette.ink.opacity(0.6))
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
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





// MARK: - Goals

/// "Bugün yaptım" on the goal widget: marks (or unmarks) today without opening the app.
struct ToggleGoalTodayIntent: AppIntent {
    static let title: LocalizedStringResource = "Bugün yaptım"
    static let description = IntentDescription("Hedefinde bugünü işaretler.")

    @Parameter(title: "Hedef") var tracker: String

    init() {}
    init(tracker: String) { self.tracker = tracker }

    func perform() async throws -> some IntentResult {
        guard let snap = SnapshotCache.load() else { return .result() }
        try? await SeniCloud.shared.toggleGoalDay(snap.id, tracker: tracker, day: Date())
        if let fresh = try? await SeniCloud.shared.snapshot() { SnapshotCache.save(fresh) }
        return .result()
    }
}

/// A goal (the given one, else the first): this week's seven days, a row of dots per person
/// (me first), today ringed. Medium adds the "Bugün yaptım" button.
struct GoalWidgetView: View {
    let entry: CornerEntry
    /// Which goal; nil = the first.
    var goalID: String? = nil
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let s = entry.snapshot,
           let goal = s.trackers.first(where: { $0.style == .goal && (goalID == nil || $0.id == goalID) })
            ?? s.trackers.first(where: { $0.style == .goal }) {
            content(s, goal)
        } else if let s = entry.snapshot {
            NumberFace(top: String(localized: "Hedef"), number: "–", unit: nil, kind: s.kind,
                       note: String(localized: "uygulamada bir hedef seç"))
        } else { OpenAppHint() }
    }

    private func content(_ s: CornerSnapshot, _ goal: CornerSnapshot.TrackerState) -> some View {
        let small = family == .systemSmall
        let people = ([s.me] + s.others.map(\.id)).prefix(small ? 2 : 3)
        let names = [String(localized: "Sen")] + s.others.map { $0.name.split(separator: " ").first.map(String.init) ?? $0.name }
        let today = GoalWeek.index(of: entry.date)
        let doneToday = goal.didMark(s.me, on: entry.date)
        return VStack(alignment: .leading, spacing: small ? 7 : 8) {
            HStack {
                Caption(text: goal.title)
                Spacer(minLength: 4)
                if !small {
                    Button(intent: ToggleGoalTodayIntent(tracker: goal.id)) {
                        Text(doneToday ? "Bugün tamam" : "Bugün yaptım")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(doneToday ? Palette.ink.opacity(0.7) : Palette.background)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(doneToday ? Palette.ink.opacity(0.1) : Palette.ink))
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer(minLength: 0)
            ForEach(Array(people.enumerated()), id: \.offset) { i, id in
                let week = goal.week(for: id, today: entry.date)
                HStack(spacing: small ? 4 : 8) {
                    if !small {
                        Text(verbatim: names[i])
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Palette.ink.opacity(0.75))
                            .lineLimit(1)
                            .frame(width: 44, alignment: .leading)
                    }
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { d in
                            GoalDot(on: week[d], today: d == today, future: d > today, kind: s.kind, size: small ? 8 : 10)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    Text(verbatim: "\(week.filter { $0 }.count)")
                        .font(Typography.serif(small ? 13 : 15))
                        .foregroundStyle(Palette.ink)
                        .frame(width: 16, alignment: .trailing)
                }
            }
            if small {
                Text(verbatim: names.prefix(2).joined(separator: " · "))
                    .font(.system(size: 9.5))
                    .foregroundStyle(Palette.ink.opacity(0.5))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct GoalDot: View {
    let on: Bool
    let today: Bool
    let future: Bool
    let kind: ConnectionKind
    let size: CGFloat

    var body: some View {
        ZStack {
            if today {
                Circle().strokeBorder(Palette.ink.opacity(0.5), lineWidth: 1).frame(width: size + 6, height: size + 6)
            }
            Circle()
                .fill(on ? kind.tint.mark.color : .clear)
                .overlay(Circle().strokeBorder(on ? .clear : Palette.ink.opacity(future ? 0.12 : 0.25), lineWidth: 1))
                .frame(width: on ? size : size * (future ? 0.6 : 0.85), height: on ? size : size * (future ? 0.6 : 0.85))
                .shadow(color: on ? kind.tint.glow.color.opacity(0.7) : .clear, radius: 4)
        }
        .frame(height: size + 6)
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
            trackers: [.init(id: "poop", title: "Tuvalet ligi", style: .versus, counts: [me.uuidString.lowercased(): 3, other.uuidString.lowercased(): 5]),
                       .init(id: "gym", title: "Spor günleri", style: .goal, days: {
                           let week = GoalWeek.days(containing: now)
                           let upTo = GoalWeek.index(of: now)
                           func keys(_ idx: [Int]) -> [String] { idx.filter { $0 <= upTo }.map { GoalWeek.key(week[$0]) } }
                           return [me.uuidString.lowercased(): keys([0, 2, 3]), other.uuidString.lowercased(): keys([0, 1, 3, 4])]
                       }())])
    }
}

// MARK: - Group widgets

/// What a group widget can show, from the snapshot: each item an id (stable) and a title (what
/// "Widget'ı Düzenle" lists).
enum GroupItems {
    struct Item: Equatable { let id: String; let title: String }

    static func items(_ group: TrackerGroup, _ s: CornerSnapshot?) -> [Item] {
        guard let s else { return [] }
        switch group {
        case .now:
            var out = [Item(id: "status", title: String(localized: "Durum"))]
            if s.partner?.status?.battery != nil { out.append(Item(id: "battery", title: String(localized: "Şarj"))) }
            return out
        case .numbers:
            var out = [Item(id: "days", title: String(localized: "Birlikte geçen günler"))]
            if s.reunion != nil || s.trackers.contains(where: { $0.style == .daysUntil }) {
                out.append(Item(id: "countdown", title: s.kind == .love ? String(localized: "Kavuşmaya kalan") : String(localized: "Buluşmaya kalan")))
            }
            if s.partner?.km != nil || s.trackers.contains(where: { $0.style == .distance }) {
                out.append(Item(id: "distance", title: String(localized: "Aradaki mesafe")))
            }
            if s.trackers.contains(where: { $0.style == .steps }) { out.append(Item(id: "steps", title: String(localized: "Adımlar"))) }
            return out
        case .goals:
            return s.trackers.filter { $0.style == .goal }.map { Item(id: $0.id, title: $0.title) }
        case .leagues:
            return s.trackers.filter { $0.style == .versus }.map { Item(id: $0.id, title: $0.title) }
        }
    }
}

/// "Hepsi sırayla" or one thing, by its title.
protocol GroupWidgetIntent: WidgetConfigurationIntent {
    static var group: TrackerGroup { get }
    var item: String? { get }
}

private func options(_ group: TrackerGroup) -> [String] {
    GroupItems.items(group, SnapshotCache.load()).map(\.title)
}

struct NowOptions: DynamicOptionsProvider { func results() async throws -> [String] { options(.now) } }
struct NumbersOptions: DynamicOptionsProvider { func results() async throws -> [String] { options(.numbers) } }
struct GoalsOptions: DynamicOptionsProvider { func results() async throws -> [String] { options(.goals) } }
struct LeaguesOptions: DynamicOptionsProvider { func results() async throws -> [String] { options(.leagues) } }

struct NowWidgetIntent: GroupWidgetIntent {
    static let title: LocalizedStringResource = "Şu an"
    static let description = IntentDescription("Boş bırak: hepsi sırayla. Ya da tek birini seç.")
    static var group: TrackerGroup { .now }
    @Parameter(title: "Göster", optionsProvider: NowOptions()) var item: String?
    init() {}
}

struct NumbersWidgetIntent: GroupWidgetIntent {
    static let title: LocalizedStringResource = "Sayaçlar"
    static let description = IntentDescription("Boş bırak: hepsi sırayla. Ya da tek birini seç.")
    static var group: TrackerGroup { .numbers }
    @Parameter(title: "Göster", optionsProvider: NumbersOptions()) var item: String?
    init() {}
}

struct GoalsWidgetIntent: GroupWidgetIntent {
    static let title: LocalizedStringResource = "Hedefler"
    static let description = IntentDescription("Boş bırak: hepsi sırayla. Ya da tek birini seç.")
    static var group: TrackerGroup { .goals }
    @Parameter(title: "Göster", optionsProvider: GoalsOptions()) var item: String?
    init() {}
}

struct LeaguesWidgetIntent: GroupWidgetIntent {
    static let title: LocalizedStringResource = "Ligler"
    static let description = IntentDescription("Boş bırak: hepsi sırayla. Ya da tek birini seç.")
    static var group: TrackerGroup { .leagues }
    @Parameter(title: "Göster", optionsProvider: LeaguesOptions()) var item: String?
    init() {}
}

struct GroupEntry: TimelineEntry {
    let date: Date
    let snapshot: CornerSnapshot?
    /// What this entry shows, and where it is in the turn (count 1 = pinned or alone).
    let item: GroupItems.Item?
    let index: Int
    let count: Int
}

/// Pinned: that one thing. Otherwise everything in the group, turning every few minutes; the
/// turn follows the clock, so a reload doesn't restart it.
struct GroupProvider<Intent: GroupWidgetIntent>: AppIntentTimelineProvider {
    static var step: TimeInterval { 5 * 60 }

    func placeholder(in context: Context) -> GroupEntry {
        entries(Intent(), snap: .sample, now: Date(), count: 1)[0]
    }

    func snapshot(for configuration: Intent, in context: Context) async -> GroupEntry {
        entries(configuration, snap: context.isPreview ? (SnapshotCache.load() ?? .sample) : SnapshotCache.load(), now: Date(), count: 1)[0]
    }

    func timeline(for configuration: Intent, in context: Context) async -> Timeline<GroupEntry> {
        let fresh = try? await SeniCloud.shared.snapshot()
        let snap = fresh ?? SnapshotCache.load()
        let now = Date()
        let list = entries(configuration, snap: snap, now: now, count: 12)
        return Timeline(entries: list, policy: .after(now.addingTimeInterval(Self.step * 12)))
    }

    private func entries(_ config: Intent, snap: CornerSnapshot?, now: Date, count: Int) -> [GroupEntry] {
        let all = GroupItems.items(Intent.group, snap)
        if let pick = config.item, let one = all.first(where: { $0.title == pick }) {
            return (0..<count).map { GroupEntry(date: now.addingTimeInterval(Double($0) * Self.step), snapshot: snap, item: one, index: 0, count: 1) }
        }
        guard !all.isEmpty else {
            return [GroupEntry(date: now, snapshot: snap, item: nil, index: 0, count: 0)]
        }
        let start = Int(now.timeIntervalSince1970 / Self.step)
        return (0..<count).map { i in
            let k = (start + i) % all.count
            return GroupEntry(date: now.addingTimeInterval(Double(i) * Self.step), snapshot: snap, item: all[k], index: k, count: all.count)
        }
    }
}

/// A group widget's face: the current item, drawn the house way, and (while it turns) a row of
/// small dots so it reads as "one of several".
struct GroupWidgetView: View {
    let entry: GroupEntry
    let group: TrackerGroup
    @Environment(\.widgetFamily) private var family

    private var plain: CornerEntry { CornerEntry(date: entry.date, snapshot: entry.snapshot) }
    private var isAccessory: Bool { [.accessoryCircular, .accessoryRectangular, .accessoryInline].contains(family) }

    var body: some View {
        if entry.item?.id == "status" || (group == .now && entry.item == nil) {
            StatusWidgetView(entry: plain)
        } else {
            face
                .overlay(alignment: .topTrailing) {
                    if entry.count > 1 && !isAccessory { turnDots }
                }
                .containerBackground(for: .widget) { WidgetBackdrop(kind: entry.snapshot?.kind ?? .love) }
                .environment(\.neonTint, entry.snapshot?.kind.tint ?? .rose)
                .widgetURL(URL(string: "seni://home"))
        }
    }

    @ViewBuilder
    private var face: some View {
        if let s = entry.snapshot, let item = entry.item {
            switch item.id {
            case "battery":
                let b = s.partner?.status?.battery ?? 0
                NumberFace(top: String(localized: "\(first(s)) şarj"), number: "%\(Int((b * 100).rounded()))", unit: nil, kind: s.kind,
                           note: s.partner?.status?.charging == true ? String(localized: "şarjda") : nil)
            case "days": DaysView(entry: plain)
            case "countdown": CountdownView(entry: plain)
            case "distance":
                if let km = s.partner?.km {
                    NumberFace(top: String(localized: "Aranızda"),
                               number: km < 10 ? km.formatted(.number.precision(.fractionLength(1))) : "\(Int(km.rounded()))",
                               unit: "km", kind: s.kind)
                } else {
                    NumberFace(top: String(localized: "Aranızda"), number: "–", unit: "km", kind: s.kind,
                               note: String(localized: "ikiniz de açınca görünür"))
                }
            case "steps":
                NumberFace(top: String(localized: "\(first(s)) bugün"),
                           number: s.partner?.status?.steps.map { $0.formatted() } ?? "–", unit: String(localized: "adım"), kind: s.kind,
                           note: s.myself?.status?.steps.map { String(localized: "sen \($0.formatted())") })
            default:
                if group == .goals {
                    GoalWidgetView(entry: plain, goalID: item.id)
                } else if let t = s.trackers.first(where: { $0.id == item.id }) {
                    ScoreFace(tracker: t, snapshot: s)
                }
            }
        } else if let s = entry.snapshot {
            NumberFace(top: group == .goals ? String(localized: "Hedefler") : String(localized: "Ligler"), number: "–", unit: nil, kind: s.kind,
                       note: group == .goals ? String(localized: "uygulamada bir hedef seç") : String(localized: "uygulamada bir lig başlat"))
        } else {
            OpenAppHint()
        }
    }

    private func first(_ s: CornerSnapshot) -> String {
        s.partner.map { $0.name.split(separator: " ").first.map(String.init) ?? $0.name } ?? String(localized: "O")
    }

    private var turnDots: some View {
        HStack(spacing: 3) {
            ForEach(0..<min(entry.count, 6), id: \.self) { i in
                Circle()
                    .fill(Palette.ink.opacity(i == entry.index ? 0.8 : 0.22))
                    .frame(width: 4, height: 4)
            }
        }
        .padding(.top, 2)
    }
}

/// A league: the score (you · them) and who leads.
private struct ScoreFace: View {
    let tracker: CornerSnapshot.TrackerState
    let snapshot: CornerSnapshot

    var body: some View {
        let mine = tracker.count(for: snapshot.me)
        let rival = snapshot.others.map { (name: $0.name.split(separator: " ").first.map(String.init) ?? $0.name,
                                           count: tracker.count(for: $0.id)) }.max { $0.count < $1.count }
        let theirs = rival?.count ?? 0
        let note: String = mine == theirs ? String(localized: "Berabere")
            : (mine > theirs ? String(localized: "Sen öndesin") : String(localized: "\(rival?.name ?? "") önde"))
        NumberFace(top: tracker.title, number: "\(mine) · \(theirs)", unit: nil, kind: snapshot.kind, note: note)
    }
}

struct NowGroupWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "status", intent: NowWidgetIntent.self, provider: GroupProvider<NowWidgetIntent>()) { entry in
            GroupWidgetView(entry: entry, group: .now)
        }
        .configurationDisplayName("Şu an")
        .description("Evde mi, yolda mı, uyuyor mu. Düzenle: tek birini seç.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct NumbersGroupWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "numbers", intent: NumbersWidgetIntent.self, provider: GroupProvider<NumbersWidgetIntent>()) { entry in
            GroupWidgetView(entry: entry, group: .numbers)
        }
        .configurationDisplayName("Sayaçlar")
        .description("Gün, kavuşma, km, adım: sırayla. Düzenle: tek birini seç.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}

struct GoalsGroupWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "goals", intent: GoalsWidgetIntent.self, provider: GroupProvider<GoalsWidgetIntent>()) { entry in
            GroupWidgetView(entry: entry, group: .goals)
        }
        .configurationDisplayName("Hedefler")
        .description("Bu hafta kim kaç gün tuttu, hedef hedef. Düzenle: tek birini seç.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct LeaguesGroupWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "leagues", intent: LeaguesWidgetIntent.self, provider: GroupProvider<LeaguesWidgetIntent>()) { entry in
            GroupWidgetView(entry: entry, group: .leagues)
        }
        .configurationDisplayName("Ligler")
        .description("Kim önde, lig lig. Düzenle: tek birini seç.")
        .supportedFamilies([.systemSmall])
    }
}
