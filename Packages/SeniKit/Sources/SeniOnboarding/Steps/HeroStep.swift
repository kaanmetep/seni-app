import SeniCore
import SeniDesign
import SwiftUI

/// Second screen: the app introduced in three small scenes, tailored to the choice,
/// separated by threads of light, played one after another (see the timing below). Each scene has its own composition:
///   1. three status cards scattered like photos on a table, text below
///   2. two notification cards sliding in on the left, text on the right
///   3. text on the left, a big number counting up on the right
struct HeroStep: View {
    let model: OnboardingModel

    private var intro: OnboardingCopy.Intro { model.copy.intro }
    private var figure: ThreadFigure { model.draft.kind.figure }

    /// Pacing. Each scene arrives briskly; its title lands, then its sentence comes in word
    /// group by word group at reading pace ("Evde mi," "yolda mı," … "Hep ana ekranında.").
    /// The moment the last group appears, a thread of light (1.45 s) starts drawing to the next
    /// scene, which starts just before the thread ends.
    ///   scene 1 → sentence → thread → scene 2 → sentence → thread → scene 3 → sentence → finale
    /// Coming back to this screen plays a compressed version: nobody waits twice.
    private struct Pace {
        let scene1, thread1, scene2, thread2, scene3, finale: Double
        /// When each scene's sentence starts, and how fast it reads (1 = reading pace).
        let see, touch, count: Double
        let step: Double

        /// Title → sentence gap, and how long after the last group the thread starts.
        private static let titleLead = 0.3, threadAfter = 0.25, threadToScene = 1.1

        static func first(_ intro: OnboardingCopy.Intro) -> Pace {
            let read = { (text: String) in PhraseReveal.timing(text).last }
            let scene1 = 0.1
            let see = scene1 + 0.45 + titleLead
            let thread1 = see + read(intro.seeDetail) + threadAfter
            let scene2 = thread1 + threadToScene
            let touch = scene2 + 0.32 + titleLead
            let thread2 = touch + read(intro.touchDetail) + threadAfter
            let scene3 = thread2 + threadToScene
            let count = scene3 + 0.1 + titleLead
            let finale = count + read(intro.countDetail) + 0.6
            return Pace(scene1: scene1, thread1: thread1, scene2: scene2, thread2: thread2, scene3: scene3,
                        finale: finale, see: see, touch: touch, count: count, step: 1)
        }

        static let again = Pace(scene1: 0.1, thread1: 0.45, scene2: 0.6, thread2: 1.0, scene3: 1.15, finale: 1.7,
                                see: 0.2, touch: 0.7, count: 1.25, step: 0.15)
    }

    @State private var pace: Pace

    init(model: OnboardingModel) {
        self.model = model
        _pace = State(initialValue: model.heroPlayed ? .again : .first(model.copy.intro))
    }

    private var scene1: Double { pace.scene1 }
    private var thread1: Double { pace.thread1 }
    private var scene2: Double { pace.scene2 }
    private var thread2: Double { pace.thread2 }
    private var scene3: Double { pace.scene3 }
    private var finale: Double { pace.finale }

    var body: some View {
        StepScaffold(model: model, showsWordmark: true, bottomDelay: finale) {
            VStack(alignment: .leading, spacing: 0) {
                seeScene
                Spacer(minLength: 8)
                ThreadDivider(delay: thread1)
                Spacer(minLength: 8)
                touchScene
                Spacer(minLength: 8)
                ThreadDivider(delay: thread2)
                Spacer(minLength: 8)
                countScene
                Spacer(minLength: 8)
                MoreLine(delay: finale)
                    .padding(.top, 22)
                Spacer(minLength: 4)
            }
            .padding(.top, 6)
        } action: {
            GoButton("Başlayalım", action: model.goNext)
        }
        .onAppear { model.heroPlayed = true }
    }

    // MARK: Scene 1: scattered status cards

    private var seeScene: some View {
        VStack(alignment: .leading, spacing: 14) {
            ZStack(alignment: .leading) {
                ForEach(Array(intro.cards.enumerated()), id: \.offset) { index, card in
                    DroppedCard(card: card, index: index, delay: scene1 + Double(index) * 0.13)
                }
            }
            .frame(height: 136, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            SceneText(title: intro.seeTitle, detail: intro.seeDetail, titleAt: scene1 + 0.45, detailAt: pace.see, step: pace.step)
        }
    }

    // MARK: Scene 2: notification cards + text

    private var touchScene: some View {
        HStack(alignment: .center, spacing: 32) {
            ZStack(alignment: .topLeading) {
                ForEach(Array(intro.notes.enumerated().reversed()), id: \.offset) { index, note in
                    NoteCard(name: note.name, text: note.text, time: note.time, figure: figure)
                        .frame(width: 184)
                        .rotationEffect(.degrees(index == 0 ? -2 : 3))
                        .offset(x: CGFloat(index) * 14, y: CGFloat(index) * 46)
                        .opacity(index == 0 ? 1 : 0.7)
                        .rise(index, base: scene2 + Double(index) * 0.1)
                }
            }
            .frame(width: 184, height: 100, alignment: .topLeading)
            .padding(.leading, -6)
            SceneText(title: intro.touchTitle, detail: intro.touchDetail, titleAt: scene2 + 0.32, detailAt: pace.touch, step: pace.step)
        }
    }

    // MARK: Scene 3: text + big number

    private var countScene: some View {
        HStack(alignment: .center, spacing: 16) {
            SceneText(title: intro.countTitle, detail: intro.countDetail, titleAt: scene3 + 0.1, detailAt: pace.count, step: pace.step)
            Spacer(minLength: 0)
            Group {
                switch intro.number {
                case .count(let n, let suffix): CountUpNumber(n, suffix: suffix, delay: scene3 + 0.25)
                case .score(let a, let b): ScoreNumber(a, b)
                }
            }
            // fixed slot so the counting digits never push the text around
            .frame(width: 150, alignment: .trailing)
            .rise(1, base: scene3)
        }
    }
}

/// Serif title over one quiet line. The title rises in whole; the line follows word group by
/// word group (`PhraseReveal`).
private struct SceneText: View {
    let title: LocalizedStringKey
    let detail: String
    let titleAt: Double
    let detailAt: Double
    let step: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(Typography.serif(22))
                .tracking(-0.3)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .rise(0, base: titleAt)
            PhraseReveal(detail, start: detailAt, step: step)
        }
    }
}

/// A status card that drops onto the table: falls a little, turns, settles at its angle.
private struct DroppedCard: View {
    let card: OnboardingCopy.Intro.Card
    let index: Int
    let delay: Double

    @State private var landed = false

    /// Resting positions: loosely fanned, like photos tossed on a table.
    private var rest: (x: CGFloat, y: CGFloat, angle: Double) {
        switch index {
        case 0: (0, 10, -5)
        case 1: (114, 0, 3.5)
        default: (228, 12, -2.5)
        }
    }

    var body: some View {
        StatusTile(name: card.name, icon: card.icon, status: card.status, meta: card.meta)
            .frame(width: 112, height: 120)
            .shadow(color: .black.opacity(0.5), radius: 14, y: 10)
            .rotationEffect(.degrees(landed ? rest.angle : rest.angle - 9))
            .offset(x: rest.x, y: landed ? rest.y : rest.y - 22)
            .opacity(landed ? 1 : 0)
            .scaleEffect(landed ? 1 : 1.06)
            .onAppear {
                withAnimation(.spring(duration: 0.75, bounce: 0.12).delay(delay)) { landed = true }
            }
            .accessibilityElement(children: .combine)
    }
}

/// "ve çok daha fazlası." — the closing whisper. It opens from left to right and a band of
/// light glides across it (again every few seconds).
private struct MoreLine: View {
    let delay: Double

    @State private var reveal: CGFloat = 0
    @State private var sweep: CGFloat = -0.4
    @Environment(\.neonTint) private var tint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 3) {
            Text("ve çok daha fazlası.")
                .font(Typography.serifRegular(19))
                .foregroundStyle(Palette.ink.opacity(0.82))
                .overlay {
                    // the gliding light, clipped to the letters
                    GeometryReader { geo in
                        LinearGradient(colors: [.clear, tint.core.color, tint.glow.color.opacity(0.9), .clear],
                                       startPoint: .leading, endPoint: .trailing)
                            .frame(width: geo.size.width * 0.35)
                            .offset(x: geo.size.width * sweep)
                    }
                    .mask {
                        Text("ve çok daha fazlası.").font(Typography.serifRegular(19))
                    }
                    .shadow(color: tint.glow.color.opacity(0.8), radius: 6)
                }
        }
        // open from left to right
        .mask(alignment: .leading) {
            GeometryReader { geo in
                LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.8),
                                       .init(color: .clear, location: 1)],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: geo.size.width * 1.25 * reveal)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task {
            if reduceMotion { reveal = 1; return }
            try? await Task.sleep(for: .seconds(delay))
            withAnimation(.timingCurve(0.3, 0, 0.2, 1, duration: 0.95)) { reveal = 1 }
            try? await Task.sleep(for: .seconds(0.45))
            while !Task.isCancelled {
                var reset = Transaction()
                reset.disablesAnimations = true
                withTransaction(reset) { sweep = -0.4 }
                withAnimation(.easeInOut(duration: 1.3)) { sweep = 1.05 }
                try? await Task.sleep(for: .seconds(6))
            }
        }
        .accessibilityLabel(Text("ve çok daha fazlası"))
    }
}
