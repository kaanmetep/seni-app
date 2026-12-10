#if os(iOS)
import SeniCloud
import SeniCore
import SeniDesign
import SwiftUI

// Home v3 (Kaan 2026-12-10: "from scratch, easy on the eyes, plain, everything easy to find").
//
// Why people open seni, in order: (1) how is she right now, (2) tick today's goal or +1 a league,
// (3) glance at the numbers. So one page, read top to bottom in that order, no tabs hiding half
// of it. The earlier one-scroll try failed because everything was big ("I can't breathe"); here
// only one thing is big, her status, and everything else is small type in quiet grouped cards:
// a single focal point, then lists the eye can scan. Every card has the same anatomy (a small
// label above, rows inside, one action per row at the right edge), so where things are is
// learned once.

struct HomeDashboard: View {
    let snapshot: CornerSnapshot
    let onStatus: () -> Void
    let onSince: () -> Void
    let onReunion: () -> Void
    let onShareDistance: () -> Void
    let onShareSteps: () -> Void
    let onToggleGoal: (String) -> Void
    let onBump: (String) -> Void
    let onEdit: () -> Void

    private var goals: [CornerSnapshot.TrackerState] { snapshot.trackers.filter { $0.style == .goal } }
    private var leagues: [CornerSnapshot.TrackerState] { snapshot.trackers.filter { $0.style == .versus } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if snapshot.isWaitingForOthers {
                WaitingHero(snapshot: snapshot).padding(.top, 8)
            } else {
                NowCard(snapshot: snapshot, onStatus: onStatus)
                    .rise(0)
            }

            if !stats.isEmpty {
                label("Sayılar").rise(1)
                StatsCard(stats: stats).rise(1)
            }

            label("Bugün").rise(2)
            Card {
                if goals.isEmpty {
                    AddRow(title: String(localized: "Hedef ekle"), detail: String(localized: "Spor, kitap, erken kalkmak…"), action: onEdit)
                } else {
                    ForEach(Array(goals.enumerated()), id: \.element.id) { i, t in
                        if i > 0 { Divider().overlay(Palette.hairline) }
                        GoalRow(tracker: t, snapshot: snapshot) { onToggleGoal(t.id) }
                    }
                }
            }
            .rise(2)

            label("Ligler").rise(3)
            Card {
                if leagues.isEmpty {
                    AddRow(title: String(localized: "Lig başlat"), detail: String(localized: "Bulaşık, kahve sırası, kim geç kaldı…"), action: onEdit)
                } else {
                    ForEach(Array(leagues.enumerated()), id: \.element.id) { i, t in
                        if i > 0 { Divider().overlay(Palette.hairline) }
                        LeagueRow(tracker: t, snapshot: snapshot) { onBump(t.id) }
                    }
                }
            }
            .rise(3)

            Button(action: onEdit) {
                Text("Takip ettiklerinizi düzenle")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Palette.faint)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
            }
            .buttonStyle(PressStyle())
            .padding(.top, 18)
        }
    }

    private func label(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Palette.mute)
            .padding(.leading, 4)
            .padding(.top, 30)
            .padding(.bottom, 10)
    }

    // MARK: Numbers

    private var stats: [Stat] {
        var out: [Stat] = []
        let styles = Set(snapshot.trackers.map(\.style))
        if styles.contains(.daysSince) {
            out.append(Stat(id: "together", value: "\(snapshot.daysTogether)", caption: String(localized: "gündür birlikte"), action: onSince))
        }
        if styles.contains(.daysUntil) {
            if let days = snapshot.daysUntilReunion {
                out.append(Stat(id: "reunion", value: days == 0 ? String(localized: "Bugün") : "\(days)",
                                caption: days == 0 ? String(localized: "kavuşuyorsunuz") : String(localized: "gün kaldı kavuşmaya"), action: onReunion))
            } else {
                out.append(Stat(id: "reunion", value: "–", caption: String(localized: "kavuşma günü ekle"), action: onReunion))
            }
        }
        if styles.contains(.distance) {
            if let km = snapshot.partner?.km {
                out.append(Stat(id: "distance", value: HomeCopy.km(km), caption: String(localized: "km aranızda"), action: nil))
            } else {
                out.append(Stat(id: "distance", value: "–", caption: String(localized: "mesafeyi aç"), action: onShareDistance))
            }
        }
        if styles.contains(.steps) {
            let mine = snapshot.myself?.status?.steps
            let theirs = snapshot.partner?.status?.steps
            let name = snapshot.partner.map { HomeCopy.first($0.name) }
            if let mine {
                out.append(Stat(id: "steps", value: HomeCopy.steps(mine),
                                caption: theirs.map { String(localized: "adımın · \(name ?? "") \(HomeCopy.steps($0))") } ?? String(localized: "adımın bugün"),
                                action: nil))
            } else {
                out.append(Stat(id: "steps", value: "–", caption: String(localized: "adımları aç"), action: onShareSteps))
            }
        }
        return out
    }
}

struct Stat: Identifiable {
    let id: String
    let value: String
    let caption: String
    let action: (() -> Void)?
}

// MARK: - Pieces

/// The one surface every group sits on.
private struct Card<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(.horizontal, 18)
            .background(TileSurface(radius: 22))
    }
}

/// Her status, the only big thing on the page; mine underneath, one line, changeable.
private struct NowCard: View {
    let snapshot: CornerSnapshot
    let onStatus: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let p = snapshot.partner {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: HomeCopy.first(p.name))
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Palette.mute)
                        Text(verbatim: HomeCopy.statusTitle(p))
                            .font(Typography.serif(p.status == nil ? 34 : 48))
                            .tracking(-1.2)
                            .foregroundStyle(Palette.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .contentTransition(.opacity)
                    }
                    Spacer(minLength: 8)
                    if let state = p.status?.state {
                        StatusLook.icon(state).view
                            .frame(width: 96, height: 58)
                            .padding(.top, 6)
                    }
                }
                // km lives in Sayılar; said once
                Text(verbatim: HomeCopy.statusMeta(CornerSnapshot.Member(id: p.id, name: p.name, joinedAt: p.joinedAt, status: p.status), now: snapshot.now))
                    .font(.system(size: 13.5))
                    .foregroundStyle(Palette.mute)
                    .padding(.top, 6)
            }
            if let me = snapshot.myself {
                Divider().overlay(Palette.hairline).padding(.top, 18)
                HStack(spacing: 8) {
                    Text("Sen").font(.system(size: 13, weight: .medium)).foregroundStyle(Palette.mute)
                    Text(verbatim: me.status == nil ? String(localized: "durumunu seç")
                         : HomeCopy.statusTitle(me).lowercased(with: Locale(identifier: "tr_TR")))
                        .font(Typography.serif(17))
                        .foregroundStyle(Palette.ink.opacity(0.92))
                    if let st = me.status {
                        Text(verbatim: "· \(HomeCopy.duration(since: st.since, now: snapshot.now))")
                            .font(.system(size: 12.5))
                            .foregroundStyle(Palette.faint)
                    }
                    Spacer(minLength: 8)
                    QuietPill("Değiştir", action: onStatus)
                }
                .frame(height: 54)
            }
        }
        .padding(.top, 20)
        .padding(.horizontal, 20)
        .background(TileSurface(radius: 26, glow: 0.35, glowAt: .topTrailing))
    }
}

/// Up to four numbers, two per line, split by hairlines. Small, calm; tap the ones you can set.
private struct StatsCard: View {
    let stats: [Stat]

    var body: some View {
        let rows = stride(from: 0, to: stats.count, by: 2).map { Array(stats[$0..<min($0 + 2, stats.count)]) }
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { r, row in
                if r > 0 { Divider().overlay(Palette.hairline) }
                HStack(spacing: 0) {
                    ForEach(Array(row.enumerated()), id: \.element.id) { i, stat in
                        if i > 0 { Rectangle().fill(Palette.hairline).frame(width: 1).padding(.vertical, 16) }
                        cell(stat)
                    }
                    if row.count == 1 { Spacer(minLength: 0).frame(maxWidth: .infinity) }
                }
            }
        }
        .background(TileSurface(radius: 22))
    }

    @ViewBuilder
    private func cell(_ stat: Stat) -> some View {
        let body = VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: stat.value)
                .font(Typography.serif(30))
                .tracking(-0.6)
                .foregroundStyle(stat.value == "–" ? Palette.faint : Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
            Text(verbatim: stat.caption)
                .font(.system(size: 12))
                .foregroundStyle(stat.action != nil && stat.value == "–" ? Palette.ink.opacity(0.8) : Palette.mute)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .contentShape(Rectangle())
        if let action = stat.action {
            Button(action: action) { body }.buttonStyle(PressStyle())
        } else {
            body
        }
    }
}

/// A goal: its name, this week as seven small dots (mine, and hers underneath), today's tick.
private struct GoalRow: View {
    let tracker: CornerSnapshot.TrackerState
    let snapshot: CornerSnapshot
    let onToggle: () -> Void
    @State private var taps = 0
    @Environment(\.neonTint) private var tint

    private var doneToday: Bool { tracker.didMark(snapshot.me, on: Date()) }
    private var todayIndex: Int { GoalWeek.index(of: Date()) }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 7) {
                Text(verbatim: tracker.title)
                    .font(.system(size: 16))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                week(String(localized: "Sen"), tracker.week(for: snapshot.me))
                if let p = snapshot.partner {
                    week(HomeCopy.first(p.name), tracker.week(for: p.id))
                }
            }
            Spacer(minLength: 8)
            Button {
                taps += 1
                onToggle()
            } label: {
                ZStack {
                    Circle()
                        .fill(doneToday ? tint.mark.color : Color.clear)
                        .overlay(Circle().strokeBorder(doneToday ? Color.clear : Palette.ink.opacity(0.3), lineWidth: 1))
                        .shadow(color: tint.glow.color.opacity(doneToday ? 0.5 : 0), radius: 8)
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(doneToday ? Palette.background : Palette.ink.opacity(0.6))
                }
                .frame(width: 40, height: 40)
                .contentShape(Circle())
            }
            .buttonStyle(PressStyle())
            .sensoryFeedback(.impact(weight: .light), trigger: taps)
            .accessibilityLabel(Text(doneToday ? "Bugünü geri al" : "\(tracker.title): bugün yaptım"))
        }
        .padding(.vertical, 16)
        .animation(Motion.ease(0.35), value: doneToday)
    }

    private func week(_ name: String, _ marks: [Bool]) -> some View {
        HStack(spacing: 6) {
            Text(verbatim: name)
                .font(.system(size: 11))
                .foregroundStyle(Palette.faint)
                .lineLimit(1)
                .frame(width: 34, alignment: .leading)
            ForEach(0..<7, id: \.self) { d in
                let on = d < marks.count && marks[d]
                let future = d > todayIndex
                Circle()
                    .fill(on ? tint.mark.color : Palette.ink.opacity(future ? 0.06 : 0.14))
                    .frame(width: 7, height: 7)
            }
        }
    }
}

/// A league: its name and who leads, the score (you – them), +1 for you.
private struct LeagueRow: View {
    let tracker: CornerSnapshot.TrackerState
    let snapshot: CornerSnapshot
    let onBump: () -> Void
    @State private var pops = 0
    @Environment(\.neonTint) private var tint

    private var mine: Int { tracker.count(for: snapshot.me) }
    private var theirs: Int? { snapshot.partner.map { tracker.count(for: $0.id) } }
    private var standing: String {
        guard let theirs, let p = snapshot.partner else { return String(localized: "rakibin katılınca başlar") }
        if mine == theirs { return String(localized: "berabere") }
        return mine > theirs ? String(localized: "sen öndesin") : String(localized: "\(HomeCopy.first(p.name)) önde")
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: tracker.title)
                    .font(.system(size: 16))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: standing)
                    .font(.system(size: 12))
                    .foregroundStyle(mine > (theirs ?? 0) ? tint.glow.color : Palette.mute)
            }
            Spacer(minLength: 8)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(verbatim: "\(mine)")
                    .foregroundStyle(Palette.ink)
                    .contentTransition(.numericText(value: Double(mine)))
                Text(verbatim: "–").foregroundStyle(Palette.faint)
                Text(verbatim: "\(theirs ?? 0)").foregroundStyle(Palette.ink.opacity(0.6))
            }
            .font(Typography.serif(24))
            .monospacedDigit()
            .fixedSize()
            Button {
                pops += 1
                onBump()
            } label: {
                Text(verbatim: "+1")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 40, height: 40)
                    .overlay(Circle().strokeBorder(Palette.ink.opacity(0.3), lineWidth: 1))
                    .contentShape(Circle())
            }
            .buttonStyle(PressStyle())
            .sensoryFeedback(.impact(weight: .light), trigger: pops)
            .accessibilityLabel(Text("\(tracker.title): bir puan ekle"))
        }
        .padding(.vertical, 16)
        .animation(Motion.ease(0.35), value: mine)
    }
}

/// The empty state of a card: what goes here, and a + to start.
private struct AddRow: View {
    let title: String
    let detail: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: title).font(.system(size: 16)).foregroundStyle(Palette.ink)
                    Text(verbatim: detail).font(.system(size: 12)).foregroundStyle(Palette.mute)
                }
                Spacer(minLength: 8)
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 40, height: 40)
                    .overlay(Circle().strokeBorder(Palette.ink.opacity(0.3), lineWidth: 1))
            }
            .padding(.vertical, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }
}
#endif
