#if os(iOS)
import SeniCloud
import SeniCore
import SeniDesign
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Hero tiles (full width)

/// The partner / best friend: name, their drawing top-right, status big in serif, how long, how far.
struct PartnerTile: View {
    let member: CornerSnapshot.Member
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                TileCaption(member.name)
                if member.status?.isAuto == true { LiveDot() }
            }
            .frame(maxWidth: 170, alignment: .leading)
            Spacer(minLength: 10)
            Text(verbatim: HomeCopy.statusTitle(member))
                .font(Typography.serif(46))
                .tracking(-1.2)
                .foregroundStyle(Palette.ink.opacity(member.status == nil ? 0.5 : 1))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.opacity)
            Text(verbatim: HomeCopy.statusMeta(member, now: now))
                .font(.system(size: 13.5))
                .foregroundStyle(Palette.mute)
                .lineLimit(2)
                .padding(.top, 3)
        }
        .overlay(alignment: .topTrailing) {
            StatusLook.icon(member.status?.state).view
                .frame(width: 148)
                .opacity(member.status == nil ? 0.45 : 1)
                .id(member.status?.state)
                .transition(.blurReplace)
                .padding(.top, 2)
        }
        .tile(padding: 18, glow: member.status?.isAuto == true ? 0.75 : 0.4)
        .frame(height: 204)
        .animation(Motion.ease(0.6), value: member.status?.state)
        .accessibilityElement(children: .combine)
    }
}

/// The friend group: everyone else as a small person card, plus a free seat to invite into.
struct CrewTile: View {
    let snapshot: CornerSnapshot
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                TileCaption("Şu an")
                Spacer()
                Text(verbatim: "\(snapshot.members.count)/\(snapshot.capacity)")
                    .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(Palette.faint)
            }
            LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
                ForEach(snapshot.others) { m in person(m) }
                if !snapshot.isFull { seat }
            }
        }
        .tile(padding: 14, glow: 0.45, glowAt: .top)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func person(_ m: CornerSnapshot.Member) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            StatusLook.icon(m.status?.state).view
                .frame(height: 30, alignment: .leading)
                .opacity(m.status == nil ? 0.4 : 1)
            HStack(spacing: 5) {
                Text(verbatim: m.name)
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.2)
                    .textCase(.uppercase)
                    .foregroundStyle(Palette.ink.opacity(0.7))
                    .lineLimit(1)
                if m.status?.isAuto == true { LiveDot().scaleEffect(0.8) }
            }
            .padding(.top, 10)
            Text(verbatim: HomeCopy.statusTitle(m))
                .font(Typography.serif(17))
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.top, 3)
            Text(verbatim: HomeCopy.ago(m.status?.since, now: snapshot.now))
                .font(.system(size: 11))
                .foregroundStyle(Palette.mute)
                .lineLimit(1)
                .padding(.top, 1)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Palette.chip.opacity(0.6)))
        .accessibilityElement(children: .combine)
    }

    private var seat: some View {
        ShareLink(item: HomeCopy.inviteURL(snapshot), message: Text(verbatim: HomeCopy.shareMessage(snapshot)),
                      preview: ShareInvite.preview(code: InviteCode.display(snapshot.inviteCode))) {
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(Palette.chip))
                Spacer(minLength: 10)
                Text("Birini çağır")
                    .font(Typography.serif(15))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(verbatim: String(localized: "\(snapshot.capacity - snapshot.members.count) yer var"))
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.mute)
                    .padding(.top, 1)
            }
            .padding(11)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Palette.ink.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [3, 4])))
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(TilePressStyle())
    }
}

/// Before anyone joins: who we're waiting for, the key, and one big way to send it.
struct InviteTile: View {
    let snapshot: CornerSnapshot
    @State private var copied = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    TileCaption("Davet")
                    Text(verbatim: HomeCopy.waitingTitle(snapshot))
                        .font(Typography.serif(27))
                        .tracking(-0.5)
                        .foregroundStyle(Palette.ink)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 8)
                ThreadMark(snapshot.kind.figure, writesIn: false, width: 2.2)
                    .frame(width: 100, height: 48)
            }
            Text(snapshot.kind == .crew ? "Anahtarı gruba gönder; katılan herkes burada belirir."
                                        : "Anahtarı gönder; katıldığı an burada belirecek.")
                .font(.system(size: 13.5))
                .foregroundStyle(Palette.mute)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
            Button {
                #if canImport(UIKit)
                UIPasteboard.general.string = InviteCode.display(snapshot.inviteCode)
                #endif
                copied += 1
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Anahtar").font(.system(size: 10, weight: .semibold)).tracking(1.5).textCase(.uppercase)
                            .foregroundStyle(Palette.mute)
                        Text(verbatim: InviteCode.display(snapshot.inviteCode))
                            .font(Typography.serif(27))
                            .tracking(2.6)
                            .foregroundStyle(Palette.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    Spacer()
                    Image(systemName: copied > 0 ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(Palette.ink.opacity(0.85))
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 40, height: 40)
                }
                .padding(.leading, 14)
                .padding(.trailing, 6)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Palette.chip.opacity(0.7)))
            }
            .buttonStyle(TilePressStyle())
            .accessibilityLabel(Text("Anahtarı kopyala"))
            .sensoryFeedback(.success, trigger: copied)
            .padding(.top, 16)
            ShareLink(item: HomeCopy.inviteURL(snapshot), message: Text(verbatim: HomeCopy.shareMessage(snapshot)),
                      preview: ShareInvite.preview(code: InviteCode.display(snapshot.inviteCode))) {
                HStack(spacing: 8) {
                    Text("Davet et")
                    Image(systemName: "arrow.up.right").font(.system(size: 13, weight: .medium))
                }
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Palette.background)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(Capsule().fill(Palette.ink))
            }
            .buttonStyle(TilePressStyle())
            .padding(.top, 10)
        }
        .tile(padding: 18, glow: 0.8, glowAt: .topLeading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Small tiles

/// Shared frame of the small tiles: caption top-left, a drawing top-right, the content at the bottom.
struct InfoTile<Main: View>: View {
    let caption: String
    var art: TrackerArt.Motif?
    var glow: Double = 0
    var glowAt: UnitPoint = .topTrailing
    @ViewBuilder let main: Main

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 6) {
                TileCaption(caption, lines: 2)
                Spacer(minLength: 4)
                if let art {
                    TrackerArt(art, isLit: true)
                        .frame(width: 40, height: 28)
                        .padding(.top, -4)
                }
            }
            Spacer(minLength: 6)
            main
        }
        .tile(glow: glow, glowAt: glowAt)
    }
}

/// A big serif number with its unit ("411 gün").
struct BigNumber: View {
    let number: String
    var unit: String?
    var size: CGFloat = 44

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(verbatim: number)
                .font(Typography.serif(size))
                .tracking(-size * 0.03)
                .foregroundStyle(Palette.ink)
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            if let unit {
                Text(verbatim: unit).font(.system(size: 13)).foregroundStyle(Palette.mute)
            }
        }
    }
}

/// Me: my status, tap to change it.
struct MeTile: View {
    let member: CornerSnapshot.Member?
    let now: Date
    let wide: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 7) {
                    TileCaption("Sen")
                    if member?.status?.isAuto == true { LiveDot() }
                    Spacer(minLength: 0)
                    TileChip(member?.status == nil ? "Seç" : "Değiştir")
                        .padding(.top, -6)
                        .padding(.trailing, -6)
                }
                Spacer(minLength: 4)
                Group {
                    if member?.status == nil {
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .regular))
                            .foregroundStyle(Palette.ink)
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(Palette.chip))
                    } else {
                        StatusLook.icon(member?.status?.state).view
                    }
                }
                .frame(height: 40, alignment: .leading)
                .id(member?.status?.state)
                .transition(.blurReplace)
                Text(verbatim: member?.status == nil ? String(localized: "Durum seç") : HomeCopy.statusTitle(member))
                    .font(Typography.serif(23))
                    .tracking(-0.4)
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.top, 10)
                Text(verbatim: detail)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Palette.mute)
                    .lineLimit(1)
                    .padding(.top, 2)
            }
            .tile()
        }
        .buttonStyle(TilePressStyle())
        .animation(Motion.ease(0.5), value: member?.status?.state)
        .accessibilityLabel(Text("Durumun: \(HomeCopy.statusTitle(member)). Değiştir"))
    }

    private var detail: String {
        guard let s = member?.status else { return String(localized: "herkes görsün") }
        let since = HomeCopy.duration(since: s.since, now: now)
        return s.isAuto ? String(localized: "otomatik · \(since)") : since
    }
}

/// The heart: tap = özledim / dürt / herkesi çağır, hold = kalp atışı (not for groups).
struct HeartTile: View {
    let snapshot: CornerSnapshot
    let wide: Bool
    let onSend: (_ heartbeat: Bool) -> Void

    @State private var pressStart: Date?
    @State private var holdArmed = false
    @State private var isPressing = false
    @State private var sent: (text: String, at: Date)?
    @State private var sends = 0
    @Environment(\.neonTint) private var tint

    private var canHold: Bool { snapshot.kind != .crew }

    /// Their latest nudge to me, if it's fresh enough to still mean something.
    private var incoming: CornerSnapshot.Nudge? {
        guard let n = snapshot.lastNudge, n.from != snapshot.me,
              snapshot.now.timeIntervalSince(n.at) < 12 * 3600 else { return nil }
        return n
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if let n = incoming, let from = snapshot.member(n.from) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: HomeCopy.nudgeLine(n, from: HomeCopy.first(from.name)))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Palette.ink.opacity(0.85))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text(verbatim: HomeCopy.ago(n.at, now: snapshot.now))
                            .font(.system(size: 11))
                            .foregroundStyle(Palette.mute)
                    }
                } else {
                    TileCaption(canHold ? "Kalp" : "Çağrı")
                }
            }
            .id(incoming?.at)
            .transition(.opacity)
            Spacer(minLength: 0)
            Text(verbatim: HomeCopy.heartVerb(snapshot.kind))
                .font(Typography.serif(snapshot.kind == .crew ? 19 : 21))
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(verbatim: sent?.text ?? (holdArmed ? String(localized: "bırak, kalbin gitsin") : HomeCopy.heartHint(snapshot.kind)))
                .font(.system(size: 11.5))
                .foregroundStyle(sent == nil && !holdArmed ? Palette.mute : tint.mark.color)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .contentTransition(.opacity)
                .padding(.top, 2)
        }
        .overlay {
            ThreadMark(snapshot.kind.figure, writesIn: false, width: 2.4, respondsToTouch: true)
                .frame(height: 60)
                .padding(.horizontal, -4)
                // the figure's tail runs left; nudge it so the heart itself sits in the middle
                .offset(x: 14, y: -14)
                .scaleEffect(isPressing ? (holdArmed ? 1.06 : 0.97) : 1)
                .animation(Motion.ease(holdArmed ? 0.9 : 0.3), value: isPressing)
                .animation(Motion.ease(0.9), value: holdArmed)
                .allowsHitTesting(false)
        }
        .tile(glow: glowAmount, glowAt: .center)
        .contentShape(RoundedRectangle(cornerRadius: Tile.radius, style: .continuous))
        // one gesture for both: a short touch = özledim, holding = kalp atışı. Scrolling sends nothing.
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if pressStart == nil {
                        pressStart = Date()
                        isPressing = true
                        armHoldLater()
                    }
                    if abs(value.translation.width) > 12 || abs(value.translation.height) > 12 { cancelPress() }
                }
                .onEnded { value in
                    defer { cancelPress() }
                    guard pressStart != nil, abs(value.translation.width) < 12, abs(value.translation.height) < 12 else { return }
                    send(heartbeat: canHold && holdArmed)
                }
        )
        .sensoryFeedback(.impact(weight: .light), trigger: sends)
        .animation(Motion.ease(0.5), value: sent?.at)
        .animation(Motion.ease(0.5), value: holdArmed)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: HomeCopy.heartVerb(snapshot.kind)))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { send(heartbeat: false) }
        .accessibilityAction(named: Text("Kalp atışı gönder")) { if canHold { send(heartbeat: true) } }
    }

    private var glowAmount: Double {
        if holdArmed { return 1 }
        if sent != nil { return 0.9 }
        if let n = incoming, snapshot.now.timeIntervalSince(n.at) < 15 * 60 { return 0.85 }
        return isPressing ? 0.6 : 0.35
    }

    private func armHoldLater() {
        guard canHold else { return }
        let started = pressStart
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(550))
            guard pressStart == started, pressStart != nil else { return }
            holdArmed = true
            Haptics.heartbeat()
        }
    }

    private func cancelPress() {
        pressStart = nil
        isPressing = false
        holdArmed = false
    }

    private func send(heartbeat: Bool) {
        sends += 1
        onSend(heartbeat)
        let now = Date()
        sent = (HomeCopy.heartSent(snapshot.kind, heartbeat: heartbeat), now)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.4))
            if sent?.at == now { sent = nil }
        }
    }
}

/// Days together. Tap to fix the date.
struct DaysTile: View {
    let snapshot: CornerSnapshot
    let wide: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            InfoTile(caption: HomeCopy.daysCaption(snapshot.kind), art: .calendar, glow: isMilestone ? 0.8 : 0, glowAt: .bottomLeading) {
                BigNumber(number: "\(snapshot.daysTogether)", unit: String(localized: "gün"), size: wide ? 40 : 46)
                Text(verbatim: HomeCopy.daysDetail(snapshot))
                    .font(.system(size: 11.5))
                    .foregroundStyle(Palette.mute)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.top, 1)
            }
        }
        .buttonStyle(TilePressStyle())
    }

    /// Round numbers and anniversaries get a little light.
    private var isMilestone: Bool {
        let n = snapshot.daysTogether
        return n > 0 && (n % 100 == 0 || n % 365 == 0)
    }
}

/// Days until we meet. Tap for the date picker.
struct CountdownTile: View {
    let snapshot: CornerSnapshot
    let wide: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            InfoTile(caption: HomeCopy.countdownCaption(snapshot.kind), art: .hourglass,
                     glow: snapshot.daysUntilReunion == 0 ? 1 : 0, glowAt: .center) {
                if let days = snapshot.daysUntilReunion, let date = snapshot.reunion {
                    if days == 0 {
                        Text("Bugün")
                            .font(Typography.serif(wide ? 38 : 42))
                            .tracking(-1)
                            .foregroundStyle(Palette.ink)
                        Text(snapshot.kind == .love ? "kavuşma günü" : "buluşma günü")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Palette.mute)
                            .padding(.top, 1)
                    } else {
                        BigNumber(number: "\(days)", unit: String(localized: "gün"), size: wide ? 40 : 46)
                        Text(verbatim: date.formatted(.dateTime.day().month(.wide).weekday(.wide).locale(Locale(identifier: "tr_TR"))))
                            .font(.system(size: 11.5))
                            .foregroundStyle(Palette.mute)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .padding(.top, 1)
                    }
                } else {
                    Text("Tarih seç")
                        .font(Typography.serif(21))
                        .foregroundStyle(Palette.ink)
                    Text("geri sayım başlasın")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Palette.mute)
                        .padding(.top, 2)
                    TileChip("Seç", systemImage: "calendar")
                        .padding(.top, 10)
                }
            }
        }
        .buttonStyle(TilePressStyle())
    }
}

/// "Kim önde" trackers: tap = +1 for me, hold = −1. Me first, then the other (in a group, the leader).
struct VersusTile: View {
    let tracker: CornerSnapshot.TrackerState
    let snapshot: CornerSnapshot
    let wide: Bool
    let onBump: (Int) -> Void
    @State private var pops = 0
    @State private var minus = 0

    private var mine: Int { tracker.count(for: snapshot.me) }
    private var rival: (name: String, count: Int)? {
        snapshot.others.map { (name: HomeCopy.first($0.name), count: tracker.count(for: $0.id)) }.max { $0.count < $1.count }
    }

    var body: some View {
        InfoTile(caption: tracker.title, art: TrackerArt.motif(for: tracker.tracker),
                 glow: iLead ? 0.55 : 0, glowAt: .bottomLeading) {
            if wide {
                HStack(alignment: .bottom) {
                    score
                    Spacer(minLength: 12)
                    VStack(alignment: .trailing, spacing: 4) {
                        standingLine
                        hint
                    }
                    .padding(.bottom, 6)
                }
            } else {
                score
                standingLine.padding(.top, 2)
                hint.padding(.top, 4)
            }
        }
        .onTapGesture {
            pops += 1
            onBump(1)
        }
        .onLongPressGesture(minimumDuration: 0.5) {
            guard mine > 0 else { return }
            minus += 1
            onBump(-1)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: pops)
        .sensoryFeedback(.impact(weight: .medium, intensity: 0.6), trigger: minus)
        .animation(Motion.ease(0.45), value: mine)
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: Text("Bir ekle")) { onBump(1) }
        .accessibilityAction(named: Text("Bir çıkar")) { if mine > 0 { onBump(-1) } }
    }

    private var score: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            number(mine)
                .overlay(alignment: .topTrailing) { plusOne }
            Text(verbatim: "·")
                .font(Typography.serif(28))
                .foregroundStyle(Palette.faint)
            number(rival?.count ?? 0)
                .opacity(rival == nil ? 0.4 : 1)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    private var standingLine: some View {
        HStack(spacing: 5) {
            if iLead { SelectionDot(isOn: true).scaleEffect(0.75) }
            Text(verbatim: standing)
                .font(.system(size: 11.5))
                .foregroundStyle(iLead ? Palette.ink.opacity(0.85) : Palette.mute)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    private var hint: some View {
        Text("dokun +1 · basılı tut −1")
            .font(.system(size: 10))
            .foregroundStyle(Palette.faint)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    private var iLead: Bool { mine > (rival?.count ?? 0) }

    /// "Sen öndesin", "Ece önde", "Berabere".
    private var standing: String {
        guard let rival else { return String(localized: "Sen") }
        if mine == rival.count { return mine == 0 ? String(localized: "Sen · \(rival.name)") : String(localized: "Berabere") }
        return iLead ? String(localized: "Sen öndesin") : String(localized: "\(rival.name) önde")
    }

    private func number(_ count: Int) -> some View {
        Text(verbatim: "\(count)")
            .font(Typography.serif(38))
            .tracking(-0.9)
            .foregroundStyle(Palette.ink)
            .contentTransition(.numericText(value: Double(count)))
    }

    /// A small "+1" that drifts up and fades after each tap.
    private var plusOne: some View {
        Text(verbatim: "+1")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Palette.ink)
            .keyframeAnimator(initialValue: PopValue(), trigger: pops) { content, v in
                content.opacity(v.opacity).offset(x: 14, y: v.y)
            } keyframes: { _ in
                KeyframeTrack(\.opacity) {
                    LinearKeyframe(0.9, duration: 0.08)
                    LinearKeyframe(0.9, duration: 0.25)
                    CubicKeyframe(0, duration: 0.5)
                }
                KeyframeTrack(\.y) {
                    LinearKeyframe(0, duration: 0.01)
                    CubicKeyframe(-22, duration: 0.82)
                }
            }
            .allowsHitTesting(false)
    }

    private struct PopValue { var opacity: Double = 0; var y: CGFloat = 0 }
}

/// The distance between us (only the km is ever shared). One tap turns sharing on.
struct DistanceTile: View {
    let snapshot: CornerSnapshot
    let wide: Bool
    let onShare: () -> Void
    @AppStorage(SharedSettings.shareDistanceKey) private var sharing = false

    var body: some View {
        InfoTile(caption: String(localized: "Aranızda"), art: .pins) {
            if let km = snapshot.partner?.km {
                if km < 0.3 {
                    Text("Yan yana").font(Typography.serif(wide ? 32 : 34)).tracking(-0.8).foregroundStyle(Palette.ink)
                    Text("aynı yerdesiniz").font(.system(size: 11.5)).foregroundStyle(Palette.mute).padding(.top, 1)
                } else {
                    BigNumber(number: HomeCopy.km(km), unit: "km", size: wide ? 40 : 44)
                    Text("kuş uçuşu").font(.system(size: 11.5)).foregroundStyle(Palette.mute).padding(.top, 1)
                }
            } else if !sharing {
                Text("Konum kapalı")
                    .font(Typography.serif(19))
                    .foregroundStyle(Palette.ink)
                Text("sadece km görünür")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Palette.mute)
                    .padding(.top, 2)
                Button(action: onShare) { TileChip("Paylaş", isProminent: true) }
                    .buttonStyle(TilePressStyle())
                    .padding(.top, 10)
            } else {
                Text("Bekleniyor")
                    .font(Typography.serif(19))
                    .foregroundStyle(Palette.ink)
                Text(verbatim: String(localized: "\(snapshot.partner?.name ?? "o") henüz paylaşmadı"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(Palette.mute)
                    .lineLimit(2)
                    .padding(.top, 2)
            }
        }
    }
}

/// Today's steps, me and them. One tap turns sharing on.
struct StepsTile: View {
    let snapshot: CornerSnapshot
    let wide: Bool
    let onShare: () -> Void
    @AppStorage(SharedSettings.shareStepsKey) private var sharing = false

    private var theirs: (name: String, steps: Int?)? {
        snapshot.others.map { (name: HomeCopy.first($0.name), steps: $0.status?.steps) }.max { ($0.steps ?? -1) < ($1.steps ?? -1) }
    }

    var body: some View {
        InfoTile(caption: String(localized: "Bugün adım"), art: .footsteps) {
            if !sharing && snapshot.myself?.status?.steps == nil {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Kim çok yürüdü?")
                            .font(Typography.serif(19))
                            .foregroundStyle(Palette.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text("bugünkü adımların görünür")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Palette.mute)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if !wide {
                            Button(action: onShare) { TileChip("Paylaş", isProminent: true) }
                                .buttonStyle(TilePressStyle())
                                .padding(.top, 8)
                        }
                    }
                    if wide {
                        Spacer(minLength: 8)
                        Button(action: onShare) { TileChip("Paylaş", isProminent: true) }
                            .buttonStyle(TilePressStyle())
                    }
                }
            } else if wide {
                HStack(spacing: 28) {
                    column(String(localized: "Sen"), snapshot.myself?.status?.steps, showShare: !sharing)
                    if let theirs { column(theirs.name, theirs.steps, showShare: false) }
                    Spacer(minLength: 0)
                }
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    line(String(localized: "Sen"), snapshot.myself?.status?.steps, showShare: !sharing)
                    if let theirs { line(theirs.name, theirs.steps, showShare: false) }
                }
            }
        }
    }

    private func column(_ name: String, _ steps: Int?, showShare: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if showShare && steps == nil {
                Button(action: onShare) { TileChip("Paylaş", isProminent: true) }
                    .buttonStyle(TilePressStyle())
                    .padding(.bottom, 4)
            } else {
                Text(verbatim: steps.map(HomeCopy.steps) ?? "–")
                    .font(Typography.serif(30))
                    .tracking(-0.6)
                    .foregroundStyle(Palette.ink.opacity(steps == nil ? 0.4 : 1))
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            Text(verbatim: name).font(.system(size: 11.5)).foregroundStyle(Palette.mute).lineLimit(1)
        }
    }

    private func line(_ name: String, _ steps: Int?, showShare: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: name)
                .font(.system(size: 11.5))
                .foregroundStyle(Palette.mute)
                .lineLimit(1)
                .frame(width: 46, alignment: .leading)
            if showShare && steps == nil {
                Button(action: onShare) { TileChip("Paylaş", isProminent: true) }
                    .buttonStyle(TilePressStyle())
            } else {
                Text(verbatim: steps.map(HomeCopy.steps) ?? "–")
                    .font(Typography.serif(24))
                    .tracking(-0.5)
                    .foregroundStyle(Palette.ink.opacity(steps == nil ? 0.4 : 1))
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
    }
}
#endif
