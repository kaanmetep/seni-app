#if os(iOS)
import SeniCloud
import SeniCore
import SeniDesign
import SwiftUI

/// Home: as calm as it gets. Four long, low cards, one per group (HomeGroups.swift).
///   names + today                                   [settings]
///   ┌ Şu an.     Ece yolda · 12 dk'dır             [house] ┐
///   ┌ Sayaçlar.   411 gündür birlikte                [calendar] ┐
///   ┌ Hedefler.  Spor günleri · Sen 3/7            [sunrise] ┐
///   ┌ Ligler.    Tuvalet ligi · 3 – 5               [podium] ┐
/// A card opens its group as a sheet with the tiles that used to crowd home.
public struct HomeView: View {
    @Bindable var model: CornerModel
    @State private var sheet: HomeSheet?
    /// The cards' drawings pen in only on the first appearance.
    @State private var drawn = false
    @Environment(\.scenePhase) private var scenePhase

    public init(model: CornerModel) { self.model = model }

    public var body: some View {
        ZStack {
            // no glow from the corner (Kaan 2026-12-08)
            SeniBackground(strength: 0)
            if let snap = model.snapshot {
                // home waits behind the first-run guide, and rises in when it closes
                if !isGuiding { content(snap) }
            } else {
                ProgressView().tint(Palette.mute)
            }
            Grain()
        }
        .environment(\.neonTint, model.kind.tint)
        .preferredColorScheme(.dark)
        .onAppear {
            model.startLive()
            #if DEBUG
            // `-seniOpenSettings`: opens Settings at launch, to check it on a device without tapping
            if ProcessInfo.processInfo.arguments.contains("-seniOpenSettings") { sheet = .settings }
            // `-seniArrival` (with `-seniFixture pair`): plays the "Ece geldi." moment
            if ProcessInfo.processInfo.arguments.contains("-seniArrival") { model.arrived = model.snapshot?.partner }
            // `-seniHomePage 2`: opens home on that topic
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-seniHomePage"), i + 1 < args.count,
               let raw = Int(args[i + 1]), let g = TrackerGroup(rawValue: raw) { page = g }
            #endif
        }
        .onDisappear { model.stopLive() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.startLive() } else { model.stopLive() }
        }
        // the first-run guide is not a cover sliding up over home: it *is* the screen, there from
        // the first frame (a cover could only present once home had appeared)
        .overlay {
            if let request = model.setup, request.mode == .firstRun {
                SetupGuide(request: request, snapshot: model.snapshot, pushRegistered: { model.pushRegistered }) {
                    withAnimation(Motion.ease(0.6)) { model.setup = nil }
                    Task { await checkSetup() }
                }
                .environment(\.neonTint, model.kind.tint)
                .environment(\.locale, Locale(identifier: "tr_TR"))
                .transition(.opacity)
            }
        }
        .fullScreenCover(item: reviewBinding, onDismiss: { Task { await checkSetup() } }) { request in
            SetupGuide(request: request, snapshot: model.snapshot, pushRegistered: { model.pushRegistered }) {
                model.setup = nil
            }
            .environment(\.neonTint, model.kind.tint)
            .environment(\.locale, Locale(identifier: "tr_TR"))
        }
        .fullScreenCover(item: $model.arrived) { member in
            ArrivalView(member: member, kind: model.kind) {
                model.arrived = nil
            }
            .environment(\.neonTint, model.kind.tint)
            .environment(\.locale, Locale(identifier: "tr_TR"))
        }
        #if DEBUG
        .overlay(alignment: .bottom) {
            if let label = model.devPreview {
                Button { Task { await model.devEndPreview() } } label: {
                    HStack(spacing: 8) {
                        LiveDot()
                        Text(verbatim: label).font(.system(size: 12.5, weight: .medium))
                        Text("· gerçeğe dön").font(.system(size: 12.5)).foregroundStyle(Palette.mute)
                    }
                    .foregroundStyle(Palette.ink)
                    .padding(.horizontal, 14).frame(height: 30)
                    .background(Capsule().fill(Palette.surface))
                    .overlay(Capsule().strokeBorder(Palette.hairline))
                }
                .buttonStyle(.plain)
                .padding(.bottom, 6)
            }
        }
        #endif
        .task(id: scenePhase) {
            if scenePhase == .active { await checkSetup() }
        }
        .sheet(item: $sheet) { which in
            sheetView(which)
                .environment(\.neonTint, model.kind.tint)
                .environment(\.locale, Locale(identifier: "tr_TR"))
        }
    }

    private var isGuiding: Bool { model.setup?.mode == .firstRun }

    /// Setup from Settings or the warning tile (review) still comes up as a cover over home.
    private var reviewBinding: Binding<SetupRequest?> {
        Binding(get: { model.setup?.mode == .review ? model.setup : nil },
                set: { model.setup = $0 })
    }

    /// Home's quiet warning: something that worked after setup is broken now.
    private func checkSetup() async {
        guard model.setup == nil else { return }
        let broken = await SetupModel.newlyBroken(pushRegistered: model.pushRegistered)
        withAnimation(Motion.ease(0.5)) { model.setupWarning = broken }
    }

    // MARK: Layout

    /// The topic in view.
    @State private var page: TrackerGroup = .now

    private func content(_ snap: CornerSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            header(snap)
                .padding(.horizontal, 4)
                .rise(0)
            if let warning = model.setupWarning {
                SetupWarningTile(issue: warning, snapshot: snap) {
                    model.setup = .review
                } onDismiss: {
                    withAnimation(Motion.ease(0.4)) { model.setupWarning = nil }
                    Task { await SetupModel.acceptCurrentIssues(pushRegistered: model.pushRegistered) }
                }
                .padding(.top, 12)
                .transition(.opacity.combined(with: .offset(y: -6)))
            }
            // v3 (Kaan 2026-12-10): one calm page instead of four tabs (HomeDashboard.swift)
            ScrollView(showsIndicators: false) {
                HomeDashboard(
                    snapshot: snap,
                    onStatus: { sheet = .status },
                    onSince: { sheet = .since },
                    onReunion: { sheet = .reunion },
                    onShareDistance: { Task { await model.startSharingDistance() } },
                    onShareSteps: { Task { await model.startSharingSteps() } },
                    onToggleGoal: { id in Task { await model.toggleGoalToday(id) } },
                    onBump: { id in Task { await model.bump(id, delta: 1) } },
                    onEdit: { sheet = .trackers }
                )
                .padding(.top, 18)
                .padding(.bottom, 30)
            }
            .refreshable { await model.refresh() }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .onAppear { Task { try? await Task.sleep(for: .seconds(3)); drawn = true } }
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

    /// One topic's page: its data large, its actions beside it, and at the foot a quiet way
    /// into everything in it (adding, editing). Scrolls only if it must.
    private func topic(_ group: TrackerGroup, _ snap: CornerSnapshot) -> some View {
        GeometryReader { geo in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    switch group {
                    case .now:
                        NowPage(snapshot: snap) { sheet = .status }
                    case .numbers:
                        NumbersPage(snapshot: snap, onSince: { sheet = .since }, onReunion: { sheet = .reunion })
                    case .goals:
                        GoalsSection(snapshot: snap, onToggle: { id in Task { await model.toggleGoalToday(id) } },
                                     onAdd: { sheet = .trackers })
                            .padding(.top, 20)
                    case .leagues:
                        LeaguesSection(snapshot: snap, onBump: { id in Task { await model.bump(id, delta: 1) } },
                                       onAdd: { sheet = .trackers })
                            .padding(.top, 20)
                    }
                    if group != .now {
                        Spacer(minLength: 36)
                        Button { sheet = .group(group) } label: {
                            HStack(spacing: 4) {
                                Text(group == .numbers ? "Tüm sayılar" : group == .goals ? "Hedefleri düzenle" : "Ligleri düzenle")
                                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                            }
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Palette.faint)
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 24)
                .frame(minHeight: geo.size.height, alignment: .top)
            }
            .refreshable { await model.refresh() }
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
    private func sheetView(_ which: HomeSheet) -> some View {
        if case .group(let g) = which {
            GroupDetailSheet(group: g, model: model)
        } else {
            HomeSheetContent(which: which, model: model)
        }
    }
}

/// The small sheets (status, dates, trackers, settings), shared by home and the group pages.
struct HomeSheetContent: View {
    let which: HomeSheet
    @Bindable var model: CornerModel

    private var reunionTitle: LocalizedStringKey {
        model.kind == .love ? "Kavuşma günü" : "Buluşma günü"
    }

    var body: some View {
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
        case .group:
            EmptyView()
        }
    }
}

enum HomeSheet: Identifiable, Hashable {
    case status, settings, reunion, since, trackers
    case group(TrackerGroup)
    var id: String {
        switch self {
        case .group(let g): "group-\(g.rawValue)"
        default: "\(self)"
        }
    }
}

enum HomeCell: Hashable {
    case me, heart, days, countdown, versus(String), distance, steps, goal(String)
}
#endif
