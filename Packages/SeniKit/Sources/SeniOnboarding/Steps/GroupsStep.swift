import SeniCore
import SeniDesign
import SwiftUI

/// The four groups, told as a small story.
///
/// Intro: "seni'de takip edebileceğin her şey, dört grupta toplanır." arrives at reading pace,
/// then the four groups as a contents list (no rules between rows: Kaan didn't like them): the number sparks,
/// the name writes itself in letter by letter, its lines follow, and its little drawing pens
/// itself in on the right. One group at a time, in reading order. "Başlayalım".
/// Then the first name swells and glows, the others and the sentence fade away, and it rises
/// to the top of its own slide: "Takip etmek istediklerini seç." and its choices (the tracker
/// contact sheet, a size smaller). "Tamam" dissolves the slide and the next name writes itself
/// in. Only one group is on screen at a time once choosing starts.
struct GroupsStep: View {
    let model: OnboardingModel

    @State private var choosing = false
    /// The intro has finished arriving (the button shows).
    @State private var introDone = false
    /// The first name swells just before it moves; the open group stays lit.
    @State private var swelled = false
    /// The intro plays slowly once; after that everything is already there.
    @State private var instant = false
    /// "Başlayalım" pressed: everything but the first name folds up into it, before it moves
    /// (Kaan 2026-12-09: the words sinking out of focus while the name slid up over them).
    @State private var folded = false
    /// Going to the next (or previous) slide: this one gathers itself up and leaves first,
    /// bottom to top, and only then the next one writes itself in (Kaan 2026-12-09: the old
    /// slide crossfading under the new one left a ghost of its words).
    @State private var leaving = false
    /// "Geç" is on offer: from a moment after the page arrives until the last name comes
    /// (Kaan 2026-12-09: moved here from the first screen).
    @State private var skipOffered = false
    /// Each skip dissolves the intro to its finished state (see `skip`).
    @State private var take = 0
    /// Which place the "Konum" cell is showing (its word and its drawing turn together).
    @State private var placeIndex = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var active: TrackerGroup { model.activeGroup }

    private static let lead = String(localized: "seni'de takip edebileceğin her şey, dört grupta toplanır.")
    private static let leadStart = 0.4
    /// The opening sentence arrives briskly (Kaan: it felt slow at 1.35).
    private static let leadPace = 0.65
    /// When each name starts writing in, on the slow intro. Strictly one thing at a time
    /// (Kaan: the next number came while the last group was still arriving): the sentence
    /// settles, then the number (1 s before its name), the name, its two lines, and only once
    /// the second line has landed does the next number come (3 s apart; 4.2 then 3.5 still felt slow).
    private static func nameDelay(_ group: TrackerGroup) -> Double {
        leadStart + PhraseReveal.timing(lead, step: leadPace).last + 2.0 + Double(group.rawValue) * 3.85
    }
    /// The lines under a name wait until the name has finished: every letter in, and the last
    /// one cooled from pink to ink (letters 0.055 s apart, each cools 0.3 s after landing over
    /// 0.8 s). Only then do the eyes move on (Kaan: the lines came while the name still glowed).
    private static func linesStart(_ group: TrackerGroup) -> Double {
        nameDelay(group) + 0.055 * Double(group.name.count) + 1.15
    }
    /// The lines under the names: slower and softer than the house entrance.
    private static let lineEntrance = Entrance(duration: 0.95, distance: 8, blur: 6)

    /// "Başlayalım" is running: the others leave one after another instead of all at once.
    @State private var departing = false

    private func departure(_ order: Int) -> AnyTransition {
        .asymmetric(insertion: .opacity,
                    removal: AnyTransition.modifier(active: Depart(amount: 1), identity: Depart(amount: 0))
                        .animation(Motion.ease(1.1).delay(departing ? 0.12 * Double(order) : 0)))
    }

    var body: some View {
        StepScaffold(model: model, showsWordmark: true, onBack: back) {
            VStack(alignment: .leading, spacing: 0) {
                if !choosing {
                    PhraseReveal(Self.lead, start: instant ? 0 : Self.leadStart, step: instant ? 0 : Self.leadPace,
                                 font: Typography.serifRegular(19), color: Palette.ink.opacity(0.62), wordSpacing: 5)
                        .frame(maxWidth: 330, alignment: .leading)
                        .padding(.top, 10)
                        .padding(.bottom, 26)
                        .modifier(Fold(amount: folded ? 1 : 0, rows: -1))
                        .animation(Motion.ease(0.7), value: folded)
                        .transition(.asymmetric(insertion: .opacity,
                                                removal: AnyTransition.opacity.combined(with: .offset(y: -14))
                                                    .animation(Motion.ease(0.9))))
                }
                ForEach(TrackerGroup.allCases) { group in
                    if !choosing || group == active {
                        row(group)
                            .modifier(Fold(amount: folded && group != active ? 1 : 0,
                                           rows: group.rawValue - active.rawValue))
                            .animation(Motion.ease(0.75).delay(folded ? 0.09 * Double(abs(group.rawValue - active.rawValue)) : 0),
                                       value: folded)
                            .modifier(Leave(amount: leaving && choosing ? 1 : 0))
                            .animation(Motion.ease(0.6).delay(leaving ? 0.22 : 0), value: leaving)
                            .transition(departure(group.rawValue))
                    }
                    if choosing && group == active {
                        PhraseReveal(String(localized: "Takip etmek istediklerini seç."), start: 0.95, step: 1,
                                     font: Typography.body, color: Palette.mute, wordSpacing: 4)
                            .padding(.top, 10)
                            .modifier(Leave(amount: leaving ? 1 : 0))
                            .animation(Motion.ease(0.6).delay(leaving ? 0.11 : 0), value: leaving)
                            .id("hint-\(group.rawValue)")
                            .transition(.opacity)
                        // nothing here is a commitment: said right where the choosing happens
                        Text("Sonra hep değiştirebilirsin.")
                            .font(Typography.small)
                            .foregroundStyle(Palette.faint)
                            .padding(.top, 4)
                            .rise(0, base: 1.9)
                            .modifier(Leave(amount: leaving ? 1 : 0))
                            .animation(Motion.ease(0.6).delay(leaving ? 0.11 : 0), value: leaving)
                            .id("later-\(group.rawValue)")
                            .transition(.opacity)
                        Group {
                            if group == .now { livePicker } else { picker(group) }
                        }
                        .background {
                            // a quiet line landscape behind the choices, out to the screen's edges
                            GroupDecor(group: group,
                                       chosen: group == .now ? Set(model.draft.chosenLive.map(\.rawValue))
                                                             : model.draft.trackerIDs)
                                .padding(.horizontal, -28)
                        }
                        .modifier(Leave(amount: leaving ? 1 : 0))
                        .animation(Motion.ease(0.6), value: leaving)
                        .id(group)
                        .transition(.opacity)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: choosing ? .top : .center)
            .padding(.bottom, choosing ? 0 : 30)
            .id(take)
            .transition(.opacity)
        } aside: {
            if choosing {
                Text("\(chosenCount) seçildi")
                    .font(Typography.small)
                    .foregroundStyle(Palette.mute)
                    .contentTransition(.numericText())
                    .animation(Motion.ease(0.4), value: chosenCount)
                    .transition(.opacity)
            }
        } action: {
            ZStack(alignment: .trailing) {
                // "Başlayalım" steps aside as soon as the story moves on…
                GoButton("Başlayalım", action: start)
                    .opacity(introDone && !swelled ? 1 : 0)
                    .allowsHitTesting(introDone && !swelled)
                    .animation(Motion.ease(introDone && !swelled ? 0.6 : 0.35), value: swelled)
                    .animation(Motion.ease(0.6), value: introDone)
                skipButton
                // …and "Tamam" comes once the slide has settled
                GoButton(active == .leagues ? "Bitti" : "Tamam", action: done)
                    .opacity(choosing ? 1 : 0)
                    .allowsHitTesting(choosing)
                    .animation(Motion.ease(0.6).delay(choosing ? 1.1 : 0), value: choosing)
            }
        }
        .task { await playIntro() }
        .task { await offerSkip() }
    }

    /// "Geç" (the way films do "Skip Intro"): a quiet word in the very spot where "Başlayalım"
    /// will be. Pressed, the intro dissolves to its finished state and the finger is right on
    /// the button.
    private var skipButton: some View {
        let shown = skipOffered && !introDone
        return Button(action: skip) {
            Text("Geç")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Palette.mute)
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .opacity(shown ? 0.75 : 0)
        .animation(.easeInOut(duration: 0.8), value: shown)
        .allowsHitTesting(shown)
    }

    private func offerSkip() async {
        guard !instant, !model.groupsPlayed, !reduceMotion else { return }
        try? await Task.sleep(for: .seconds(1.0))
        guard !Task.isCancelled, !introDone else { return }
        skipOffered = true
        // gone as the last name arrives: from there the rest is a moment away
        try? await Task.sleep(for: .seconds(Self.nameDelay(.leagues) - 1.0))
        skipOffered = false
    }

    private func skip() {
        Haptics.tick()
        skipOffered = false
        withAnimation(.easeInOut(duration: 0.8)) {
            instant = true
            take += 1
        }
        withAnimation(Motion.ease(0.6).delay(0.5)) { introDone = true }
    }

    private var chosenCount: Int {
        active == .now ? model.draft.chosenLive.count : model.selectedCount(in: active)
    }

    // MARK: The names

    // The intro, from first principles (2026-12-08): one anchor per row, not two. Each row is
    // a line drawing on the left, then the name and its lines on one shared edge: the
    // drawing is read first (pictures are taken in faster than numbers or words), the name
    // carries the weight, the lines explain. The opening sentence is quieter than the names
    // so the four names are what the eye lands on. No numbers here: "dört grupta" already
    // says how many, and the slides that follow count "01 — 04".

    /// The row's drawing, and how much it is set in from the name.
    private static let glyphSize = CGSize(width: 54, height: 42)

    private func size(_ group: TrackerGroup) -> CGFloat {
        guard choosing else { return swelled && group == active ? 50 : 42 }
        return 56
    }

    private func row(_ group: TrackerGroup) -> some View {
        HStack(alignment: .top, spacing: 14) {
            if !choosing {
                // the drawing pens itself in first, then the name writes itself beside it
                GroupGlyph(group: group, delay: instant ? nil : Self.nameDelay(group) - 0.9,
                           lit: swelled && group == active)
                    .frame(width: Self.glyphSize.width, height: Self.glyphSize.height)
                    .padding(.top, 6)
                    .transition(.opacity)
            }
            nameBlock(group)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, choosing ? 0 : 14)

        .padding(.top, choosing ? 14 : 0)
        .opacity(swelled && !choosing && group != active ? 0.3 : 1)
        .accessibilityElement(children: .combine)
    }

    private func nameBlock(_ group: TrackerGroup) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // "01 — 04" only once the slides start (the intro has just the names)
            VStack(alignment: .leading, spacing: 0) {
            if choosing {
                Text(verbatim: "\(group.index)  —  \(String(format: "%02d", TrackerGroup.allCases.count))")
                    .font(Typography.mono)
                    .foregroundStyle(Palette.faint)
                    .padding(.bottom, 6)
                    .transition(.opacity.animation(Motion.ease(0.6).delay(0.9)))
            }
            GroupWord(text: group.name, size: size(group), lit: swelled && group == active,
                      delay: instant ? nil : (choosing ? 0.3 : Self.nameDelay(group)))
            }
            if !choosing {
                // the line under the name comes in its two halves: the first, then the second
                VStack(alignment: .leading, spacing: 2) {
                    let halves = group.line(for: model.draft.kind).components(separatedBy: "\n")
                    ForEach(Array(halves.enumerated()), id: \.offset) { i, half in
                        // one line each, a touch smaller if it must (a too-long line pushed the
                        // whole page off-centre)
                        Text(verbatim: half)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Palette.mute)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .rise(0, base: instant ? 0 : Self.linesStart(group) + 0.85 * Double(i), Self.lineEntrance)
                    }
                }
                .padding(.top, 4)
                .opacity(folded ? 0 : 1)
                .animation(Motion.ease(0.6), value: folded)
                .transition(.opacity)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: The choices

    private let columns = [GridItem(.flexible(), spacing: 0), GridItem(.flexible(), spacing: 0)]

    private func picker(_ group: TrackerGroup) -> some View {
        let options = model.options(in: group)
        return ScrollView(showsIndicators: false) {
            LazyVGrid(columns: columns, spacing: 0) {
                ForEach(Array(options.enumerated()), id: \.element.id) { index, tracker in
                    cell(tracker, index: index).rise(index, base: 1.15)
                }
            }
            .padding(.top, 18)
            .padding(.bottom, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .mask {
            LinearGradient(stops: [.init(color: .black.opacity(0), location: 0),
                                   .init(color: .black, location: 0.04),
                                   .init(color: .black, location: 0.9),
                                   .init(color: .black.opacity(0), location: 1)],
                           startPoint: .top, endPoint: .bottom)
        }
        .frame(maxHeight: .infinity)
    }

    private func cell(_ tracker: Tracker, index: Int) -> some View {
        let isOn = model.draft.trackerIDs.contains(tracker.id)
        return Button {
            withAnimation(Motion.ease(0.45)) { model.toggle(tracker) }
        } label: {
            VStack(spacing: 9) {
                TrackerArt(for: tracker, isLit: isOn)
                    .frame(height: 52)
                Text(verbatim: tracker.title)
                    .font(Typography.serif(15))
                    .tracking(-0.2)
                    .foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2, reservesSpace: true)
                    .minimumScaleFactor(0.85)
            }
            .opacity(isOn ? 1 : 0.3)
            .padding(.top, 16)
            .padding(.bottom, 10)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .topTrailing) {
                SelectionDot(isOn: isOn)
                    .padding(.top, 12)
                    .padding(.trailing, 8)
            }
            .sheetLines(index: index)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityLabel(Text(verbatim: tracker.title))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: "Şu an." choices

    private var livePicker: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                LazyVGrid(columns: columns, spacing: 0) {
                    ForEach(Array(LiveShare.allCases.enumerated()), id: \.element) { index, share in
                        liveCell(share, index: index).rise(index, base: 1.15)
                    }
                }
            }
            .padding(.top, 18)
            .padding(.bottom, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxHeight: .infinity)
        .task {
            guard !reduceMotion else { return }
            // waits for the cells to arrive before it starts turning
            try? await Task.sleep(for: .seconds(2.6))
            while !Task.isCancelled {
                withAnimation(Motion.ease(0.7)) { placeIndex = (placeIndex + 1) % PlaceWord.places.count }
                try? await Task.sleep(for: .seconds(2.2))
            }
        }
    }

    private func liveCell(_ share: LiveShare, index: Int) -> some View {
        let isOn = model.draft.chosenLive.contains(share)
        return Button {
            withAnimation(Motion.ease(0.45)) {
                var chosen = model.draft.chosenLive
                if isOn { chosen.remove(share) } else { chosen.insert(share) }
                model.draft.chosenLive = chosen
            }
        } label: {
            VStack(spacing: 7) {
                Group {
                    switch share {
                    case .place:
                        ZStack {
                            PlaceWord.places[placeIndex].icon
                                .id(placeIndex)
                                .transition(.asymmetric(
                                    insertion: .opacity.combined(with: .scale(scale: 0.92)),
                                    removal: .opacity.combined(with: .scale(scale: 1.04))))
                        }
                    case .moving: StatusIcon.onTheWay.view
                    case .sleep: StatusIcon.sleeping.view
                    case .battery: BatteryIcon()
                    }
                }
                .frame(height: 52)
                // the place word sits beside the title ("Konum işte"), never over the drawing
                // (Kaan: in the corner it touched the picture, and shrinking the picture to make
                // room put it off-centre)
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(verbatim: share.title)
                        .font(Typography.serif(15))
                        .tracking(-0.2)
                        .foregroundStyle(Palette.ink)
                    if share == .place {
                        PlaceWord(index: placeIndex, isOn: isOn)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            }
            .opacity(isOn ? 1 : 0.3)
            .padding(.top, 16)
            .padding(.bottom, 12)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .topTrailing) {
                SelectionDot(isOn: isOn)
                    .padding(.top, 12)
                    .padding(.trailing, 8)
            }
            .sheetLines(index: index)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityLabel(Text(verbatim: share.title))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: Flow

    private func playIntro() async {
        if model.groupsPlayed || reduceMotion {
            // coming back (from the phone): straight onto the group they were on
            instant = true
            introDone = true
            swelled = model.groupsPlayed
            choosing = model.groupsPlayed
            return
        }
        for group in TrackerGroup.allCases {
            let wait = Self.nameDelay(group) - (group.rawValue == 0 ? 0 : Self.nameDelay(TrackerGroup(rawValue: group.rawValue - 1)!))
            try? await Task.sleep(for: .seconds(wait))
            if Task.isCancelled || instant { return }
            Haptics.softBeat()
        }
        try? await Task.sleep(for: .seconds(1.7))
        if instant { return }
        introDone = true
    }

    private func start() {
        model.activeGroup = .now
        Task {
            // the first name swells and lights up, a thread of light draws itself under it…
            withAnimation(Motion.ease(0.9)) { swelled = true }
            Haptics.signature(for: model.draft.kind.figure)
            try? await Task.sleep(for: .seconds(0.45))
            // the rest folds up into it, nearest first, and is gone before it moves
            folded = true
            try? await Task.sleep(for: .seconds(1.05))
            // …then the sentence and the other names leave one after another (falling softly
            // out of focus) while it rises to the top of its own slide
            departing = true
            withAnimation(Motion.ease(1.3)) { choosing = true }
            model.groupsPlayed = true
            try? await Task.sleep(for: .seconds(1.6))
            departing = false
            folded = false
        }
    }

    private func open(_ group: TrackerGroup) {
        guard !leaving else { return }
        Task {
            leaving = true
            try? await Task.sleep(for: .seconds(0.85))
            // the next slide arrives on its own entrances (its name writes itself in, then the
            // hint, then the choices), into an empty page
            var quiet = Transaction()
            quiet.disablesAnimations = true
            withTransaction(quiet) {
                model.activeGroup = group
                leaving = false
            }
            Haptics.softBeat()
        }
    }

    private func done() {
        // the "Şu an." choice counts once it has been seen (it decides what is asked after sign-up)
        if active == .now { model.draft.liveShares = model.draft.chosenLive }
        if let next = TrackerGroup(rawValue: active.rawValue + 1) {
            open(next)
        } else {
            model.goNext()
        }
    }

    private func back() {
        guard choosing else { return model.goBack() }
        if let previous = TrackerGroup(rawValue: active.rawValue - 1) {
            open(previous)
        } else {
            // back to the four names, already in place
            instant = true
            introDone = true
            folded = false
            withAnimation(Motion.ease(0.8)) {
                choosing = false
                swelled = false
            }
        }
    }
}

// MARK: - Pieces

private extension TrackerGroup {
    var name: String {
        switch self {
        case .now: String(localized: "Şu an.")
        case .numbers: String(localized: "Sayılar.")
        case .goals: String(localized: "Hedefler.")
        case .leagues: String(localized: "Ligler.")
        }
    }

    var index: String { String(format: "%02d", rawValue + 1) }

    /// One short line under each name in the intro.
    func line(for kind: ConnectionKind) -> String {
        String(localized: lineValue(for: kind))
    }

    // Each line stands on its own (never a sentence broken over two lines). Written as a
    // friend would say it: what you'll see, plainly, and why it's nice. Nothing
    // promised that the slides don't offer (no alarm: "Şu an." has no alarm choice).
    private func lineValue(for kind: ConnectionKind) -> String.LocalizationValue {
        switch self {
        case .now: "Evde mi, işte mi, uyuyor mu, yolda mı…\nYazıp sormana gerek kalmadan, her an ekranında."
        case .numbers:
            "Birlikte kaçıncı gününüz, aranız kaç km…\nKavuşmaya kalan gün, her sabah ekranında."
        case .goals:
            "Spor, ders, kitap, erken kalkmak…\nİkiniz de görünce yarıda bırakmak zor."
        case .leagues: "Tuvalet ligi, kahve sırası, geç kalma…\nKimin önde olduğunu her an ikiniz de görün."
        }
    }
}

/// A group's name, letter by letter: each letter comes up out of a blur, a moment after the
/// one before it, lit pink as it lands and cooling to ink a beat later, so a warm glow rides
/// along with the writing (no second pass over the word afterwards: Kaan, the eye had already
/// gone down to the lines and was pulled back up). Lit = a soft bloom of
/// the tint behind it (the open group). `delay: nil` = already there, no entrance.
private struct GroupWord: View {
    let text: String
    let size: CGFloat
    let lit: Bool
    let delay: Double?

    @State private var shown = false
    /// The letters have cooled from the pink they land in to ink.
    @State private var cooled = false
    @Environment(\.neonTint) private var tint

    private var letters: [String] { text.map(String.init) }

    var body: some View {
        word
            .background {
                // the open group's glow, low behind the letters
                Capsule()
                    .fill(tint.bloom.color)
                    .blur(radius: 34)
                    .opacity(lit ? 0.16 : 0)
                    .scaleEffect(x: 1.1, y: 0.8)
                    .animation(Motion.ease(0.9), value: lit)
            }
            .fixedSize()
            .task {
                guard let delay else { shown = true; cooled = true; return }
                try? await Task.sleep(for: .seconds(delay))
                shown = true
                cooled = true
            }
            .accessibilityLabel(Text(verbatim: text))
    }

    private var word: some View {
        HStack(spacing: 0) {
            ForEach(Array(letters.enumerated()), id: \.offset) { i, letter in
                // the full stop keeps the pink the letters land in, like the dot over the
                // wordmark's i (Kaan 2026-12-09: the page had no colour of its own)
                let stop = letter == "." && i == letters.count - 1
                Text(verbatim: letter)
                    .foregroundStyle(cooled && !stop ? Palette.ink : tint.glow.color)
                    .shadow(color: tint.glow.color.opacity(cooled ? (stop ? 0.55 : 0) : 0.85), radius: stop ? 6 : 10)
                    .animation(delay == nil ? nil : .easeOut(duration: 0.8).delay(Double(i) * 0.055 + 0.3), value: cooled)
                    .opacity(shown ? 1 : 0)
                    .blur(radius: shown ? 0 : 9)
                    .offset(y: shown ? 0 : size * 0.45)
                    .animation(delay == nil ? nil : Motion.ease(1.0).delay(Double(i) * 0.055), value: shown)
            }
        }
        .modifier(SerifSize(size: size))
    }
}

/// Leaving the intro: fades, sinks a little and goes out of focus.
private struct Depart: ViewModifier {
    let amount: Double
    func body(content: Content) -> some View {
        content
            .opacity(1 - amount)
    }
}

/// A slide leaving: drawn up a little, softening and fading (the same gathering motion as the
/// intro's fold).
private struct Leave: ViewModifier {
    let amount: Double
    func body(content: Content) -> some View {
        content
            .opacity(1 - amount)
            .blur(radius: 3 * amount)
            .scaleEffect(1 - 0.04 * amount, anchor: .topLeading)
            .offset(y: -18 * amount)
    }
}

/// Folding up into the first name: drawn up toward it (further for rows further away), a
/// little smaller, softening and fading, so the list gathers into the one name that goes on.
private struct Fold: ViewModifier {
    let amount: Double
    /// How many rows below the first name (negative: above it).
    let rows: Int
    func body(content: Content) -> some View {
        content
            .opacity(1 - amount)
            .blur(radius: 3 * amount)
            .scaleEffect(1 - 0.06 * amount, anchor: rows < 0 ? .bottomLeading : .topLeading)
            .offset(y: -CGFloat(rows) * 22 * amount)
    }
}

/// Serif at an animatable size, so a name can grow and shrink smoothly while it moves.
private struct SerifSize: ViewModifier, Animatable {
    var size: CGFloat
    var animatableData: CGFloat {
        get { size }
        set { size = newValue }
    }

    func body(content: Content) -> some View {
        content
            .font(Typography.serif(size))
            .tracking(-size * 0.03)
    }
}

private extension View {
    /// Contact-sheet hairlines: a line above every cell, and one between the two columns.
    func sheetLines(index: Int) -> some View {
        overlay(alignment: .top) { Hairline() }
            .overlay(alignment: .leading) {
                if index.isMultiple(of: 2) == false {
                    Rectangle().fill(Palette.hairline).frame(width: 1).padding(.vertical, 12)
                }
            }
    }
}

/// The "Konum" cell's small word in its top-left corner: where they might be right now,
/// changing softly every couple of seconds (evde → işte → sporda → okulda…) together with the
/// cell's drawing, so one plain word ("Konum") still says everything it covers.
private struct PlaceWord: View {
    let index: Int
    let isOn: Bool

    struct Place {
        let word: String
        let icon: AnyView
    }

    static let places: [Place] = [
        Place(word: String(localized: "evde"), icon: AnyView(StatusIcon.home.view)),
        Place(word: String(localized: "işte"), icon: AnyView(StatusIcon.working.view)),
        Place(word: String(localized: "sporda"), icon: AnyView(TrackerArt(.dumbbell, isLit: true))),
        Place(word: String(localized: "okulda"), icon: AnyView(StatusIcon.studying.view)),
        Place(word: String(localized: "dışarıda"), icon: AnyView(StatusIcon.out.view)),
    ]

    @Environment(\.neonTint) private var tint

    var body: some View {
        ZStack(alignment: .leading) {
            // the longest word holds the room, so the title beside it never moves
            // (Kaan: "Konum" shifted every time the word changed)
            ForEach(Self.places.indices, id: \.self) { i in
                Text(verbatim: Self.places[i].word).hidden()
            }
            Text(verbatim: Self.places[index].word)
                .id(index)
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .offset(y: 5)),
                    removal: .opacity.combined(with: .offset(y: -5))))
        }
        .font(Typography.serif(14).italic())
        .foregroundStyle(isOn ? tint.glow.color.opacity(0.9) : Palette.faint)
        .animation(Motion.ease(0.5), value: isOn)
        .accessibilityHidden(true)
    }
}
