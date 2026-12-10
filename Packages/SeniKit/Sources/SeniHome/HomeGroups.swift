#if os(iOS)
import SeniCloud
import SeniCore
import SeniDesign
import SwiftUI

// Home is four long, low cards, one per group the onboarding introduced (Şu an. · Sayaçlar. ·
// Hedefler. · Ligler.): the name, one or two live lines, and the group's own line drawing.
// A card opens its group: the tiles that used to crowd home live there now.

extension TrackerGroup {
    var homeTitle: String {
        switch self {
        case .now: String(localized: "Şu an.")
        case .numbers: String(localized: "Sayaçlar.")
        case .goals: String(localized: "Hedefler.")
        case .leagues: String(localized: "Ligler.")
        }
    }
}

// MARK: - The card

struct GroupCard: View {
    let group: TrackerGroup
    let snapshot: CornerSnapshot
    /// When its drawing pens in (staggered down the page on first appearance).
    let drawDelay: Double?
    let action: () -> Void

    var body: some View {
        let lines = GroupSummary.lines(group, snapshot)
        Button(action: action) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(verbatim: group.homeTitle)
                        .font(Typography.serif(26))
                        .tracking(-0.5)
                        .foregroundStyle(Palette.ink)
                    VStack(alignment: .leading, spacing: 1) {
                        ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                            Text(verbatim: line)
                                .font(.system(size: 13.5, weight: i == 0 ? .medium : .regular))
                                .foregroundStyle(i == 0 ? Palette.ink.opacity(0.82) : Palette.mute)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                    }
                    .contentTransition(.opacity)
                }
                Spacer(minLength: 6)
                GroupSketch(group, lit: GroupSummary.isLive(group, snapshot), delay: drawDelay)
                    .frame(width: 92, height: 66)
            }
            .padding(.leading, 20)
            .padding(.trailing, 16)
            .frame(height: 112)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(TileSurface(radius: 26, glow: GroupSummary.isLive(group, snapshot) ? 0.55 : 0.18, glowAt: .trailing))
            .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(TilePressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Açmak için dokun"))
    }
}

/// The card's lines, short and live.
enum GroupSummary {
    static func lines(_ group: TrackerGroup, _ s: CornerSnapshot) -> [String] {
        switch group {
        case .now: return now(s)
        case .numbers: return numbers(s)
        case .goals: return goals(s)
        case .leagues: return leagues(s)
        }
    }

    /// Something happened in it lately (their status changed): the drawing glows.
    static func isLive(_ group: TrackerGroup, _ s: CornerSnapshot) -> Bool {
        guard group == .now else { return false }
        return s.others.contains { m in m.status.map { s.now.timeIntervalSince($0.since) < 15 * 60 } ?? false }
    }

    private static func status(_ m: CornerSnapshot.Member, _ s: CornerSnapshot) -> String {
        guard let st = m.status else { return String(localized: "henüz durum yok") }
        return "\(StatusLook.title(st.state).lowercased(with: Locale(identifier: "tr_TR"))) · \(HomeCopy.duration(since: st.since, now: s.now))"
    }

    private static func now(_ s: CornerSnapshot) -> [String] {
        // the hero above says whom we wait for; the card says what will be here
        if s.isWaitingForOthers { return [String(localized: "Katıldığı an burada."), String(localized: "Evde mi, yolda mı, uyuyor mu.")] }
        var out: [String]
        if let p = s.partner {
            out = ["\(HomeCopy.first(p.name)) \(status(p, s))"]
        } else { out = [] }
        if let me = s.myself {
            out.append(me.status == nil ? String(localized: "Sen: durumunu seç") : String(localized: "Sen \(status(me, s))"))
        }
        return out
    }

    private static func numbers(_ s: CornerSnapshot) -> [String] {
        let days = s.daysTogether
        let first = String(localized: "\(days) gündür birlikte")
        var rest: [String] = []
        if let d = s.daysUntilReunion {
            rest.append(d == 0 ? String(localized: "bugün kavuşuyorsunuz")
                        : (s.kind == .love ? String(localized: "kavuşmaya \(d) gün") : String(localized: "buluşmaya \(d) gün")))
        }
        if let km = s.partner?.km { rest.append(HomeCopy.distance(km)) }
        return [first] + (rest.isEmpty ? [String(localized: "Kavuşma gününü ekle")] : [rest.joined(separator: " · ")])
    }

    private static func goals(_ s: CornerSnapshot) -> [String] {
        let goals = s.trackers.filter { $0.style == .goal }
        guard let g = goals.first else { return [String(localized: "Spor, kitap, erken kalkmak…"), String(localized: "Birlikte tutmak için bir hedef seç")] }
        let mine = g.week(for: s.me, today: s.now).filter { $0 }.count
        var line = String(localized: "Sen \(mine)/7")
        if let p = s.partner { line += " · \(HomeCopy.first(p.name)) \(g.week(for: p.id, today: s.now).filter { $0 }.count)/7" }
        return [g.title, goals.count > 1 ? line + String(localized: " · +\(goals.count - 1) hedef") : line + String(localized: " bu hafta")]
    }

    private static func leagues(_ s: CornerSnapshot) -> [String] {
        let leagues = s.trackers.filter { $0.style == .versus }
        guard let t = leagues.first else { return [String(localized: "Tuvalet ligi, kahve sırası…"), String(localized: "Kim önde, bir lig başlat")] }
        let mine = t.count(for: s.me)
        let rival = s.others.map { (name: HomeCopy.first($0.name), count: t.count(for: $0.id)) }.max { $0.count < $1.count }
        let theirs = rival?.count ?? 0
        let who = mine == theirs ? String(localized: "berabere") : (mine > theirs ? String(localized: "sen öndesin") : String(localized: "\(rival?.name ?? "") önde"))
        var line = "\(mine) – \(theirs) · \(who)"
        if leagues.count > 1 { line += String(localized: " · +\(leagues.count - 1) lig") }
        return [t.title, line]
    }
}

// MARK: - A group, opened

struct GroupDetailSheet: View {
    let group: TrackerGroup
    @Bindable var model: CornerModel
    @State private var sheet: HomeSheet?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: Tile.gap) {
                SheetHeader(title: LocalizedStringKey(group.homeTitle))
                if let snap = model.snapshot {
                    content(snap)
                        .padding(.top, 14)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
        }
        .sheetTopFade()
        .seniSheet([.large])
        .sheet(item: $sheet) { which in
            HomeSheetContent(which: which, model: model)
                .environment(\.neonTint, model.kind.tint)
                .environment(\.locale, Locale(identifier: "tr_TR"))
        }
    }

    @ViewBuilder
    private func content(_ snap: CornerSnapshot) -> some View {
        switch group {
        case .now:
            Group {
                if snap.isWaitingForOthers {
                    InviteTile(snapshot: snap)
                } else if let partner = snap.partner {
                    PartnerTile(member: partner, now: snap.now)
                }
            }
            MeTile(member: snap.myself, now: snap.now, wide: true) { sheet = .status }
                .frame(height: 162)
        case .numbers:
            pairs(numberCells(snap), snap: snap)
            addTile(snap, title: "Sayaç ekle", detail: "Kavuşma günü, adımlar, aranızdaki km…")
        case .goals:
            ForEach(snap.trackers.filter { $0.style == .goal }, id: \.id) { t in
                GoalTile(tracker: t, snapshot: snap) { Task { await model.toggleGoalToday(t.id) } }
                    .fixedSize(horizontal: false, vertical: true)
            }
            addTile(snap, title: "Hedef ekle", detail: "Spor, ders, kitap, erken kalkmak…")
        case .leagues:
            pairs(snap.trackers.filter { $0.style == .versus }.map { HomeCell.versus($0.id) }, snap: snap)
            addTile(snap, title: "Lig ekle", detail: "Tuvalet ligi, kahve sırası, kim geç kaldı…")
        }
    }

    private func numberCells(_ snap: CornerSnapshot) -> [HomeCell] {
        var cells: [HomeCell] = [.days]
        if snap.trackers.contains(where: { $0.style == .daysUntil }) || snap.reunion != nil { cells.append(.countdown) }
        if snap.trackers.contains(where: { $0.style == .distance }), !snap.isWaitingForOthers { cells.append(.distance) }
        if snap.trackers.contains(where: { $0.style == .steps }) { cells.append(.steps) }
        return cells
    }

    /// Two small tiles a row; a lone last one goes wide.
    private func pairs(_ cells: [HomeCell], snap: CornerSnapshot) -> some View {
        let rows = stride(from: 0, to: cells.count, by: 2).map { Array(cells[$0..<min($0 + 2, cells.count)]) }
        return ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
            if row.count == 2 {
                HStack(spacing: Tile.gap) {
                    cell(row[0], snap: snap, wide: false)
                    cell(row[1], snap: snap, wide: false)
                }
                .frame(height: 162)
            } else if let only = row.first {
                cell(only, snap: snap, wide: true).frame(height: 118)
            }
        }
    }

    @ViewBuilder
    private func cell(_ cell: HomeCell, snap: CornerSnapshot, wide: Bool) -> some View {
        switch cell {
        case .days: DaysTile(snapshot: snap, wide: wide) { sheet = .since }
        case .countdown: CountdownTile(snapshot: snap, wide: wide) { sheet = .reunion }
        case .distance: DistanceTile(snapshot: snap, wide: wide) { Task { await model.startSharingDistance() } }
        case .steps: StepsTile(snapshot: snap, wide: wide) { Task { await model.startSharingSteps() } }
        case .versus(let id):
            if let t = snap.trackers.first(where: { $0.id == id }) {
                VersusTile(tracker: t, snapshot: snap, wide: wide) { delta in Task { await model.bump(id, delta: delta) } }
            }
        default: EmptyView()
        }
    }

    private func addTile(_ snap: CornerSnapshot, title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        Button { sheet = .trackers } label: {
            HStack(spacing: 14) {
                Image(systemName: "plus")
                    .font(.system(size: 14))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Palette.chip))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Typography.serif(17)).foregroundStyle(Palette.ink)
                    Text(detail).font(.system(size: 12)).foregroundStyle(Palette.mute).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .tile(padding: 14, radius: 22)
            .fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(TilePressStyle())
    }
}
#endif
