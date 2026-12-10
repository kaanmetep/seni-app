#if os(iOS)
import SeniCloud
import SeniCore
import SeniDesign
import SeniPresence
import SwiftUI

/// What opens the guide: right after sign-up (everything picked under "Şu an."), from the 21:00
/// "Evde misin?" reminder (straight to home), or from Settings (the summary, to check and fix).
public struct SetupRequest: Identifiable, Equatable {
    public let id = UUID()
    public let shares: Set<LiveShare>
    public let mode: SetupModel.Mode
    public let startAt: SetupStep?

    public init(shares: Set<LiveShare>, mode: SetupModel.Mode = .firstRun, startAt: SetupStep? = nil) {
        self.shares = shares
        self.mode = mode
        self.startAt = startAt
    }

    /// From Settings: what was picked in onboarding, or everything if nothing was ever picked.
    public static var review: SetupRequest {
        SetupRequest(shares: LiveShare.chosen() ?? Set(LiveShare.allCases), mode: .review)
    }
}

/// The first-run permission guide: an intro that says how many small things are coming, then one
/// calm page per permission (why → what iOS will show → the prompt → done, or what went wrong and
/// the one tap that fixes it), then a summary of what works. Full screen, nothing else competes.
struct SetupGuide: View {
    let request: SetupRequest
    let snapshot: CornerSnapshot?
    var pushRegistered: () -> Bool? = { nil }
    let onClose: () -> Void

    @State private var model: SetupModel
    @State private var presence = PresenceEngine.shared
    @State private var showsIntro: Bool
    @State private var writing = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.neonTint) private var tint

    init(request: SetupRequest, snapshot: CornerSnapshot?, pushRegistered: @escaping () -> Bool? = { nil },
         onClose: @escaping () -> Void) {
        self.request = request
        self.snapshot = snapshot
        self.pushRegistered = pushRegistered
        self.onClose = onClose
        // the distance / steps steps only when the corner shows them (or the whole list was asked for)
        var numbers = Set<SetupStep>()
        let styles = Set(snapshot?.trackers.map(\.style) ?? [])
        if styles.contains(.distance) || request.shares == Set(LiveShare.allCases) { numbers.insert(.distance) }
        if styles.contains(.steps) || request.shares == Set(LiveShare.allCases) { numbers.insert(.steps) }
        _model = State(initialValue: SetupModel(shares: request.shares, mode: request.mode, numbers: numbers))
        _showsIntro = State(initialValue: request.mode == .firstRun && request.startAt == nil)
    }

    private var copy: SetupCopy { SetupCopy(snapshot: snapshot) }

    var body: some View {
        ZStack {
            // no glow from the corner (Kaan 2026-12-08): it pulled the eye to an empty spot
            SeniBackground(strength: 0)
            Group {
                if showsIntro {
                    intro.transition(Motion.screen)
                } else if let step = model.step {
                    StepPage(model: model, step: step, copy: copy, kind: snapshot?.kind ?? .love,
                             partner: snapshot?.partner.map { HomeCopy.first($0.name) },
                             onWrite: { writing = true })
                        .id(step)
                        .transition(Motion.screen)
                } else {
                    SetupSummary(model: model, copy: copy, onWrite: { writing = true }, onClose: close)
                        .transition(Motion.screen)
                }
            }
            .animation(Motion.ease(0.6), value: model.step)
            .animation(Motion.ease(0.6), value: showsIntro)
            Grain()
        }
        .preferredColorScheme(.dark)
        .task {
            model.pushRegistered = pushRegistered
            await model.begin()
            if let start = request.startAt { model.open(start) }
        }
        .onChange(of: scenePhase) { _, phase in model.scene(phase) }
        .onChange(of: presence.signals.focus?.at) { _, at in model.focusSignal(at) }
        .sheet(isPresented: $writing) {
            SupportSheet(topic: "setup", diagnostics: { model.diagnostics() })
                .environment(\.neonTint, tint)
        }
    }

    private func close() {
        model.logLine("kapatıldı")
        onClose()
    }

    // MARK: Intro

    /// The first thing after sign-up, rebuilt from what this moment needs (Kaan 2026-12-08:
    /// "no heart here, redo it"): what is coming, that it is quick, and what each step gives
    /// them. No ornament: the title, then the steps the way the groups were introduced: a small
    /// line drawing first (taken in before words), the name, one line on what it does. They
    /// arrive one after another, calmly; the promise and the button come last.
    private var intro: some View {
        VStack(alignment: .leading, spacing: 0) {
            // v2 (Kaan 2026-12-10: "nobody reads the list"): the title and one line, gathered in
            // the middle; the rail shows the count once it starts
            Spacer(minLength: 20)
            Text(verbatim: copy.introTitle)
                .displayStyle(Self.isCompact ? 34 : 42)
                .fixedSize(horizontal: false, vertical: true)
                .rise(0, base: 0.25, Entrance(duration: 1.1, distance: 12, blur: 8, stagger: 0))
            Text(verbatim: copy.introDetail(introItems.count))
                .font(Typography.serif(Self.isCompact ? 19 : 21))
                .foregroundStyle(Palette.ink.opacity(0.7))
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
                .rise(1, base: 0.5)
            Spacer(minLength: 20)
            Text(verbatim: copy.promise)
                .font(.system(size: 12.5))
                .foregroundStyle(Palette.faint)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 14)
                .rise(0, base: 0.9)
            PrimaryButton(String(localized: "Başlayalım")) {
                withAnimation(Motion.ease(0.6)) { showsIntro = false }
            }
            .rise(0, base: 1.0)
        }
        .padding(.horizontal, 26)
        .padding(.bottom, 14)
    }

    private static var isCompact: Bool { UIScreen.main.bounds.height < 700 }

    private struct IntroItem {
        let glyph: SetupGlyph.Kind
        let title: String
        let line: String
    }

    private var introItems: [IntroItem] {
        var items = [IntroItem(glyph: .notification, title: String(localized: "Bildirimler"),
                               line: String(localized: "Eve varınca, ligde öne geçince. O kadar."))]
        if request.shares.contains(.place) {
            items.append(IntroItem(glyph: .home, title: String(localized: "Evde / dışarıda"),
                                   line: String(localized: "Sadece evde mi, değil mi. Tam konum değil.")))
        }
        if request.shares.contains(.moving) {
            items.append(IntroItem(glyph: .road, title: String(localized: "Yolda"),
                                   line: String(localized: "Hareket edince kendiliğinden.")))
        }
        if request.shares.contains(.sleep) {
            items.append(IntroItem(glyph: .moon, title: String(localized: "Uyuyor"),
                                   line: String(localized: "Uyku odağın açılınca.")))
        }
        items.append(IntroItem(glyph: .widget, title: String(localized: "Ana ekran widget'ı"),
                               line: String(localized: "Telefonunu her açışında karşında.")))
        items.append(IntroItem(glyph: .lock, title: String(localized: "Kilit ekranı"),
                               line: String(localized: "Saatin hemen altında, bir bakışta.")))
        return items
    }
}

/// The setup intro's small drawings: one family, a thin ink line and one touch of the tint
/// (the thing that will be theirs). Drawn in a 40 × 30 space.
struct SetupGlyph: View {
    enum Kind { case notification, home, road, moon, widget, lock }
    let kind: Kind
    @Environment(\.neonTint) private var tint

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width / 40, size.height / 30)
            let ox = (size.width - 40 * s) / 2, oy = (size.height - 30 * s) / 2
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }
            func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
                CGRect(origin: p(x, y), size: CGSize(width: w * s, height: h * s))
            }
            let ink = GraphicsContext.Shading.color(Palette.ink.opacity(0.72))
            let line = StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round)
            let accent = GraphicsContext.Shading.color(tint.mark.color)
            func glow(_ c: CGPoint, _ r: CGFloat) {
                let h = r * s
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - h, y: c.y - h, width: h * 2, height: h * 2)),
                         with: .radialGradient(Gradient(colors: [tint.glow.color.opacity(0.45), tint.glow.color.opacity(0)]),
                                               center: c, startRadius: 0, endRadius: h))
            }
            var path = Path()
            switch kind {
            case .notification:
                // a banner: the app's dot, two lines of text
                path.addRoundedRect(in: rect(2, 8, 36, 15), cornerSize: CGSize(width: 4.5 * s, height: 4.5 * s))
                path.move(to: p(14, 13.5)); path.addLine(to: p(26, 13.5))
                path.move(to: p(14, 18)); path.addLine(to: p(32, 18))
                ctx.stroke(path, with: ink, style: line)
                glow(p(8.5, 15.5), 6)
                ctx.fill(Path(ellipseIn: rect(6, 13, 5, 5)), with: accent)
            case .home:
                path.move(to: p(2, 27)); path.addLine(to: p(38, 27))
                path.move(to: p(9, 27)); path.addLine(to: p(9, 14)); path.addLine(to: p(20, 5))
                path.addLine(to: p(31, 14)); path.addLine(to: p(31, 27))
                ctx.stroke(path, with: ink, style: line)
                glow(p(20, 18.5), 6)
                ctx.fill(Path(roundedRect: rect(17.5, 16, 5, 5), cornerRadius: 0.8 * s), with: accent)
            case .road:
                path.move(to: p(4, 25))
                path.addCurve(to: p(33, 7), control1: p(20, 26), control2: p(16, 7))
                ctx.stroke(path, with: ink, style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [0.4 * s, 3.2 * s]))
                ctx.fill(Path(ellipseIn: rect(2.2, 23.2, 3.6, 3.6)), with: ink)
                glow(p(34, 7), 6)
                ctx.fill(Path(ellipseIn: rect(31.5, 4.5, 5, 5)), with: accent)
            case .moon:
                path.move(to: p(22, 4))
                path.addCurve(to: p(22, 26), control1: p(8, 3), control2: p(8, 27))
                path.addCurve(to: p(22, 4), control1: p(15, 21), control2: p(15, 9))
                ctx.stroke(path, with: ink, style: line)
                glow(p(31, 9), 5)
                var star = Path()
                star.move(to: p(31, 6.5)); star.addLine(to: p(31, 11.5))
                star.move(to: p(28.5, 9)); star.addLine(to: p(33.5, 9))
                ctx.stroke(star, with: accent, style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
            case .widget:
                // a phone, one tile lit on its home screen
                path.addRoundedRect(in: rect(12, 1, 16, 28), cornerSize: CGSize(width: 3.5 * s, height: 3.5 * s))
                for (x, y) in [(22.5, 6.0), (16.5, 13.0), (22.5, 13.0)] as [(CGFloat, CGFloat)] {
                    path.addRoundedRect(in: rect(x, y, 3.5, 3.5), cornerSize: CGSize(width: 0.8 * s, height: 0.8 * s))
                }
                ctx.stroke(path, with: ink, style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round))
                glow(p(18.25, 7.75), 5)
                ctx.fill(Path(roundedRect: rect(15.5, 5, 5.5, 5.5), cornerRadius: 1 * s), with: accent)
            case .lock:
                // a phone, the clock, a small ring under it
                path.addRoundedRect(in: rect(12, 1, 16, 28), cornerSize: CGSize(width: 3.5 * s, height: 3.5 * s))
                path.move(to: p(16.5, 8)); path.addLine(to: p(23.5, 8))
                ctx.stroke(path, with: ink, style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round))
                var clock = Path()
                clock.move(to: p(15.5, 8)); clock.addLine(to: p(24.5, 8))
                ctx.stroke(clock, with: ink, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                glow(p(20, 15), 5)
                ctx.stroke(Path(ellipseIn: rect(17.5, 12.5, 5, 5)), with: accent, style: StrokeStyle(lineWidth: 1.3))
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - One step

private struct StepPage: View {
    let model: SetupModel
    let step: SetupStep
    let copy: SetupCopy
    let kind: ConnectionKind
    let partner: String?
    let onWrite: () -> Void
    @State private var howTo = 0
    @Environment(\.neonTint) private var tint

    private var problem: SetupIssue.Code? {
        if case .problem(let code) = model.phase { return code }
        return nil
    }

    private var isDone: Bool { model.phase == .done }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ProgressRail(lit: model.litSteps, current: model.index)
                .padding(.top, 14)
                .rise(0)

            Spacer(minLength: 16)
            Group {
                if step == .widget {
                    WidgetHowTo(stage: $howTo, kind: kind, partner: partner, lit: isDone)
                        .frame(height: 300)
                } else if step == .lockWidget {
                    LockHowTo(stage: $howTo, partner: partner, lit: isDone)
                        .frame(height: 260)
                } else if step == .sleep {
                    SleepHowTo(stage: $howTo, lit: isDone)
                        .frame(height: 260)
                } else {
                    StepArt(step: step, kind: kind, partner: partner, lit: isDone)
                        .frame(height: 170)
                }
            }
            .frame(maxWidth: .infinity)
            .rise(1)
            Spacer(minLength: 16)

            Text(verbatim: copy.title(step))
                .displayStyle(32)
                .fixedSize(horizontal: false, vertical: true)
                .rise(2)
            Text(verbatim: copy.detail(step))
                .font(Typography.body)
                .foregroundStyle(Palette.mute)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
                .rise(3)

            if step == .sleep {
                numbered(copy.sleepPath, current: isDone ? nil : min(howTo, 3)).padding(.top, 10).rise(4)
                Text(verbatim: copy.sleepNoFocus)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Palette.faint)
                    .padding(.top, 6)
                    .rise(4)
            }
            if step == .widget { numbered(copy.widgetPath, current: isDone ? nil : min(howTo, 4)).padding(.top, 10).rise(4) }
            if step == .lockWidget {
                numbered(copy.lockPath, current: isDone ? nil : [0, 1, 1, 2, 3][min(howTo, 4)]).padding(.top, 10).rise(4)
            }

            status
                .padding(.top, 18)
                .animation(Motion.ease(0.45), value: model.phase)

            if model.looksStuck {
                Button(action: onWrite) {
                    HStack(spacing: 8) {
                        Image(systemName: "bubble.left").font(.system(size: 13))
                        Text(verbatim: copy.stuck).font(.system(size: 13.5)).multilineTextAlignment(.leading)
                    }
                    .foregroundStyle(Palette.ink.opacity(0.85))
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(TilePressStyle())
                .padding(.top, 6)
                .transition(.opacity.combined(with: .offset(y: 6)))
            }

            Spacer(minLength: 18)
            buttons
                .opacity(isDone ? 0 : 1)
                .allowsHitTesting(!isDone)
                .rise(5)
        }
        .padding(.horizontal, 26)
        .padding(.bottom, 14)
        .animation(Motion.ease(0.45), value: model.looksStuck)
    }

    // MARK: Status line under the text

    @ViewBuilder
    private var status: some View {
        if isDone {
            HStack(spacing: 10) {
                Image(systemName: "checkmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint.core.color)
                    .shadow(color: tint.glow.color, radius: 6)
                Text(verbatim: copy.doneLine(step))
                    .font(.system(size: 14.5))
                    .foregroundStyle(Palette.ink)
            }
            .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .leading)))
        } else if let problem {
            VStack(alignment: .leading, spacing: 5) {
                Text(verbatim: copy.problemTitle(problem))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                Text(verbatim: copy.problemBody(problem, accuracy: model.facts.homeAccuracy))
                    .font(.system(size: 13.5))
                    .foregroundStyle(Palette.mute)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .tile(padding: 14, glow: 0.5, glowAt: .topLeading, radius: 20)
            .fixedSize(horizontal: false, vertical: true)
            .transition(.opacity.combined(with: .offset(y: 6)))
        } else if model.phase == .waiting, step == .widget || step == .lockWidget {
            HStack(spacing: 8) {
                LiveDot()
                Text(verbatim: copy.widgetWaiting).font(.system(size: 13.5)).foregroundStyle(Palette.mute)
            }
            .transition(.opacity)
        } else if model.phase == .waiting, step == .sleep {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: copy.focusTest)
                    .font(.system(size: 14))
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    LiveDot()
                    Text(verbatim: copy.focusWaiting).font(.system(size: 13)).foregroundStyle(Palette.mute)
                }
            }
            .transition(.opacity)
        } else if let hint = copy.hint(step) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                LiveDot().alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
                Text(verbatim: hint)
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.mute)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .rise(4)
        }
    }

    /// Numbered path lines; `current` lights one (the widget demo's move), the rest go quiet.
    private func numbered(_ lines: [String], current: Int?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                if i > 0 { Hairline() }
                let on = current == nil || current == i
                HStack(spacing: 12) {
                    Text(verbatim: String(i + 1))
                        .font(Typography.mono)
                        .foregroundStyle(tint.mark.color.opacity(on ? 1 : 0.45))
                        .frame(width: 14)
                    Text(verbatim: line)
                        .font(.system(size: 14.5))
                        .foregroundStyle(Palette.ink.opacity(on ? 1 : 0.45))
                }
                .padding(.vertical, 7)
                .animation(Motion.ease(0.4), value: current)
            }
        }
    }

    // MARK: Buttons

    private var issue: SetupIssue? {
        guard let problem else { return nil }
        return model.issues.first { $0.code == problem }
    }

    private var primaryTitle: String {
        switch problem {
        case nil: copy.primary(step)
        case .homeMissing?: String(localized: "Tekrar dene")
        case .homeInaccurate?: String(localized: "Tekrar kaydet")
        default: String(localized: "Tekrar dene")
        }
    }

    @ViewBuilder
    private var buttons: some View {
        VStack(spacing: 4) {
            if let issue, issue.fix == .openSettings || issue.fix == .explain {
                // .explain: the switch lives outside seni's page (Konum Servisleri, Fitness Takibi);
                // Settings is still the closest door
                PrimaryButton(String(localized: "Ayarları aç")) { model.openSettings() }
            } else if model.phase == .waiting, step == .widget || step == .lockWidget {
                PrimaryButton(copy.primary(step)) {}
                    .opacity(0.5)
                    .allowsHitTesting(false)
            } else if model.phase == .waiting, step == .sleep {
                PrimaryButton(copy.focusWaiting, isBusy: true) {}
            } else if model.phase == .waiting {
                PrimaryButton(String(localized: "Ayarları aç")) { model.openSettings() }
            } else {
                PrimaryButton(primaryTitle, isBusy: model.phase == .asking) {
                    Task { await model.primary() }
                }
            }
            Button {
                if step == .home, problem == nil { Task { await model.notHome() } } else { model.skip() }
            } label: {
                Text(verbatim: model.fixing == nil ? copy.secondary(step) : String(localized: "Listeye dön"))
                    .font(.system(size: 14.5))
                    .foregroundStyle(Palette.mute)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
            }
            .buttonStyle(TilePressStyle())
            .disabled(model.phase == .asking)
        }
    }
}

// MARK: - Summary

private struct SetupSummary: View {
    let model: SetupModel
    let copy: SetupCopy
    let onWrite: () -> Void
    let onClose: () -> Void
    @Environment(\.neonTint) private var tint

    private struct Item: Identifiable {
        let id: String
        let share: LiveShare?
        let steps: [SetupStep]
    }

    private var items: [Item] {
        var list = [Item(id: "notifications", share: nil, steps: [.notifications])]
        for share in LiveShare.allCases where model.shares.contains(share) {
            switch share {
            case .place: list.append(.init(id: share.rawValue, share: share, steps: [.home, .always]))
            case .moving: list.append(.init(id: share.rawValue, share: share, steps: [.motion]))
            case .sleep: list.append(.init(id: share.rawValue, share: share, steps: [.sleep, .alarm]))
            case .battery: list.append(.init(id: share.rawValue, share: share, steps: []))
            }
        }
        if model.steps.contains(.distance) { list.append(.init(id: "distance", share: nil, steps: [.distance])) }
        if model.steps.contains(.steps) { list.append(.init(id: "steps", share: nil, steps: [.steps])) }
        list.append(.init(id: "widget", share: nil, steps: [.widget]))
        list.append(.init(id: "lock", share: nil, steps: [.lockWidget]))
        return list
    }

    private func isDone(_ item: Item) -> Bool {
        item.share == .battery || item.steps.allSatisfy { !SetupDiagnosis.isRelevant($0, model.facts) || SetupDiagnosis.isDone($0, model.facts) }
    }

    var body: some View {
        // "Hazırsın." only when everything picked works; a skipped step counts as missing
        let blocking = items.filter { !isDone($0) }.count
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                ProgressRail(lit: model.litSteps, current: model.steps.count)
                if model.mode == .review {
                    RoundIconButton("xmark", label: "Kapat", size: 34, action: onClose)
                        .padding(.leading, 12)
                }
            }
            .padding(.top, 14)
            .rise(0)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: model.mode == .review ? String(localized: "Kurulum.") : copy.summaryTitle(blocking: blocking))
                        .displayStyle(34)
                        .padding(.top, 34)
                        .rise(1)
                    Text(verbatim: copy.summaryDetail(blocking: blocking, review: model.mode == .review))
                        .font(Typography.body)
                        .foregroundStyle(Palette.mute)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 10)
                        .rise(2)

                    VStack(spacing: 0) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                            if i > 0 { Rectangle().fill(Palette.hairline.opacity(0.7)).frame(height: 1).padding(.leading, 58) }
                            row(item)
                        }
                    }
                    .padding(.vertical, 4)
                    .background(TileSurface(radius: 22, glow: blocking == 0 ? 0.6 : 0, glowAt: .topLeading))
                    .padding(.top, 24)
                    .rise(3)

                    let soft = model.issues.filter { $0.step == nil }
                    ForEach(soft) { issue in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: issue.code == .offline ? "wifi.slash" : issue.code == .lowPowerMode ? "battery.25percent" : "arrow.clockwise")
                                .font(.system(size: 13))
                                .foregroundStyle(Palette.mute)
                                .frame(width: 18)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: copy.problemTitle(issue.code)).font(.system(size: 13.5, weight: .medium)).foregroundStyle(Palette.ink)
                                Text(verbatim: copy.problemBody(issue.code)).font(.system(size: 12.5)).foregroundStyle(Palette.mute)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.top, 14)
                        .padding(.horizontal, 6)
                        .rise(4)
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)

            Spacer(minLength: 12)
            PrimaryButton(model.mode == .review ? String(localized: "Tamam") : String(localized: "Ana ekrana"), action: onClose)
                .rise(5)
            Button(action: onWrite) {
                Text(verbatim: copy.contact)
                    .font(.system(size: 14.5))
                    .foregroundStyle(Palette.mute)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
            }
            .buttonStyle(TilePressStyle())
            .rise(6)
        }
        .padding(.horizontal, 26)
        .padding(.bottom, 14)
        .task { await model.refresh() }
    }

    private func row(_ item: Item) -> some View {
        // an untested Focus filter is "not set up yet" (Aç), not an error, unless its test failed
        let issue = model.issues.first {
            ($0.step.map(item.steps.contains) ?? false)
                && ($0.code != .sleepFilterUnverified || model.failedSleepTest)
        }
        let done = isDone(item)
        let firstOpen = item.steps.first { SetupDiagnosis.isRelevant($0, model.facts) && !SetupDiagnosis.isDone($0, model.facts) }
        return HStack(alignment: .center, spacing: 14) {
            Group {
                if ["widget", "lock", "distance", "steps"].contains(item.id) {
                    Image(systemName: ["lock": "lock", "distance": "point.topleft.down.to.point.bottomright.curvepath", "steps": "shoeprints.fill"][item.id] ?? "square.grid.2x2").font(.system(size: 17, weight: .light)).foregroundStyle(Palette.ink)
                } else {
                    icon(item.share)
                }
            }
            .frame(width: 30, height: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: ["widget": copy.widgetItem, "lock": copy.lockItem, "distance": copy.distanceItem, "steps": copy.stepsItem][item.id] ?? copy.itemTitle(item.share))
                    .font(.system(size: 16))
                    .foregroundStyle(Palette.ink)
                if let issue {
                    Text(verbatim: copy.problemTitle(issue.code))
                        .font(.system(size: 12.5))
                        .foregroundStyle(issue.weight == .blocking ? tint.mark.color : Palette.mute)
                } else if item.share == .battery {
                    Text("İzin gerekmez").font(.system(size: 12.5)).foregroundStyle(Palette.mute)
                }
            }
            Spacer(minLength: 8)
            if let issue, issue.fix != .none {
                pill(String(localized: "Düzelt")) { Task { await model.perform(issue) } }
            } else if done {
                Image(systemName: "checkmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tint.core.color)
                    .shadow(color: tint.glow.color, radius: 5)
            } else if let firstOpen {
                pill(String(localized: "Aç")) { model.open(firstOpen, along: item.steps) }
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 58)
    }

    @ViewBuilder
    private func icon(_ share: LiveShare?) -> some View {
        switch share {
        case nil: Image(systemName: "bell").font(.system(size: 17, weight: .light)).foregroundStyle(Palette.ink)
        case .place: StatusIcon.home.view
        case .moving: StatusIcon.onTheWay.view
        case .sleep: StatusIcon.sleeping.view
        case .battery: BatteryIcon()
        }
    }

    private func pill(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(verbatim: title)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(Palette.background)
                .padding(.horizontal, 14)
                .frame(height: 32)
                .background(Capsule().fill(Palette.ink))
        }
        .buttonStyle(TilePressStyle())
    }
}

// MARK: - Pieces

/// Where you are, at a glance (Kaan 2026-12-10: "I'm on step 1 and can't tell"): one segment
/// per step; the current one bright and a little thicker, the ones behind filled (pink if they
/// work, plain if skipped), the ones ahead faint; "1 / 5" beside it.
private struct ProgressRail: View {
    let lit: [Bool]
    let current: Int
    @Environment(\.neonTint) private var tint

    private var count: Int { lit.count }

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 5) {
                ForEach(0..<max(count, 1), id: \.self) { i in
                    let isCurrent = i == current
                    // every step behind is tint, done or skipped (Kaan 2026-12-10)
                    let behind = i < current
                    Capsule()
                        .fill(isCurrent ? Palette.ink : behind ? tint.mark.color : Palette.ink.opacity(0.12))
                        .frame(height: isCurrent ? 4 : 2.5)
                        .shadow(color: behind ? tint.glow.color.opacity(0.7) : .clear, radius: 4)
                }
            }
            if current < count {
                Text(verbatim: "\(current + 1) / \(count)")
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .foregroundStyle(Palette.mute)
                    .contentTransition(.numericText())
            }
        }
        .frame(height: 16)
        .animation(Motion.ease(0.5), value: current)
        .animation(Motion.ease(0.5), value: lit)
        .accessibilityElement()
        .accessibilityLabel(Text("Adım \(min(current + 1, count)) / \(count)"))
    }
}

/// The picture above each step's title. Lit (tint bloom + full ink) once the step is done.
private struct StepArt: View {
    let step: SetupStep
    let kind: ConnectionKind
    let partner: String?
    let lit: Bool
    @Environment(\.neonTint) private var tint

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [tint.glow.color.opacity(lit ? 0.32 : 0.12), tint.bloom.color.opacity(lit ? 0.08 : 0.02), .clear],
                                     center: .center, startRadius: 0, endRadius: 130))
                .frame(width: 260, height: 260)
                .blur(radius: 6)
            art
        }
        .animation(Motion.ease(0.9), value: lit)
    }

    @ViewBuilder
    private var art: some View {
        switch step {
        case .notifications:
            VStack(spacing: 8) {
                NoteCard(name: partner ?? String(localized: "seni"), text: noteText, time: String(localized: "şimdi"), figure: kind.figure)
                NoteCard(name: partner ?? String(localized: "seni"), text: String(localized: "eve vardı"), time: String(localized: "2 dk"), figure: kind.figure)
                    .opacity(0.45)
                    .scaleEffect(0.94)
            }
            .frame(width: 300)
        case .home: icon(.home)
        case .always: AlwaysPromptMock()
        case .motion: icon(.onTheWay)
        case .distance: bigNumber("3,2 km", String(localized: "aranızda"))
        case .steps: bigNumber("6.240", String(localized: "bugün"))
        case .sleep: icon(.sleeping)
        case .widget, .lockWidget: EmptyView()
        case .alarm:
            VStack(spacing: 6) {
                Text(verbatim: "07:30")
                    .font(Typography.display(64))
                    .foregroundStyle(Palette.ink)
                Text("alarmına 7 dk var")
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.mute)
            }
        }
    }

    private var noteText: String {
        String(localized: "eve vardı")
    }

    private func bigNumber(_ value: String, _ caption: String) -> some View {
        VStack(spacing: 6) {
            Text(verbatim: value)
                .font(Typography.display(64))
                .foregroundStyle(Palette.ink)
            Text(verbatim: caption)
                .font(.system(size: 13))
                .foregroundStyle(Palette.mute)
        }
        .opacity(lit ? 1 : 0.85)
    }

    private func icon(_ s: StatusIcon) -> some View {
        s.view
            .frame(width: 92, height: 80)
            .opacity(lit ? 1 : 0.78)
    }
}

/// A calm, line-language take on iOS's "Always" prompt, with the right option underlined.
/// Not a copy of the system alert: it only shows which of the two answers to pick.
private struct AlwaysPromptMock: View {
    var body: some View {
        VStack(spacing: 0) {
            Text("Konumun her zaman kullanılsın mı?")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            Rectangle().fill(Palette.hairline).frame(height: 1)
            Text("Kullanırken kalsın")
                .font(.system(size: 14))
                .foregroundStyle(Palette.mute)
                .frame(height: 42)
            Rectangle().fill(Palette.hairline).frame(height: 1)
            VStack(spacing: 4) {
                Text("Her Zaman")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                NeonUnderline().frame(width: 74)
            }
            .frame(height: 46)
        }
        .frame(width: 236)
        .background(TileSurface(radius: 18))
    }
}

/// The house's main button: ink capsule, full width. `isBusy` = a system prompt is up.
struct PrimaryButton: View {
    let title: String
    var isBusy = false
    let action: () -> Void

    init(_ title: String, isBusy: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.isBusy = isBusy
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(verbatim: title).opacity(isBusy ? 0 : 1)
                if isBusy { ProgressView().tint(Palette.background) }
            }
            .font(.system(size: 16, weight: .medium))
            .foregroundStyle(Palette.background)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(Capsule().fill(Palette.ink.opacity(isBusy ? 0.75 : 1)))
        }
        .buttonStyle(TilePressStyle())
        .disabled(isBusy)
        .animation(Motion.ease(0.3), value: isBusy)
    }
}
#endif

#if os(iOS)
/// On home, under the header, only when something that worked broke later ("Konum izni
/// kapanmış"). One line, one tap to the setup summary, an × to accept it as it is.
struct SetupWarningTile: View {
    let issue: SetupIssue
    let snapshot: CornerSnapshot?
    let onOpen: () -> Void
    let onDismiss: () -> Void
    @Environment(\.neonTint) private var tint

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onOpen) {
                HStack(spacing: 12) {
                    Circle()
                        .fill(tint.mark.color)
                        .frame(width: 6, height: 6)
                        .shadow(color: tint.glow.color, radius: 4)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: SetupCopy(snapshot: snapshot).problemTitle(issue.code))
                            .font(.system(size: 14.5, weight: .medium))
                            .foregroundStyle(Palette.ink)
                        Text("Durumun güncellenmiyor olabilir · Düzelt")
                            .font(.system(size: 12.5))
                            .foregroundStyle(Palette.mute)
                    }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(TilePressStyle())
            RoundIconButton("xmark", label: "Böyle kalsın", size: 30, action: onDismiss)
        }
        .tile(padding: 14, glow: 0.45, glowAt: .leading, radius: 22)
        .fixedSize(horizontal: false, vertical: true)
    }
}
#endif
