#if os(iOS)
import SeniCloud
import SeniCore
import SeniDesign
import SwiftUI

/// The corner, after onboarding. Top to bottom:
///   names + days together
///   the other person, big (their drawing, their status, how long, how far)
///   me, one quiet line with "Değiştir"
///   the heart: tap to say "özledim" (dürt / herkesi çağır)
///   the contact sheet of trackers, live
/// Waiting for the other person: the key and a share button take their place.
public struct HomeView: View {
    @Bindable var model: CornerModel
    @State private var showsStatusPicker = false
    @State private var showsSettings = false
    @State private var reunionPicker = false
    @State private var sentBeat = 0
    @State private var pressStart: Date?
    @Environment(\.scenePhase) private var scenePhase

    public init(model: CornerModel) { self.model = model }

    public var body: some View {
        ZStack {
            SeniBackground()
            if let snap = model.snapshot {
                content(snap)
            } else {
                ProgressView().tint(Palette.mute)
            }
            Grain()
        }
        .environment(\.neonTint, model.kind.tint)
        .preferredColorScheme(.dark)
        .onAppear { model.startLive() }
        .onDisappear { model.stopLive() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.startLive() } else { model.stopLive() }
        }
        .sheet(isPresented: $showsStatusPicker) {
            StatusPicker(current: model.snapshot?.myself?.status?.state) { state in
                Task { await model.setStatus(state) }
            }
            .environment(\.neonTint, model.kind.tint)
        }
        .sheet(isPresented: $showsSettings) {
            SettingsView(model: model)
                .environment(\.neonTint, model.kind.tint)
        }
        .sheet(isPresented: $reunionPicker) {
            DatePickSheet(title: reunionTitle, date: model.snapshot?.reunion ?? Date().addingTimeInterval(14 * 86400),
                          range: Date()...Date().addingTimeInterval(5 * 365 * 86400),
                          onClear: model.snapshot?.reunion == nil ? nil : { Task { await model.setReunion(nil) } }) { date in
                Task { await model.setReunion(date) }
            }
        }
    }

    private var reunionTitle: LocalizedStringKey {
        model.kind == .love ? "Kavuşma günü" : "Buluşma günü"
    }

    // MARK: Layout

    private func content(_ snap: CornerSnapshot) -> some View {
        VStack(spacing: 0) {
            topBar
                .padding(.horizontal, 28)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    header(snap)
                        .rise(0)
                    if snap.isWaitingForOthers {
                        WaitingBlock(snapshot: snap)
                            .padding(.top, 34)
                            .rise(1)
                    } else if snap.kind == .crew {
                        CrewStrip(snapshot: snap)
                            .padding(.top, 30)
                            .rise(1)
                    } else if let partner = snap.partner {
                        PartnerBlock(member: partner, now: snap.now)
                            .padding(.top, 30)
                            .rise(1)
                    }
                    meLine(snap)
                        .padding(.top, 26)
                        .rise(2)
                    if !snap.isWaitingForOthers {
                        heart(snap)
                            .padding(.top, 18)
                            .rise(3)
                    }
                    if !snap.trackers.isEmpty {
                        TrackerSheet(snapshot: snap, onBump: { id, delta in Task { await model.bump(id, delta: delta) } },
                                     onPickReunion: { reunionPicker = true })
                            .padding(.top, 26)
                            .rise(4)
                    }
                    Spacer(minLength: 40)
                }
                .padding(.horizontal, 28)
            }
            .refreshable { await model.refresh() }
        }
        .overlay(alignment: .bottom) {
            if let notice = model.notice {
                Text(verbatim: notice)
                    .font(Typography.small)
                    .foregroundStyle(Palette.ink)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(Palette.surface.opacity(0.95)))
                    .padding(.bottom, 24)
                    .transition(.opacity.combined(with: .offset(y: 8)))
            }
        }
    }

    private var topBar: some View {
        HStack {
            Button { showsSettings = true } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 16, weight: .light))
                    .foregroundStyle(Palette.mute)
                    .frame(width: 44, height: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(Text("Ayarlar"))
            Spacer()
            Wordmark(size: 21)
        }
        .frame(height: 44)
    }

    private func header(_ snap: CornerSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: HomeCopy.title(snap))
                .displayStyle(40)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
            Text(verbatim: HomeCopy.daysLine(snap))
                .font(Typography.body)
                .foregroundStyle(Palette.mute)
                .contentTransition(.numericText())
        }
        .padding(.top, 10)
    }

    private func meLine(_ snap: CornerSnapshot) -> some View {
        let status = snap.myself?.status
        return Button { showsStatusPicker = true } label: {
            HStack(spacing: 14) {
                StatusLook.icon(status?.state).view
                    .frame(width: 44)
                    .opacity(0.9)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Sen").captionStyle()
                    HStack(spacing: 6) {
                        Text(verbatim: StatusLook.title(status?.state))
                            .font(Typography.serif(19))
                            .foregroundStyle(Palette.ink)
                        if status?.isAuto == true {
                            Text("otomatik").font(.system(size: 12)).foregroundStyle(Palette.mute)
                        }
                    }
                }
                Spacer()
                Text("Değiştir")
                    .font(Typography.small)
                    .foregroundStyle(Palette.ink)
                    .padding(.bottom, 3)
                    .overlay(alignment: .bottom) { Rectangle().fill(Palette.hairline).frame(height: 1) }
            }
            .padding(.vertical, 14)
            .overlay(alignment: .top) { Hairline() }
            .overlay(alignment: .bottom) { Hairline() }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }

    private func heart(_ snap: CornerSnapshot) -> some View {
        VStack(spacing: 6) {
            ThreadMark(snap.kind.figure, writesIn: false, width: 3.6, respondsToTouch: true)
                .frame(height: 120)
                .padding(.horizontal, -28)
                // one gesture for both: a short touch = özledim, holding = kalp atışı.
                // Moving the finger (scrolling) sends nothing.
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in if pressStart == nil { pressStart = Date() } }
                        .onEnded { value in
                            defer { pressStart = nil }
                            guard let start = pressStart,
                                  abs(value.translation.width) < 12, abs(value.translation.height) < 12 else { return }
                            let held = Date().timeIntervalSince(start) >= 0.55
                            sentBeat += 1
                            if held { Haptics.heartbeat() }
                            Task { await model.sendNudge(heartbeat: held) }
                        }
                )
                .keyframeAnimator(initialValue: CGFloat(1), trigger: model.receivedBeat) { content, scale in
                    content.scaleEffect(scale)
                } keyframes: { _ in
                    KeyframeTrack {
                        CubicKeyframe(1.06, duration: 0.12)
                        CubicKeyframe(0.99, duration: 0.14)
                        CubicKeyframe(1.03, duration: 0.12)
                        CubicKeyframe(1, duration: 0.45)
                    }
                }
            Text(verbatim: HomeCopy.heartHint(snap.kind))
                .font(Typography.small)
                .foregroundStyle(Palette.mute)
                .multilineTextAlignment(.center)
            if let nudge = snap.lastNudge, let from = snap.member(nudge.from) {
                Text(verbatim: HomeCopy.lastNudge(nudge, from: from.name, now: snap.now))
                    .font(.system(size: 12.5))
                    .foregroundStyle(Palette.ink.opacity(0.75))
                    .padding(.top, 2)
                    .id(nudge.at)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.success, trigger: model.receivedBeat)
        .onChange(of: model.receivedBeat) { _, _ in
            guard model.receivedKind == "beat" else { return }
            // their heartbeat, felt: four slow lub-dubs
            Task { @MainActor in
                for _ in 0..<4 {
                    Haptics.heartbeat()
                    try? await Task.sleep(for: .milliseconds(900))
                }
            }
        }
    }
}

// MARK: - The other person

/// The partner / best friend: their drawing, their status in big serif, since when and how far.
struct PartnerBlock: View {
    let member: CornerSnapshot.Member
    let now: Date
    @Environment(\.neonTint) private var tint

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(verbatim: member.name.uppercased(with: Locale(identifier: "tr_TR")))
                    .font(.system(size: 11, weight: .medium))
                    .tracking(2.2)
                    .foregroundStyle(Palette.ink.opacity(0.75))
                if member.status?.isAuto == true { LiveDot() }
            }
            StatusLook.icon(member.status?.state).view
                .frame(width: 170)
                .padding(.top, 14)
                .id(member.status?.state)
                .transition(.opacity.combined(with: .scale(scale: 0.97)))
            Text(verbatim: StatusLook.title(member.status?.state))
                .font(Typography.serif(52))
                .tracking(-1.3)
                .foregroundStyle(Palette.ink)
                .contentTransition(.opacity)
                .padding(.top, 10)
            Text(verbatim: HomeCopy.statusMeta(member, now: now))
                .font(Typography.body)
                .foregroundStyle(Palette.mute)
                .padding(.top, 4)
        }
        .animation(Motion.ease(0.6), value: member.status?.state)
    }
}

/// Friend group: everyone in a calm horizontal row.
struct CrewStrip: View {
    let snapshot: CornerSnapshot

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 22) {
                ForEach(snapshot.others) { m in
                    VStack(alignment: .leading, spacing: 8) {
                        StatusLook.icon(m.status?.state).view.frame(width: 96)
                        Text(verbatim: m.name)
                            .font(.system(size: 11, weight: .medium))
                            .tracking(1.6)
                            .textCase(.uppercase)
                            .foregroundStyle(Palette.ink.opacity(0.75))
                        Text(verbatim: StatusLook.title(m.status?.state))
                            .font(Typography.serif(22))
                            .foregroundStyle(Palette.ink)
                        Text(verbatim: HomeCopy.ago(m.status?.since, now: snapshot.now))
                            .font(.system(size: 12))
                            .foregroundStyle(Palette.mute)
                    }
                    .frame(width: 112, alignment: .leading)
                }
                if !snapshot.isFull {
                    InviteMore(snapshot: snapshot).frame(width: 112, alignment: .leading)
                }
            }
            .padding(.horizontal, 28)
        }
        .padding(.horizontal, -28)
    }
}

private struct InviteMore: View {
    let snapshot: CornerSnapshot
    var body: some View {
        ShareLink(item: HomeCopy.inviteURL(snapshot), message: Text(verbatim: HomeCopy.shareMessage(snapshot))) {
            VStack(alignment: .leading, spacing: 8) {
                StatusIcon.waiting.view.frame(width: 96)
                Text("Birini çağır")
                    .font(Typography.serif(18))
                    .foregroundStyle(Palette.ink.opacity(0.7))
                Text(verbatim: "\(snapshot.capacity - snapshot.members.count) yer var")
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.mute)
            }
        }
        .buttonStyle(PressStyle())
    }
}

/// Before anyone joins: the key, big, and a way to send it.
struct WaitingBlock: View {
    let snapshot: CornerSnapshot
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            StatusIcon.waiting.view.frame(width: 150)
            Text(verbatim: HomeCopy.waitingTitle(snapshot))
                .font(Typography.serif(30))
                .tracking(-0.5)
                .foregroundStyle(Palette.ink)
                .padding(.top, 14)
            Text("Anahtarı gönder; katıldığı an ışığı yanacak.")
                .font(Typography.body)
                .foregroundStyle(Palette.mute)
                .padding(.top, 6)
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Anahtar").captionStyle()
                    Text(verbatim: InviteCode.display(snapshot.inviteCode))
                        .font(Typography.serif(32))
                        .tracking(2.2)
                        .foregroundStyle(Palette.ink)
                        .textSelection(.enabled)
                }
                Spacer()
                ShareLink(item: HomeCopy.inviteURL(snapshot), message: Text(verbatim: HomeCopy.shareMessage(snapshot))) {
                    Text("Gönder")
                        .font(Typography.small)
                        .foregroundStyle(Palette.ink)
                        .padding(.bottom, 3)
                        .overlay(alignment: .bottom) { Rectangle().fill(Palette.hairline).frame(height: 1) }
                }
            }
            .padding(.vertical, 16)
            .overlay(alignment: .top) { Hairline() }
            .overlay(alignment: .bottom) { Hairline() }
            .padding(.top, 22)
        }
    }
}
#endif
