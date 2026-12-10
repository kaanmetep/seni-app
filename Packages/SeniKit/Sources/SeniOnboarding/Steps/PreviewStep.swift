import SeniCore
import SeniDesign
import SwiftUI

/// The last screen before the paywall, from first principles (Kaan 2026-12-09: the chooser's
/// drawings and the busy phone left nothing to focus on; the one thing that worked was the
/// phone arriving empty and filling up).
///
/// Its one job: "this is what my phone will look like, with them on it". So one object, the
/// phone, and one thing happening at a time, named as it happens:
///  - the phone rises asleep, black glass;
///  - "Kilit ekranında." it wakes: the big clock, their person and their counters in the
///    lock-screen widgets, and the notifications about what they picked drop in one by one;
///  - "Ana ekranında." it unlocks by itself and a few widgets surface one after another (the
///    small one turning through its contents shows, without a word, that one widget holds a
///    whole group); the way on arrives.
/// The title changes once only, from the lock screen to the home screen (Kaan 2026-12-09:
/// more changes up top got confusing); rewritten by the slides' pink full stop. No
/// chooser, no tabs: the story shows both screens. A tap anywhere jumps to the end; played
/// once, coming back it is simply there.
struct PreviewStep: View {
    let model: OnboardingModel
    @State private var place: Place = .home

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
    }

    /// The story's beats.
    enum Beat: Int, Comparable {
        case asleep, lock, note, home, done
        static func < (a: Beat, b: Beat) -> Bool { a.rawValue < b.rawValue }

        var title: String {
            switch self {
            case .asleep, .lock, .note: String(localized: "Kilit ekranında.")
            case .home, .done: String(localized: "Ana ekranında.")
            }
        }

        var line: String {
            switch self {
            case .asleep, .lock, .note: String(localized: "Telefonu eline aldığın an.")
            case .home, .done: String(localized: "Her kilidi açışında.")
            }
        }
    }

    @State private var beat: Beat
    /// The screen's light, 0 asleep … 1.
    @State private var wake: Double
    /// How many notifications are in.
    @State private var notesIn: Int
    /// How many home-screen widgets are in.
    @State private var widgetsIn: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Seen before (coming back): everything simply there.
    private let playedBefore: Bool

    init(model: OnboardingModel) {
        self.model = model
        let played = model.previewPlayed
        playedBefore = played
        _beat = State(initialValue: played ? .done : .asleep)
        _wake = State(initialValue: played ? 1 : 0)
        _notesIn = State(initialValue: played ? 9 : 0)
        _widgetsIn = State(initialValue: played ? 9 : 0)
    }

    private var draft: OnboardingDraft { model.draft }
    private var trackers: [Tracker] { draft.selectedTrackers }
    private var isUnlocked: Bool { beat >= .home }

    var body: some View {
        StepScaffold(model: model, showsWordmark: true) {
            VStack(alignment: .leading, spacing: 0) {
                headline
                phone
                    .padding(.top, 20)
                    .rise(1, base: 0.1, .phone)
            }
        } aside: {
            EmptyView()
        } action: {
            ZStack(alignment: .trailing) {
                // the lock screen told, they open the home screen themselves (Kaan 2026-12-09:
                // "don't switch by yourself; a sweet button, and on tap show the home screen")
                GoButton("Ana ekranını gör", action: openHome)
                    .opacity(lockTold ? 1 : 0)
                    .allowsHitTesting(lockTold)
                    .animation(Motion.ease(lockTold ? 0.8 : 0.35).delay(lockTold ? 0.5 : 0), value: lockTold)
                GoButton("Hadi kuralım", action: model.goNext)
                    .opacity(beat == .done ? 1 : 0)
                    .allowsHitTesting(beat == .done)
                    .animation(Motion.ease(0.8).delay(beat == .done && !playedBefore ? 0.8 : 0), value: beat)
            }
        }
        .contentShape(Rectangle())
        .simultaneousGesture(TapGesture().onEnded {
            // a tap while something is still arriving finishes it at once
            if beat > .asleep, beat < .home, !lockTold { finishLock() }
            else if beat == .home { finish() }
        })
        .task { await play() }
    }

    // MARK: The story

    private func play() async {
        guard beat == .asleep else { return }
        model.previewPlayed = true
        guard !reduceMotion else { finish(); return }
        // the phone rises asleep
        try? await Task.sleep(for: .seconds(1.1))
        guard step(to: .lock) else { return }
        Haptics.softBeat()
        withAnimation(.easeOut(duration: 0.9)) { wake = 1 }
        try? await Task.sleep(for: .seconds(2.2))
        // the notifications drop in, oldest first, each on top of the last
        guard step(to: .note) else { return }
        for i in 0..<notes.count {
            guard beat == .note, !Task.isCancelled else { return }
            withAnimation(.spring(response: 0.55, dampingFraction: 0.84)) { notesIn = i + 1 }
            Haptics.tick()
            try? await Task.sleep(for: .seconds(0.9))
        }
        // and it waits for them: "Ana ekranını gör" (see `openHome`)
    }

    /// The whole lock screen is in: the button to the home screen is offered.
    private var lockTold: Bool { beat == .note && notesIn >= notes.count }

    /// "Ana ekranını gör": it unlocks; the title turns once the unlock has settled, while the
    /// widgets come one after another.
    private func openHome() {
        Haptics.softBeat()
        guard step(to: .home) else { return }
        Task { await fillHome() }
    }

    private func fillHome() async {
        try? await Task.sleep(for: .seconds(0.8))
        for i in 0..<homeWidgets.count {
            guard beat == .home, !Task.isCancelled else { return }
            withAnimation(.spring(response: 0.85, dampingFraction: 0.9)) { widgetsIn = i + 1 }
            Haptics.tick()
            try? await Task.sleep(for: .seconds(0.6))
        }
        try? await Task.sleep(for: .seconds(0.6))
        _ = step(to: .done)
    }

    /// Moves the story on, unless it has been skipped or left.
    private func step(to next: Beat) -> Bool {
        guard !Task.isCancelled, beat < next, beat != .done else { return false }
        withAnimation(next == .home ? Motion.ease(0.9) : Motion.ease(0.7)) { beat = next }
        return true
    }

    /// A tap during the lock screen: all of it in place, the button offered.
    private func finishLock() {
        withAnimation(Motion.ease(0.8)) {
            wake = 1
            notesIn = 9
            beat = .note
        }
    }

    /// A tap during the home screen (or Reduce Motion): straight to the end.
    private func finish() {
        Haptics.tick()
        withAnimation(Motion.ease(0.8)) {
            wake = 1
            notesIn = 9
            widgetsIn = 9
            beat = .done
        }
    }

    // MARK: The words

    /// One title, rewritten by the pink full stop at each beat, and one quiet line under it.
    /// Room is kept for both from the start so the phone never moves.
    private var headline: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .leading) {
                Text(verbatim: "Ag").font(Typography.serif(44)).hidden()
                if beat > .asleep {
                    GroupWord(text: beat.title, size: 44, lit: false,
                              delay: playedBefore ? nil : 0)
                }
            }
            ZStack(alignment: .leading) {
                Text(verbatim: "Ag").hidden()
                if beat > .asleep {
                    Text(beat.line)
                        // keyed by the words: a beat that keeps the line doesn't fade it again
                        .id(beat.line)
                        .transition(.opacity.animation(Motion.ease(0.6).delay(0.4)))
                }
            }
            .font(Typography.body)
            .foregroundStyle(Palette.mute)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
                                           .init(color: .black, location: 0.66),
                                           .init(color: .black.opacity(0), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: room + geo.size.height + 30)
                        .padding(.horizontal, -room)
                }
                .padding(.top, -room)
        }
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

    /// The home screen, in real iPhone points (393 wide), few and to the point (Kaan
    /// 2026-12-09: no grid of small boxes; the day counts belong on the lock screen). Their goal
    /// in a wide widget across the top, the week of both of them at a glance; under it, on the
    /// left, where they are.
    private var homeScreen: some View {
        VStack(alignment: .leading, spacing: 22) {
            if let goal = homeGoal {
                WeekWidget(title: goal.title, me: [true, false, true], them: [true, true, true],
                           otherName: otherName)
                    .frame(width: 338, height: 158)
                    .modifier(Arrive(shown: widgetsIn > 0))
            }
            // where they are, and beside it who's ahead (Kaan 2026-12-09: a third, the leagues)
            HStack(spacing: 22) {
                if let place = homePlace {
                    PersonWidget(place)
                        .frame(width: 158, height: 158)
                        .modifier(Arrive(shown: widgetsIn > (homeGoal == nil ? 0 : 1)))
                }
                LeagueWidget(title: homeLeagueTitle, them: 5, me: 3, otherName: otherName)
                    .frame(width: 158, height: 158)
                    .modifier(Arrive(shown: widgetsIn > (homeGoal == nil ? 1 : 2)))
            }
        }
        .frame(width: 338, alignment: .leading)
        .padding(.top, 66)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    /// Their first goal, if they picked one.
    private var homeGoal: Tracker? { pickedTrackers.first { $0.style == .goal } }

    /// Where they are, always (Kaan 2026-12-09: the corner was empty when "Konum" wasn't
    /// picked; it's the one thing everyone wants to see).
    private var homePlace: StatusTile? {
        StatusTile(name: otherName, icon: .home, status: String(localized: "Evde"),
                   meta: String(localized: "4 saattir") + (sharesBattery ? " · %43" : ""))
    }

    /// Their first league, or a gentle one if they picked none.
    private var homeLeagueTitle: String {
        guard let league = pickedTrackers.first(where: { $0.style == .versus }) else {
            return String(localized: "Bulaşık")
        }
        return league.id == "poop" ? String(localized: "Tuvalet") : league.title
    }

    /// Everything that arrives on the home screen, in order.
    private var homeWidgets: [Int] { Array(0..<((homeGoal == nil ? 0 : 1) + (homePlace == nil ? 0 : 1) + 1)) }

    /// iOS's lock screen, full (Kaan 2026-12-09: "more on the lock screen"): the padlock, the
    /// date with an inline widget, the big clock, a row of their widgets (their person and two
    /// counters), the notifications about what they picked dropping in one by one, the
    /// flashlight and the camera.
    private var lockScreen: some View {
        VStack(spacing: 0) {
            Image(systemName: "lock.fill")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Palette.ink.opacity(0.85))
                .padding(.bottom, 8)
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
            .padding(.top, 30)
            Spacer(minLength: 0)
            HStack {
                LockButton(symbol: "flashlight.off.fill")
                Spacer()
                LockButton(symbol: "camera.fill")
            }
            .padding(.horizontal, 46)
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
        if live.contains(.place) { return (.home, String(localized: "Evde"), String(localized: "4 saattir") + battery) }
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
/// The wide goal widget: the goal, "bu hafta", the days of the week, and a row each for the
/// two of them, the days done lit in the app's pink, with the count at the end. Today is
/// Wednesday (the lock screen's date).
/// A league at a glance: its name, the two scores side by side, who's ahead.
private struct LeagueWidget: View {
    let title: String
    let them: Int
    let me: Int
    let otherName: String
    @Environment(\.neonTint) private var tint

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(tint.mark.color)
                Text(verbatim: title.uppercased(with: Locale(identifier: "tr")))
                    .font(.system(size: 10.5, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(Palette.ink.opacity(0.6))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                score(them, otherName, lead: them > me)
                Text(verbatim: "·")
                    .font(Typography.serif(30))
                    .foregroundStyle(Palette.ink.opacity(0.3))
                    .frame(maxWidth: .infinity)
                score(me, String(localized: "Sen"), lead: me > them)
            }
            Spacer(minLength: 0)
            Text("\(them > me ? otherName : String(localized: "Sen")) önde")
                .font(.system(size: 11))
                .foregroundStyle(Palette.mute)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(WidgetSurface(cornerRadius: 26))
    }

    private func score(_ n: Int, _ name: String, lead: Bool) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: "\(n)")
                .font(Typography.serif(42))
                .foregroundStyle(Palette.ink.opacity(lead ? 1 : 0.55))
            Text(verbatim: name)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Palette.ink.opacity(lead ? 0.8 : 0.45))
                .lineLimit(1)
        }
        .frame(width: 48)
    }
}

private struct WeekWidget: View {
    let title: String
    let me: [Bool]
    let them: [Bool]
    let otherName: String
    @Environment(\.neonTint) private var tint

    private static let days = ["P", "S", "Ç", "P", "C", "C", "P"]
    private var today: Int { me.count - 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: title)
                    .font(Typography.serif(21))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text("bu hafta")
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.mute)
            }
            Spacer(minLength: 0)
            VStack(spacing: 9) {
                row(label: nil, marks: nil)
                row(label: String(localized: "Sen"), marks: me)
                row(label: otherName, marks: them)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .background(WidgetSurface(cornerRadius: 26))
    }

    /// The day letters (no marks) or one person's week.
    private func row(label: String?, marks: [Bool]?) -> some View {
        HStack(spacing: 0) {
            Text(verbatim: label ?? "")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Palette.ink.opacity(0.8))
                .frame(width: 44, alignment: .leading)
            ForEach(0..<7, id: \.self) { i in
                Group {
                    if let marks {
                        dot(i < marks.count ? marks[i] : nil)
                    } else {
                        Text(verbatim: Self.days[i])
                            .font(.system(size: 10, weight: i == today ? .bold : .regular))
                            .foregroundStyle(Palette.ink.opacity(i == today ? 0.95 : 0.45))
                    }
                }
                .frame(maxWidth: .infinity)
            }
            Text(verbatim: marks.map { "\($0.filter { $0 }.count)" } ?? "")
                .font(Typography.serif(20))
                .foregroundStyle(Palette.ink)
                .frame(width: 26, alignment: .trailing)
        }
    }

    /// Done (lit pink), missed (an empty ring), or still to come (a faint point).
    @ViewBuilder
    private func dot(_ done: Bool?) -> some View {
        switch done {
        case true?:
            Circle().fill(tint.glow.color)
                .frame(width: 11, height: 11)
                .shadow(color: tint.glow.color.opacity(0.6), radius: 4)
        case false?:
            Circle().strokeBorder(Palette.ink.opacity(0.35), lineWidth: 1.2)
                .frame(width: 11, height: 11)
        case nil:
            Circle().fill(Palette.ink.opacity(0.18))
                .frame(width: 4, height: 4)
        }
    }
}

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




/// A round lock-screen widget: iOS's soft disc, a small symbol saying what it counts
/// (heart = together, hourglass = until), the number, "gün"; optionally a ring filling up.
/// The flashlight / camera buttons at the bottom of the lock screen.
private struct LockButton: View {
    let symbol: String
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 21, weight: .medium))
            .foregroundStyle(Palette.ink.opacity(0.9))
            .frame(width: 50, height: 50)
            .background(Circle().fill(Palette.ink.opacity(0.1)))
    }
}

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
