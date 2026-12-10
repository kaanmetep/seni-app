import SeniCore
import SeniDesign
import SwiftUI

/// The payoff before the paywall (Kaan 2026-12-09: "this screen doesn't feel like enough"):
/// "İşte ekranın." and their phone *happening*, not just shown. The phone rises asleep, its
/// glass black; it wakes like a real iPhone (the light comes up, one soft beat); the
/// notifications about what they picked arrive one by one, each with a tick; a breath; then it
/// unlocks by itself and their widgets come onto the home screen one after another, the way
/// the welcome screen's widgets did. A tap on the chooser (or a swipe) at any point skips to
/// the end. Played once; coming back, it is simply there.
///
/// Their own home screen, as it will look tomorrow morning,
/// wearing exactly what they picked on the groups screen. A big iPhone rises from the bottom:
/// the pair widget only if they share something live ("Şu an."), then one small widget per
/// chosen tracker. Above the phone, two drawn choices switch it between the home screen and
/// the lock screen (padlock, date + inline widget, big clock, their lock-screen widgets,
/// three notifications about what they picked, flashlight and camera); a swipe on
/// the phone switches too (right = lock, left = home), with the same unlock motion.
/// Your own tile changes place on its own every few seconds (only among shared places).
struct PreviewStep: View {
    let model: OnboardingModel
    @State private var place: Place = .home
    /// Home screen or lock screen, chosen above the phone.
    @State private var isUnlocked: Bool
    @Namespace private var underline
    /// The reveal: the screen's light (0 asleep … 1), how many notifications and widgets are in.
    @State private var wake: Double
    @State private var notesIn: Int
    @State private var widgetsIn: Int
    @State private var revealDone: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(model: OnboardingModel) {
        self.model = model
        let played = model.previewPlayed
        _isUnlocked = State(initialValue: played)
        _wake = State(initialValue: played ? 1 : 0)
        _notesIn = State(initialValue: played ? 9 : 0)
        _widgetsIn = State(initialValue: played ? 9 : 0)
        _revealDone = State(initialValue: played)
    }

    enum Place: CaseIterable {
        case home, out, onTheWay
        var icon: StatusIcon {
            switch self {
            case .home: .home
            case .out: .out
            case .onTheWay: .onTheWay
            }
        }
        var status: String {
            switch self {
            case .home: String(localized: "Evde")
            case .out: String(localized: "Dışarıda")
            case .onTheWay: String(localized: "Yolda")
            }
        }
        var next: Place {
            let all = Place.allCases
            return all[(all.firstIndex(of: self)! + 1) % all.count]
        }
    }

    private var draft: OnboardingDraft { model.draft }
    private var trackers: [Tracker] { draft.selectedTrackers }

    var body: some View {
        StepScaffold(model: model, showsWordmark: true) {
            VStack(alignment: .leading, spacing: 0) {
                headline
                    .rise(0)
                chooser
                    .padding(.top, 22)
                    .rise(1)
                phone
                    .padding(.top, 18)
                    .rise(2, base: 0.1, .phone)
            }
        } aside: {
            EmptyView()
        } action: {
            GoButton("Hadi kuralım", action: model.goNext)
        }
        .task { await reveal() }
        .task {
            // your tile lives on its own: every few seconds you're somewhere else
            // (only among the places they chose to share)
            if let first = myPlaces.first { place = first }
            try? await Task.sleep(for: .seconds(2.6))
            while !Task.isCancelled {
                let places = myPlaces
                if isUnlocked, places.count > 1 {
                    let i = places.firstIndex(of: place) ?? -1
                    withAnimation(Motion.ease(0.9)) { place = places[(i + 1) % places.count] }
                }
                try? await Task.sleep(for: .seconds(2.6))
            }
        }
    }

    /// The same switch as tapping "Ana ekran" / "Kilit ekranı". Touching it during the
    /// reveal skips to the end of it.
    private func show(home: Bool) {
        finishReveal()
        guard isUnlocked != home else { return }
        withAnimation(Motion.ease(0.9)) { isUnlocked = home }
    }

    // MARK: The reveal

    private func reveal() async {
        guard !revealDone else { return }
        guard !reduceMotion else { finishReveal(); return }
        model.previewPlayed = true
        // the phone rises asleep; it wakes once it has landed
        try? await Task.sleep(for: .seconds(1.1))
        guard !Task.isCancelled, !revealDone else { return }
        Haptics.softBeat()
        withAnimation(.easeOut(duration: 0.9)) { wake = 1 }
        try? await Task.sleep(for: .seconds(1.0))
        // the notifications arrive, oldest first, each one on top of the last
        for i in 0..<notes.count {
            guard !Task.isCancelled, !revealDone else { return }
            withAnimation(.spring(response: 0.55, dampingFraction: 0.84)) { notesIn = i + 1 }
            Haptics.tick()
            try? await Task.sleep(for: .seconds(0.8))
        }
        // a breath on the full lock screen, then it unlocks by itself
        try? await Task.sleep(for: .seconds(1.4))
        guard !Task.isCancelled, !revealDone else { return }
        withAnimation(Motion.ease(0.9)) { isUnlocked = true }
        try? await Task.sleep(for: .seconds(0.45))
        // and their widgets come onto the home screen, one after another
        for i in 0..<homePieces {
            guard !Task.isCancelled, !revealDone else { return }
            withAnimation(.spring(response: 0.85, dampingFraction: 0.9)) { widgetsIn = i + 1 }
            Haptics.tick()
            try? await Task.sleep(for: .seconds(0.5))
        }
        revealDone = true
    }

    private func finishReveal() {
        guard !revealDone else { return }
        revealDone = true
        model.previewPlayed = true
        withAnimation(Motion.ease(0.6)) {
            wake = 1
            notesIn = 9
            widgetsIn = 9
        }
    }

    /// How many widgets the home screen holds (the pair widget first, then one per group).
    private var homePieces: Int { (showsPair ? 1 : 0) + homeGroups.count }

    // MARK: İşte ekranın.

    /// In the slides' voice: a serif name with the app's pink full stop, and one quiet line
    /// that follows the chooser.
    private var headline: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("İşte ekranın")
                    .foregroundStyle(Palette.ink)
                Text(verbatim: ".")
                    .foregroundStyle(kind.tint.glow.color)
                    .shadow(color: kind.tint.glow.color.opacity(0.55), radius: 6)
            }
            .font(Typography.serif(44))
            .tracking(-1.3)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            ZStack(alignment: .leading) {
                Text("Kilidi açmadan, bir bakışta.")
                    .opacity(isUnlocked ? 0 : 1)
                Text("Ana ekranında, her an.")
                    .opacity(isUnlocked ? 1 : 0)
            }
            .font(Typography.body)
            .foregroundStyle(Palette.mute)
            .animation(Motion.ease(0.6), value: isUnlocked)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Ana ekran / Kilit ekranı

    private var chooser: some View {
        HStack(alignment: .bottom, spacing: 40) {
            option(isHome: true)
            option(isHome: false)
        }
        .frame(maxWidth: .infinity)
    }

    private func option(isHome: Bool) -> some View {
        let isOn = isUnlocked == isHome
        return Button {
            show(home: isHome)
        } label: {
            VStack(spacing: 8) {
                Group {
                    if isHome { HomeScreenDrawing() } else { LockScreenDrawing() }
                }
                .frame(width: 60, height: 36)
                Text(isHome ? "Ana ekran" : "Kilit ekranı")
                    .font(Typography.serif(16))
                    .tracking(-0.2)
                    .foregroundStyle(Palette.ink)
                    .padding(.bottom, 8)
                    .overlay(alignment: .bottom) {
                        if isOn {
                            NeonUnderline()
                                .padding(.bottom, 1)
                                .matchedGeometryEffect(id: "screen", in: underline)
                        }
                    }
            }
            .opacity(isOn ? 1 : 0.35)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .sensoryFeedback(.selection, trigger: isOn) { _, now in now }
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: The phone

    /// Laid out at full size and allowed to run off the bottom of the screen; it fades into
    /// the dark before it reaches the forward button.
    private var phone: some View {
        GeometryReader { geo in
            let width = min(geo.size.width + 16, 360)
            // room above and beside the phone so its glow isn't cut by the fade mask
            let room: CGFloat = 70
            PhoneMock(width: width, showsStatusTime: isUnlocked, screenOn: wake) { screens }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, room)
                .mask(alignment: .top) {
                    LinearGradient(stops: [.init(color: .black, location: 0),
                                           .init(color: .black, location: 0.62),
                                           .init(color: .black.opacity(0), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: room + geo.size.height + 30)
                        .padding(.horizontal, -room)
                }
                .padding(.top, -room)
        }
        // swipe on the phone like the chooser above it: right → lock screen, left → home screen
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 20)
                .onEnded { drag in
                    let dx = drag.translation.width, dy = drag.translation.height
                    guard abs(dx) > 44, abs(dx) > abs(dy) * 1.2 else { return }
                    show(home: dx < 0)
                }
        )
    }

    /// The lock screen slides up and away like a real unlock; the home screen is underneath,
    /// coming up from slightly smaller (iOS's zoom-in on unlock).
    private var screens: some View {
        ZStack(alignment: .top) {
            homeScreen
                .scaleEffect(isUnlocked ? 1 : 0.92)
                .opacity(isUnlocked ? 1 : 0)
            lockScreen
                .offset(y: isUnlocked ? -900 : 0)
                .opacity(isUnlocked ? 0 : 1)
        }
    }

    /// The home screen, in real iPhone points (393 wide), wearing exactly what they picked
    /// before: the pair widget only if they share something live ("Şu an."), then one small
    /// widget per chosen tracker (numbers, goals, leagues), two to a row.
    private var homeScreen: some View {
        VStack(spacing: 22) {
            if showsPair {
                PairWidget(left: myTile, right: otherTile, height: 158)
                    .frame(width: 338)
                    .animation(Motion.ease(0.6), value: place)
                    .sensoryFeedback(.selection, trigger: place)
                    .modifier(Arrive(shown: widgetsIn > 0))
            }
            LazyVGrid(columns: [GridItem(.fixed(158), spacing: 22), GridItem(.fixed(158), spacing: 22)],
                      alignment: .leading, spacing: 22) {
                // one widget per group, each turning through what's in it (Kaan 2026-12-08)
                ForEach(Array(homeGroups.enumerated()), id: \.element.0) { i, entry in
                    GroupArtWidget(items: entry.1.map { ($0, sample(for: $0)) })
                        .modifier(Arrive(shown: widgetsIn > i + (showsPair ? 1 : 0)))
                }
            }
            .frame(width: 338, alignment: .leading)
            Spacer(minLength: 0)
        }
        .padding(.top, 66)
    }

    /// iOS's lock screen: the date with an inline widget, the big clock, their lock-screen
    /// widgets under it and three notifications, all from what they picked.
    private var lockScreen: some View {
        VStack(spacing: 0) {
            Image(systemName: "lock.fill")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Palette.ink.opacity(0.85))
                .padding(.bottom, 8)
            // the date line with their inline widget beside it
            HStack(spacing: 7) {
                Text(Date.now, format: .dateTime.weekday(.abbreviated).day())
                    .environment(\.locale, Locale(identifier: "tr_TR"))
                if let inline {
                    Image(systemName: inline.symbol)
                        .font(.system(size: 16, weight: .semibold))
                    Text(verbatim: inline.text)
                }
            }
            .font(.system(size: 21, weight: .semibold))
            .foregroundStyle(Palette.ink.opacity(0.78))
            .lineLimit(1)
            Text(verbatim: "9:41")
                .font(.system(size: 112, weight: .semibold))
                .tracking(-2)
                .foregroundStyle(Palette.ink.opacity(0.94))
                .shadow(color: kind.tint.glow.color.opacity(0.25), radius: 30)
                .padding(.top, -12)
            HStack(spacing: 12) {
                lockWidget
                ForEach(lockCircles) { tracker in
                    let circle = circleSample(for: tracker)
                    LockCircle(symbol: circle.symbol, number: circle.number, unit: circle.unit, ring: circle.ring)
                }
            }
            .padding(.top, 2)
            VStack(spacing: 8) {
                ForEach(Array(notes.enumerated()), id: \.offset) { index, note in
                    NoteCard(name: note.0, text: note.1, time: note.2, figure: kind.figure)
                        .frame(width: 358 / 1.22)
                        .scaleEffect(1.22)
                        .frame(height: 56)
                        // newest on top: it arrives last
                        .modifier(NoteArrive(shown: notesIn > notes.count - 1 - index))
                }
            }
            // close under the widgets, so all three arrive in sight above the fade (the
            // headline pushed the phone down, 2026-12-09)
            .padding(.top, 30)
            Spacer(minLength: 0)
            HStack {
                LockButton(symbol: "flashlight.off.fill")
                Spacer()
                LockButton(symbol: "camera.fill")
            }
            .padding(.horizontal, 46)
            .padding(.top, 26)
            Capsule()
                .fill(Palette.ink.opacity(0.85))
                .frame(width: 140, height: 5)
                .padding(.top, 20)
                .padding(.bottom, 9)
        }
        .padding(.top, 52)
        .frame(maxWidth: .infinity)
    }

    // MARK: What they picked

    private var live: Set<LiveShare> { draft.chosenLive }
    private var sharesBattery: Bool { live.contains(.battery) }

    /// The pair widget is about where/how they are; battery alone only rides along.
    private var showsPair: Bool { !live.isDisjoint(with: [.place, .moving, .sleep]) }

    /// Where your own tile wanders: home/out if they share place, on the way if they share moving.
    private var myPlaces: [Place] {
        (live.contains(.place) ? [Place.home, .out] : []) + (live.contains(.moving) ? [.onTheWay] : [])
    }

    /// Their trackers in screen order; nothing picked → the "since" counter, so it's never empty.
    private var pickedTrackers: [Tracker] {
        trackers.isEmpty
            ? [TrackerCatalog.suggestions(for: kind).first { $0.style == .daysSince }!]
            : trackers
    }

    /// Their picks by group, in group order: one home-screen widget each.
    private var homeGroups: [(TrackerGroup, [Tracker])] {
        TrackerGroup.allCases.compactMap { g in
            let list = pickedTrackers.filter { $0.group == g }
            return list.isEmpty ? nil : (g, list)
        }
    }

    /// The tracker the rectangular lock widget shows when there's no live status to show.
    private var lockTracker: Tracker? { showsPair ? nil : pickedTrackers.first }

    /// Up to two round lock-screen widgets, after the one in the rectangle.
    private var lockCircles: [Tracker] {
        Array(pickedTrackers.filter { $0.id != lockTracker?.id }.prefix(2))
    }

    /// A believable number for a tracker's widget.
    private func sample(for tracker: Tracker) -> (number: String, unit: String) {
        switch tracker.style {
        case .daysSince: ("\(model.daysTogether)", String(localized: "gün"))
        case .daysUntil: ("12", String(localized: "gün kaldı"))
        case .distance: ("384", String(localized: "km"))
        case .steps: ("6.240", String(localized: "adım"))
        case .goal: ("4 · 3", String(localized: "bu hafta"))
        case .versus: ("5 · 3", String(localized: "\(leader) önde"))
        }
    }

    private func circleSample(for tracker: Tracker) -> (symbol: String, number: String, unit: String, ring: Double?) {
        switch tracker.style {
        case .daysSince: ("heart.fill", "\(model.daysTogether)", String(localized: "gün"), nil)
        case .daysUntil: ("hourglass", "12", String(localized: "gün"), 0.6)
        case .distance: ("location.fill", "384", String(localized: "km"), nil)
        case .steps: ("figure.walk", "6,2", String(localized: "bin"), 0.62)
        case .goal: ("checkmark", "4/7", String(localized: "gün"), 4.0 / 7.0)
        case .versus: ("trophy.fill", "5·3", String(localized: "skor"), nil)
        }
    }

    /// Who leads the leagues in the preview.
    private var leader: String { otherName }

    /// The other person's status, from what they share; nil = no live sharing.
    private var otherStatus: (icon: StatusIcon, status: String, meta: String)? {
        let battery = sharesBattery ? " · %43" : ""
        if live.contains(.sleep) { return (.sleeping, String(localized: "Uyuyor"), String(localized: "alarmına 7 dk var")) }
        if live.contains(.place) { return (.home, String(localized: "Evde"), String(localized: "2 saattir") + battery) }
        if live.contains(.moving) { return (.onTheWay, String(localized: "Yolda"), String(localized: "eve 8 dk") + battery) }
        return nil
    }

    /// What the inline widget beside the date says.
    private var inline: (symbol: String, text: String)? {
        if live.contains(.sleep) { return ("moon.fill", String(localized: "\(otherName) uyuyor")) }
        if live.contains(.place) { return ("house.fill", String(localized: "\(otherName) evde")) }
        if live.contains(.moving) { return ("car.fill", String(localized: "\(otherName) yolda")) }
        guard let tracker = pickedTrackers.first else { return nil }
        let s = sample(for: tracker)
        return (circleSample(for: tracker).symbol, "\(s.number) \(s.unit)")
    }

    /// The rectangular lock-screen widget: monochrome, as iOS tints it. Their status if they
    /// share one, otherwise their first tracker.
    @ViewBuilder
    private var lockWidget: some View {
        if let status = otherStatus {
            lockRectangle(art: AnyView(status.icon.view), lines: [otherName, status.status, status.meta])
        } else if let tracker = lockTracker {
            let s = sample(for: tracker)
            lockRectangle(art: AnyView(TrackerArt(for: tracker, isLit: true)),
                          lines: [tracker.title, s.number, s.unit])
        }
    }

    private func lockRectangle(art: AnyView, lines: [String]) -> some View {
        HStack(spacing: 8) {
            art
                .frame(width: 36, height: 28)
                .saturation(0)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: lines[0])
                    .font(.system(size: 13, weight: .semibold))
                Text(verbatim: lines[1])
                    .font(.system(size: 15, weight: .bold))
                Text(verbatim: lines[2])
                    .font(.system(size: 13))
                    .opacity(0.8)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .foregroundStyle(Palette.ink.opacity(0.82))
        .padding(.horizontal, 10)
        .frame(width: 170, height: 72, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Palette.ink.opacity(0.08)))
    }

    /// Three notifications, newest first, only about things they picked: live ones and
    /// trackers take turns so the stack reads like their real mix.
    private var notes: [(String, String, String)] {
        let other = otherName
        let app = String(localized: "Seni")
        let first = { (style: Tracker.Style) in pickedTrackers.first { $0.style == style } }
        var lines: [String] = []
        if live.contains(.sleep) {
            lines.append(String(localized: "\(TurkishSuffix.genitive(other)) alarmının bitmesine 7 dk kaldı."))
        }
        if let league = first(.versus) {
            lines.append(league.id == "poop"
                ? String(localized: "\(other) Tuvalet liginde öne geçti. 5 · 3")
                : String(localized: "\(league.title): \(other) öne geçti. 5 · 3"))
        }
        if live.contains(.moving) {
            lines.append(String(localized: "\(other) yola çıktı · eve 12 dk"))
        } else if live.contains(.place) {
            lines.append(String(localized: "\(other) eve vardı."))
        }
        if let goal = first(.goal) {
            lines.append(String(localized: "\(goal.title): \(other) bugünü işaretledi."))
        }
        if sharesBattery {
            lines.append(String(localized: "\(TurkishSuffix.genitive(other)) şarjı %15'e düştü."))
        }
        if let until = first(.daysUntil) {
            lines.append(until.title.replacingOccurrences(of: "kaç gün", with: "12 gün kaldı") + ".")
        }
        if first(.steps) != nil {
            lines.append(String(localized: "\(other) bugün 10.000 adımı geçti."))
        }
        if first(.distance) != nil {
            lines.append(String(localized: "\(other) artık 2 km uzağında."))
        }
        if lines.count < 3 {
            let days = model.daysTogether
            lines.append(String(localized: "Bugün birlikte \(days). gününüz."))
        }
        let times = [String(localized: "şimdi"), String(localized: "12 dk önce"), String(localized: "4 saat önce")]
        return zip(lines.prefix(3), times).map { (app, $0, $1) }
    }

    private var myTile: StatusTile {
        let name = draft.myName.trimmed.isEmpty ? String(localized: "Sen") : draft.myName.trimmed
        let battery = sharesBattery ? " · %82" : ""
        guard !myPlaces.isEmpty else {
            // only sleep shared: you're the one who's up
            return StatusTile(name: name, icon: .coffee, status: String(localized: "Uyanık"),
                              meta: String(localized: "7:32'de uyandı") + battery)
        }
        return StatusTile(name: name, icon: place.icon, status: place.status,
                          meta: (place == .onTheWay ? String(localized: "eve 12 dk") : String(localized: "şimdi")) + battery)
    }

    /// The other side, as it would really look with what they share.
    private var otherTile: StatusTile {
        let status = otherStatus ?? (.home, String(localized: "Evde"), String(localized: "şimdi"))
        return StatusTile(name: otherName, icon: status.icon, status: status.status, meta: status.meta)
    }

    private var kind: ConnectionKind { draft.kind }

    /// Names are asked after the paywall now, so the phone shows an example person until then
    /// (the same ones as the first screen's live lines).
    private var otherName: String {
        let name = draft.otherName.trimmed
        if !name.isEmpty { return name }
        return String(localized: "Elif")
    }
}

/// A small widget in the tracker shelf's language: the drawing set large and off-axis,
/// running out of the top-right corner (cropped by the widget's edge, lit from inside),
/// the number low on the left. Asymmetric on purpose.
private struct ArtWidget: View {
    let tracker: Tracker
    let number: String
    let unit: String
    @Environment(\.neonTint) private var tint

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 26, style: .continuous) }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // a little light where the drawing sits
            Circle()
                .fill(tint.glow.color.opacity(0.16))
                .frame(width: 120, height: 120)
                .blur(radius: 30)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .offset(x: 20, y: -24)
            TrackerArt(for: tracker, isLit: true)
                .frame(width: 96, height: 96)
                .rotationEffect(.degrees(-8))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .offset(x: 18, y: -14)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(verbatim: number)
                        .font(Typography.serif(42))
                        .tracking(-1.3)
                        .foregroundStyle(Palette.ink)
                    Text(verbatim: unit)
                        .font(.system(size: 11))
                        .foregroundStyle(Palette.ink.opacity(0.6))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                Text(verbatim: tracker.title)
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.ink.opacity(0.6))
                    .lineLimit(1)
            }
            .padding(15)
        }
        .aspectRatio(1, contentMode: .fit)
        .background(shape.fill(Palette.surface.opacity(0.92)))
        .clipShape(shape)
        .overlay(shape.strokeBorder(Palette.ink.opacity(0.08)))
        .background(shape.fill(.black.opacity(0.01)).shadow(color: .black.opacity(0.45), radius: 18, y: 12))
    }
}

/// A group's widget: shows one of its things at a time, turning every few seconds here (every
/// few minutes on the real one), with small dots so it reads as "one of several".
private struct GroupArtWidget: View {
    let items: [(Tracker, (number: String, unit: String))]

    var body: some View {
        TimelineView(.periodic(from: .now, by: 2.8)) { ctx in
            let i = items.count > 1 ? Int(ctx.date.timeIntervalSinceReferenceDate / 2.8) % items.count : 0
            ZStack {
                ArtWidget(tracker: items[i].0, number: items[i].1.number, unit: items[i].1.unit)
                    .id(items[i].0.id)
                    .transition(.opacity.combined(with: .scale(scale: 0.985)))
            }
            .animation(Motion.ease(0.7), value: i)
            .overlay(alignment: .topLeading) {
                if items.count > 1 {
                    HStack(spacing: 4) {
                        ForEach(0..<items.count, id: \.self) { k in
                            Circle()
                                .fill(Palette.ink.opacity(k == i ? 0.85 : 0.25))
                                .frame(width: 5, height: 5)
                        }
                    }
                    .padding(.top, 15)
                    .padding(.leading, 15)
                    .animation(Motion.ease(0.4), value: i)
                }
            }
        }
    }
}

/// Flashlight / camera at the bottom of the lock screen.
/// A widget coming onto the home screen: surfacing from soft focus, a touch small and low.
private struct Arrive: ViewModifier {
    let shown: Bool
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .blur(radius: shown ? 0 : 9)
            .scaleEffect(shown ? 1 : 0.92)
            .offset(y: shown ? 0 : 12)
    }
}

/// A notification arriving on the lock screen: dropping in from just above, as iOS does.
private struct NoteArrive: ViewModifier {
    let shown: Bool
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .blur(radius: shown ? 0 : 4)
            .scaleEffect(shown ? 1 : 0.94, anchor: .top)
            .offset(y: shown ? 0 : -18)
    }
}

private struct LockButton: View {
    let symbol: String
    var body: some View {
        Circle()
            .fill(Palette.ink.opacity(0.12))
            .frame(width: 50, height: 50)
            .overlay(Image(systemName: symbol).font(.system(size: 19)).foregroundStyle(Palette.ink.opacity(0.9)))
    }
}

/// The "Ana ekran" choice: a phone standing on the line, its widget lit, icons as small squares.
private struct HomeScreenDrawing: View {
    @Environment(\.neonTint) private var tint
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let line = StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)
            var ground = Path()
            ground.move(to: CGPoint(x: 0, y: h - 1)); ground.addLine(to: CGPoint(x: w, y: h - 1))
            ctx.stroke(ground, with: .color(Palette.ink), style: line)
            let body = CGRect(x: w * 0.34, y: 1, width: w * 0.32, height: h - 2)
            ctx.stroke(Path(roundedRect: body, cornerRadius: 5), with: .color(Palette.ink), style: line)
            let gap = body.width * 0.1
            let left = body.minX + body.width * 0.15
            let cell = (body.width * 0.7 - gap) / 2
            let widget = CGRect(x: left, y: body.minY + 7, width: cell * 2 + gap, height: cell)
            var glow = ctx
            glow.addFilter(.shadow(color: tint.glow.color.opacity(0.9), radius: 4))
            glow.fill(Path(roundedRect: widget, cornerRadius: 1.6), with: .color(tint.mark.color))
            for row in 0..<2 {
                for col in 0..<2 {
                    let r = CGRect(x: left + CGFloat(col) * (cell + gap), y: widget.maxY + gap + CGFloat(row) * (cell + gap),
                                   width: cell, height: cell)
                    ctx.stroke(Path(roundedRect: r, cornerRadius: 1.4), with: .color(Palette.ink.opacity(0.85)), lineWidth: 1.1)
                }
            }
        }
    }
}

/// The "Kilit ekranı" choice: a padlock on the line, its keyhole lit.
private struct LockScreenDrawing: View {
    @Environment(\.neonTint) private var tint
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let line = StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)
            var ground = Path()
            ground.move(to: CGPoint(x: 0, y: h - 1)); ground.addLine(to: CGPoint(x: w, y: h - 1))
            ctx.stroke(ground, with: .color(Palette.ink), style: line)
            let lockBody = CGRect(x: w * 0.33, y: h * 0.44, width: w * 0.34, height: h * 0.56 - 1)
            ctx.stroke(Path(roundedRect: lockBody, cornerRadius: 4), with: .color(Palette.ink), style: line)
            let sx = lockBody.width * 0.2
            let radius = lockBody.width / 2 - sx
            var shackle = Path()
            shackle.move(to: CGPoint(x: lockBody.minX + sx, y: lockBody.minY))
            shackle.addLine(to: CGPoint(x: lockBody.minX + sx, y: h * 0.06 + radius))
            shackle.addArc(center: CGPoint(x: lockBody.midX, y: h * 0.06 + radius), radius: radius,
                           startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            shackle.addLine(to: CGPoint(x: lockBody.maxX - sx, y: lockBody.minY))
            ctx.stroke(shackle, with: .color(Palette.ink), style: line)
            var glow = ctx
            glow.addFilter(.shadow(color: tint.glow.color.opacity(0.9), radius: 4))
            let hole = CGRect(x: lockBody.midX - 2.4, y: lockBody.midY - 4, width: 4.8, height: 4.8)
            glow.fill(Path(ellipseIn: hole), with: .color(tint.mark.color))
            var stem = Path()
            stem.move(to: CGPoint(x: lockBody.midX, y: hole.maxY)); stem.addLine(to: CGPoint(x: lockBody.midX, y: hole.maxY + 5))
            glow.stroke(stem, with: .color(tint.mark.color), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
    }
}

/// A round lock-screen widget: iOS's soft disc, a small symbol saying what it counts
/// (heart = together, hourglass = until), the number, "gün"; optionally a ring filling up.
private struct LockCircle: View {
    let symbol: String
    let number: String
    var unit: String = String(localized: "gün")
    var ring: Double? = nil

    var body: some View {
        ZStack {
            Circle().fill(Palette.ink.opacity(0.08))
            if let ring {
                Circle()
                    .trim(from: 0, to: ring)
                    .stroke(Palette.ink.opacity(0.82), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(4)
            }
            VStack(spacing: 0) {
                Image(systemName: symbol).font(.system(size: 11, weight: .semibold))
                Text(verbatim: number)
                    .font(Typography.serif(21))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(verbatim: unit).font(.system(size: 9.5, weight: .medium)).padding(.top, -2)
            }
            .padding(8)
        }
        .foregroundStyle(Palette.ink.opacity(0.85))
        .frame(width: 72, height: 72)
    }
}
