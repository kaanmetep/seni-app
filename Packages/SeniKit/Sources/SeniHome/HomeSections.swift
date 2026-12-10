#if os(iOS)
import SeniCloud
import SeniCore
import SeniDesign
import SwiftUI

// Home, one topic at a time (Kaan 2026-12-08). Asked for each topic's real data with its
// buttons on home; the first try put all four on one scroll and it read as a dashboard ("I
// can't breathe"): seven big numbers and five buttons competing. The answer is not less data
// but one thing in view at a time: four words on top (Şu an · Sayaçlar · Hedefler · Ligler), a
// page per topic underneath, swiped or tapped. Each page has room to show its data large and
// calm with the one action it needs beside it, and the eye only ever has one place to land.

/// A small quiet action pill ("Değiştir", "Kavuşma günü ekle").
struct QuietPill: View {
    let title: LocalizedStringKey
    var systemImage: String? = nil
    let action: () -> Void

    init(_ title: LocalizedStringKey, systemImage: String? = nil, action: @escaping () -> Void) {
        self.title = title; self.systemImage = systemImage; self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let systemImage { Image(systemName: systemImage).font(.system(size: 11, weight: .semibold)) }
                Text(title)
            }
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(Palette.ink.opacity(0.85))
            .padding(.horizontal, 12)
            .frame(height: 30)
            .background(Capsule().fill(Palette.chip))
        }
        .buttonStyle(PressStyle())
    }
}

// MARK: - Şu an.

struct NowPage: View {
    let snapshot: CornerSnapshot
    let onStatus: () -> Void

    private func look(_ m: CornerSnapshot.Member) -> (word: String, since: String?, icon: StatusIcon) {
        guard let st = m.status else { return (String(localized: "Henüz yok"), nil, .waiting) }
        return (StatusLook.title(st.state), HomeCopy.duration(since: st.since, now: snapshot.now), StatusLook.icon(st.state))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if snapshot.isWaitingForOthers {
                WaitingHero(snapshot: snapshot)
                    .padding(.top, 8)
            } else if let p = snapshot.partner {
                let l = look(p)
                Spacer(minLength: 12)
                l.icon.view
                    .frame(width: 210, height: 124)
                    .padding(.leading, -6)
                Text(verbatim: HomeCopy.first(p.name))
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Palette.mute)
                    .padding(.top, 34)
                Text(verbatim: l.word)
                    .font(Typography.serif(p.status == nil ? 44 : 66))
                    .tracking(-1.6)
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.opacity)
                if let since = l.since {
                    Text(verbatim: since)
                        .font(.system(size: 15))
                        .foregroundStyle(Palette.mute)
                        .padding(.top, 2)
                }
            }
            Spacer(minLength: 28)
            if let me = snapshot.myself {
                let l = look(me)
                HStack(spacing: 10) {
                    Text("Sen").font(.system(size: 13, weight: .medium)).foregroundStyle(Palette.mute)
                    Text(verbatim: me.status == nil ? String(localized: "durumunu seç") : l.word.lowercased(with: Locale(identifier: "tr_TR")))
                        .font(Typography.serif(18))
                        .foregroundStyle(Palette.ink.opacity(0.9))
                    if let since = l.since {
                        Text(verbatim: "· \(since)").font(.system(size: 12.5)).foregroundStyle(Palette.faint)
                    }
                    Spacer(minLength: 8)
                    QuietPill("Değiştir", action: onStatus)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Sayaçlar.

struct NumbersPage: View {
    let snapshot: CornerSnapshot
    let onSince: () -> Void
    let onReunion: () -> Void

    private struct Stat: Identifiable {
        let id: String
        let value: String
        let label: String
        let action: (() -> Void)?
    }

    private var stats: [Stat] {
        var out = [Stat(id: "days", value: "\(snapshot.daysTogether)", label: String(localized: "gündür birlikte"), action: onSince)]
        if let d = snapshot.daysUntilReunion {
            out.append(Stat(id: "reunion", value: d == 0 ? String(localized: "Bugün") : "\(d)",
                            label: d == 0 ? (snapshot.kind == .love ? String(localized: "kavuşuyorsunuz") : String(localized: "buluşuyorsunuz"))
                                          : (snapshot.kind == .love ? String(localized: "gün kaldı kavuşmaya") : String(localized: "gün kaldı buluşmaya")),
                            action: onReunion))
        }
        if let km = snapshot.partner?.km, !snapshot.isWaitingForOthers {
            out.append(Stat(id: "km", value: km < 1 ? "<1" : km.formatted(.number.precision(.fractionLength(0))),
                            label: String(localized: "km var aranızda"), action: nil))
        }
        return out
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 30) {
            ForEach(stats) { s in
                Button { s.action?() } label: {
                    HStack(alignment: .lastTextBaseline, spacing: 12) {
                        Text(verbatim: s.value)
                            .font(Typography.serif(58))
                            .tracking(-1.4)
                            .foregroundStyle(Palette.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text(verbatim: s.label)
                            .font(.system(size: 15))
                            .foregroundStyle(Palette.mute)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .disabled(s.action == nil)
            }
            if snapshot.daysUntilReunion == nil {
                QuietPill(snapshot.kind == .love ? "Kavuşma gününü ekle" : "Buluşma gününü ekle", systemImage: "plus", action: onReunion)
            }
        }
        .padding(.top, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Hedefler.

struct GoalsSection: View {
    let snapshot: CornerSnapshot
    let onToggle: (String) -> Void
    let onAdd: () -> Void

    private var goals: [CornerSnapshot.TrackerState] { snapshot.trackers.filter { $0.style == .goal } }

    var body: some View {
        VStack(alignment: .leading, spacing: 34) {
            if goals.isEmpty {
                Text("Spor, kitap, erken kalkmak… Birlikte tutunca bırakmak zor.")
                    .font(.system(size: 13.5))
                    .foregroundStyle(Palette.mute)
                QuietPill("Hedef ekle", systemImage: "plus", action: onAdd)
            } else {
                ForEach(goals.prefix(3), id: \.id) { g in
                    GoalLine(tracker: g, snapshot: snapshot) { onToggle(g.id) }
                }
            }
        }
    }
}

/// One goal on home: its name, this week as dots (you, then them), and the one tap that marks today.
private struct GoalLine: View {
    let tracker: CornerSnapshot.TrackerState
    let snapshot: CornerSnapshot
    let onToggle: () -> Void
    @State private var taps = 0
    @Environment(\.neonTint) private var tint

    private var doneToday: Bool { tracker.didMark(snapshot.me, on: Date()) }
    private var todayIndex: Int { GoalWeek.index(of: Date()) }

    private var people: [(id: UUID, name: String)] {
        let me = snapshot.myself.map { [(id: $0.id, name: String(localized: "Sen"))] } ?? []
        return me + snapshot.others.map { (id: $0.id, name: HomeCopy.first($0.name)) }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: tracker.title)
                    .font(Typography.serif(24))
                    .tracking(-0.4)
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                    .padding(.bottom, 4)
                ForEach(people, id: \.id) { person in
                    let marks = tracker.week(for: person.id, today: Date())
                    HStack(spacing: 8) {
                        Text(verbatim: person.name)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Palette.mute)
                            .lineLimit(1)
                            .frame(width: 40, alignment: .leading)
                        HStack(spacing: 9) {
                            ForEach(0..<7, id: \.self) { d in
                                let on = d < marks.count && marks[d]
                                let future = d > todayIndex
                                Circle()
                                    .fill(tint.mark.color.opacity(on ? 1 : 0))
                                    .overlay(Circle().strokeBorder(Palette.ink.opacity(on ? 0 : (future ? 0.18 : 0.4)), lineWidth: 0.8))
                                    .shadow(color: tint.glow.color.opacity(on ? 0.5 : 0), radius: 3)
                                    .frame(width: future ? 6 : 12, height: future ? 6 : 12)
                                    .frame(width: 12, height: 12)
                            }
                        }
                        Text(verbatim: "\(marks.filter { $0 }.count)")
                            .font(Typography.serif(14))
                            .foregroundStyle(Palette.ink.opacity(0.8))
                            .padding(.leading, 4)
                    }
                }
            }
            Spacer(minLength: 8)
            // today: one round button, lit once done
            Button {
                taps += 1
                onToggle()
            } label: {
                VStack(spacing: 4) {
                    ZStack {
                        Circle()
                            .fill(doneToday ? tint.mark.color : Color.clear)
                            .overlay(Circle().strokeBorder(doneToday ? Color.clear : Palette.ink.opacity(0.35), lineWidth: 1))
                            .shadow(color: tint.glow.color.opacity(doneToday ? 0.55 : 0), radius: 10)
                        Image(systemName: "checkmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(doneToday ? Palette.background : Palette.ink.opacity(0.7))
                    }
                    .frame(width: 46, height: 46)
                    Text(doneToday ? "Bugün tamam" : "Bugün")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(doneToday ? Palette.ink.opacity(0.8) : Palette.faint)
                        .fixedSize()
                }
            }
            .buttonStyle(PressStyle())
            .sensoryFeedback(.impact(weight: .light), trigger: taps)
            .accessibilityLabel(Text(doneToday ? "Bugünü geri al" : "Bugün yaptım"))
        }
        .animation(Motion.ease(0.4), value: doneToday)
    }
}

// MARK: - Ligler.

struct LeaguesSection: View {
    let snapshot: CornerSnapshot
    let onBump: (String) -> Void
    let onAdd: () -> Void

    private var leagues: [CornerSnapshot.TrackerState] { snapshot.trackers.filter { $0.style == .versus } }

    var body: some View {
        VStack(alignment: .leading, spacing: 34) {
            if leagues.isEmpty {
                Text("Tuvalet ligi, kahve sırası, kim geç kaldı… Kim önde, hep belli.")
                    .font(.system(size: 13.5))
                    .foregroundStyle(Palette.mute)
                QuietPill("Lig başlat", systemImage: "plus", action: onAdd)
            } else {
                ForEach(leagues.prefix(3), id: \.id) { t in
                    LeagueLine(tracker: t, snapshot: snapshot) { onBump(t.id) }
                }
            }
        }
    }
}

/// One league on home: its name and who leads, the score large (you – them), and +1 for you.
private struct LeagueLine: View {
    let tracker: CornerSnapshot.TrackerState
    let snapshot: CornerSnapshot
    let onBump: () -> Void
    @State private var pops = 0
    @Environment(\.neonTint) private var tint

    private var mine: Int { tracker.count(for: snapshot.me) }
    private var rival: (name: String, count: Int)? {
        snapshot.others.map { (name: HomeCopy.first($0.name), count: tracker.count(for: $0.id)) }.max { $0.count < $1.count }
    }
    private var standing: String {
        guard let rival else { return String(localized: "rakibin katılınca başlar") }
        if mine == rival.count { return String(localized: "berabere") }
        return mine > rival.count ? String(localized: "sen öndesin") : String(localized: "\(rival.name) önde")
    }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                // long names wrap to a second line rather than being cut next to a big score
                Text(verbatim: tracker.title)
                    .font(Typography.serif(24))
                    .tracking(-0.4)
                    .foregroundStyle(Palette.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.9)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: standing)
                    .font(.system(size: 12))
                    .foregroundStyle(mine > (rival?.count ?? 0) ? tint.glow.color : Palette.mute)
            }
            Spacer(minLength: 8)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: "\(mine)")
                    .foregroundStyle(Palette.ink)
                    .contentTransition(.numericText(value: Double(mine)))
                Text(verbatim: "–").foregroundStyle(Palette.faint)
                Text(verbatim: "\(rival?.count ?? 0)")
                    .foregroundStyle(Palette.ink.opacity(0.7))
            }
            .font(Typography.serif(42))
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
            Button {
                pops += 1
                onBump()
            } label: {
                Text(verbatim: "+1")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 46, height: 46)
                    .overlay(Circle().strokeBorder(Palette.ink.opacity(0.35), lineWidth: 1))
                    .contentShape(Circle())
            }
            .buttonStyle(PressStyle())
            .sensoryFeedback(.impact(weight: .light), trigger: pops)
            .accessibilityLabel(Text("\(tracker.title): bir puan ekle"))
        }
        .animation(Motion.ease(0.4), value: mine)
    }
}
#endif

#if os(iOS)
/// The four topics as words: the one in view in ink with a thread of the tint under it, the
/// others faint. Tap to go; the pages also follow a swipe.
struct TopicTabs: View {
    @Binding var page: TrackerGroup
    @Namespace private var line
    @Environment(\.neonTint) private var tint

    var body: some View {
        HStack(spacing: 22) {
            ForEach(TrackerGroup.allCases, id: \.self) { g in
                let on = g == page
                Button {
                    withAnimation(Motion.ease(0.45)) { page = g }
                } label: {
                    // the line sits under the word and is exactly as wide as it
                    Text(verbatim: String(g.homeTitle.dropLast()))
                        .font(Typography.serif(17))
                        .foregroundStyle(on ? Palette.ink : Palette.faint)
                        .fixedSize()
                        .padding(.bottom, 9)
                        .overlay(alignment: .bottom) {
                            if on {
                                Capsule().fill(tint.mark.color)
                                    .frame(height: 2)
                                    .shadow(color: tint.glow.color.opacity(0.8), radius: 4)
                                    .matchedGeometryEffect(id: "line", in: line)
                            }
                        }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .animation(Motion.ease(0.45), value: page)
        .sensoryFeedback(.selection, trigger: page)
    }
}
#endif
