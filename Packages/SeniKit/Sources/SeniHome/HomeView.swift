#if os(iOS)
import SeniCloud
import SeniCore
import SeniDesign
import SwiftUI

/// Home: a compact bento of soft tiles, everything one tap away.
///   names + today                                   [settings]
///   ┌──────────── the other person (or the group, or the invite) ────────────┐
///   ┌──── me: status, tap to change ────┐ ┌──── the heart: tap / hold ────┐
///   ┌──── days together ────┐ ┌──── countdown, tap for the date ────┐
///   ┌──── trackers: tap +1, hold −1 · distance · steps ────┐ …
///   ┌──────────── edit trackers ────────────┐
/// Small tiles pair up in order; a lone one at the end becomes a wide tile.
public struct HomeView: View {
    @Bindable var model: CornerModel
    @State private var sheet: HomeSheet?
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
        .sheet(isPresented: $model.asksForNotifications) {
            NotificationPrimer(snapshot: model.snapshot) { model.onAllowNotifications?() }
                .environment(\.neonTint, model.kind.tint)
        }
        .sheet(item: $sheet) { which in
            sheetView(which)
                .environment(\.neonTint, model.kind.tint)
                .environment(\.locale, Locale(identifier: "tr_TR"))
        }
    }

    // MARK: Layout

    private func content(_ snap: CornerSnapshot) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: Tile.gap) {
                header(snap)
                    .padding(.horizontal, 4)
                    .padding(.bottom, 8)
                    .rise(0)
                hero(snap)
                    .rise(1)
                ForEach(Array(rows(snap).enumerated()), id: \.offset) { index, row in
                    rowView(row, snap: snap)
                        .rise(2 + index)
                }
                editTrackersTile(snap)
                    .rise(3 + rows(snap).count)
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 36)
        }
        .refreshable { await model.refresh() }
        // content scrolling up fades out under the status bar instead of colliding with the clock
        .overlay(alignment: .top) {
            GeometryReader { geo in
                LinearGradient(colors: [Palette.background, Palette.background.opacity(0.85), Palette.background.opacity(0)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: geo.safeAreaInsets.top + 14)
                    .offset(y: -geo.safeAreaInsets.top)
            }
            .allowsHitTesting(false)
        }
        .overlay(alignment: .bottom) {
            if let notice = model.notice {
                Text(verbatim: notice)
                    .font(Typography.small)
                    .foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(TileSurface(radius: 22))
                    .padding(.horizontal, 24)
                    .padding(.bottom, 20)
                    .transition(.opacity.combined(with: .offset(y: 8)))
            }
        }
    }

    private func header(_ snap: CornerSnapshot) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: HomeCopy.title(snap))
                    .font(Typography.serif(27))
                    .tracking(-0.6)
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                Text(verbatim: HomeCopy.today())
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.mute)
            }
            Spacer(minLength: 0)
            RoundIconButton("gearshape", label: "Ayarlar") { sheet = .settings }
        }
        .frame(minHeight: 52)
    }

    @ViewBuilder
    private func hero(_ snap: CornerSnapshot) -> some View {
        if snap.isWaitingForOthers {
            InviteTile(snapshot: snap)
        } else if snap.kind == .crew {
            CrewTile(snapshot: snap)
        } else if let partner = snap.partner {
            PartnerTile(member: partner, now: snap.now)
        }
    }

    // MARK: Bento

    /// The small tiles, in reading order.
    private func cells(_ snap: CornerSnapshot) -> [HomeCell] {
        var cells: [HomeCell] = [.me]
        if !snap.isWaitingForOthers { cells.append(.heart) }
        cells.append(.days)
        let hasCountdown = snap.trackers.contains { $0.style == .daysUntil } || snap.reunion != nil
        if hasCountdown { cells.append(.countdown) }
        for t in snap.trackers {
            switch t.style {
            case .versus: cells.append(.versus(t.id))
            case .distance: if !snap.isWaitingForOthers { cells.append(.distance) }
            case .steps: cells.append(.steps)
            case .daysSince, .daysUntil: break
            }
        }
        return cells
    }

    private struct Row { var cells: [HomeCell] }

    private func rows(_ snap: CornerSnapshot) -> [Row] {
        let all = cells(snap)
        return stride(from: 0, to: all.count, by: 2).map { i in Row(cells: Array(all[i..<min(i + 2, all.count)])) }
    }

    @ViewBuilder
    private func rowView(_ row: Row, snap: CornerSnapshot) -> some View {
        if row.cells.count == 2 {
            HStack(spacing: Tile.gap) {
                cellView(row.cells[0], snap: snap, wide: false)
                cellView(row.cells[1], snap: snap, wide: false)
            }
            .frame(height: 162)
        } else if let only = row.cells.first {
            cellView(only, snap: snap, wide: true)
                .frame(height: 118)
        }
    }

    @ViewBuilder
    private func cellView(_ cell: HomeCell, snap: CornerSnapshot, wide: Bool) -> some View {
        switch cell {
        case .me:
            MeTile(member: snap.myself, now: snap.now, wide: wide) { sheet = .status }
        case .heart:
            HeartTile(snapshot: snap, wide: wide) { held in Task { await model.sendNudge(heartbeat: held) } }
                .keyframeAnimator(initialValue: CGFloat(1), trigger: model.receivedBeat) { content, scale in
                    content.scaleEffect(scale)
                } keyframes: { _ in
                    KeyframeTrack {
                        CubicKeyframe(1.025, duration: 0.14)
                        CubicKeyframe(0.995, duration: 0.14)
                        CubicKeyframe(1.012, duration: 0.12)
                        CubicKeyframe(1, duration: 0.45)
                    }
                }
        case .days:
            DaysTile(snapshot: snap, wide: wide) { sheet = .since }
        case .countdown:
            CountdownTile(snapshot: snap, wide: wide) { sheet = .reunion }
        case .versus(let id):
            if let t = snap.trackers.first(where: { $0.id == id }) {
                VersusTile(tracker: t, snapshot: snap, wide: wide) { delta in Task { await model.bump(id, delta: delta) } }
            }
        case .distance:
            DistanceTile(snapshot: snap, wide: wide) { Task { await model.startSharingDistance() } }
        case .steps:
            StepsTile(snapshot: snap, wide: wide) { Task { await model.startSharingSteps() } }
        }
    }

    private func editTrackersTile(_ snap: CornerSnapshot) -> some View {
        Button { sheet = .trackers } label: {
            HStack(spacing: 14) {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Palette.chip))
                VStack(alignment: .leading, spacing: 2) {
                    Text(snap.trackers.isEmpty ? "Sayaç ekle" : "Sayaçları düzenle")
                        .font(Typography.serif(17))
                        .foregroundStyle(Palette.ink)
                    Text("Tuvalet ligi, kahve, kim geç kaldı…")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.mute)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Palette.faint)
            }
            .tile(padding: 14, radius: 22)
            .fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(TilePressStyle())
    }

    // MARK: Sheets

    private var reunionTitle: LocalizedStringKey {
        model.kind == .love ? "Kavuşma günü" : "Buluşma günü"
    }

    @ViewBuilder
    private func sheetView(_ which: HomeSheet) -> some View {
        switch which {
        case .status:
            StatusPicker(current: model.snapshot?.myself?.status?.state) { state in
                Task { await model.setStatus(state) }
            }
        case .settings:
            SettingsView(model: model)
        case .reunion:
            DatePickSheet(title: reunionTitle, mode: .future,
                          date: model.snapshot?.reunion ?? Date().addingTimeInterval(14 * 86400),
                          range: Calendar.current.startOfDay(for: Date())...Date().addingTimeInterval(5 * 365 * 86400),
                          onClear: model.snapshot?.reunion == nil ? nil : { Task { await model.setReunion(nil) } }) { date in
                Task { await model.setReunion(date) }
            }
        case .since:
            DatePickSheet(title: "Ne zamandan beri", mode: .past, date: model.snapshot?.since ?? Date(),
                          range: Date(timeIntervalSince1970: 0)...Date()) { date in
                Task { await model.setSince(date) }
            }
        case .trackers:
            if let snap = model.snapshot {
                TrackerEditor(snapshot: snap) { list in Task { await model.setTrackers(list) } }
            }
        }
    }
}

enum HomeSheet: String, Identifiable {
    case status, settings, reunion, since, trackers
    var id: String { rawValue }
}

enum HomeCell: Hashable {
    case me, heart, days, countdown, versus(String), distance, steps
}
#endif
