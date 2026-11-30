import SeniCloud
import SeniCore
import SeniDesign
import SwiftUI

/// Sign-up comes only after the user has invested and seen what they made: a tile sums it up
/// (who, how long, what we count), then Sign in with Apple saves it on the server and the invite follows.
struct SaveStep: View {
    let model: OnboardingModel
    @State private var isSignedIn = false

    var body: some View {
        StepScaffold(model: model, showsWordmark: true) {
            VStack(alignment: .leading, spacing: 0) {
                ThreadMark(model.draft.kind.figure, delay: 0.2, duration: 1.6, width: 3.4)
                    .frame(maxHeight: 150)
                    .padding(.horizontal, -28)
                    .padding(.top, 4)
                    .rise(0)
                Spacer(minLength: 8)
                Title("Son bir\nadım.", size: 52)
                    .rise(0)
                Subtitle(verbatim: model.copy.saveSubtitle)
                    .padding(.top, 12)
                    .frame(maxWidth: 300, alignment: .leading)
                    .rise(1)
                SummaryTile(draft: model.draft)
                    .padding(.top, 26)
                    .padding(.horizontal, -8)
                    .rise(2)
                Group {
                    if isSignedIn {
                        PillButton(.filled, action: { Task { await model.createCorner() } }) {
                            Text("Devam et")
                        }
                    } else {
                        AppleSignInButton { result in
                            switch result {
                            case .success:
                                isSignedIn = true
                                Task { await model.createCorner() }
                            case .failure(let error):
                                model.errorText = error.message
                            }
                        }
                    }
                }
                .disabled(model.isWorking)
                .overlay {
                    if model.isWorking {
                        Capsule().fill(Palette.background.opacity(0.55))
                        ProgressView().tint(Palette.ink)
                    }
                }
                .padding(.top, 26)
                .rise(3)
                if let error = model.errorText {
                    Text(verbatim: error)
                        .font(Typography.small)
                        .foregroundStyle(Palette.ink.opacity(0.85))
                        .padding(.top, 14)
                        .transition(.opacity)
                }
                Text("Devam ederek Kullanım Koşulları'nı ve Gizlilik Politikası'nı kabul edersin. Tam konumun hiçbir zaman kimseyle paylaşılmaz.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Palette.mute.opacity(0.75))
                    .lineSpacing(2)
                    .padding(.top, 18)
                    .rise(4)
                LegalLinks()
                    .padding(.top, 10)
                    .rise(4)
                Spacer().frame(height: 14)
            }
            .animation(Motion.ease(0.4), value: model.errorText)
        } action: {
            EmptyView()
        }
        .task { isSignedIn = await SeniCloud.shared.isSignedIn }
    }
}

/// What the user made during onboarding, on one tile: who with, since when, what we count.
private struct SummaryTile: View {
    let draft: OnboardingDraft

    private var caption: String {
        switch draft.kind {
        case .love: String(localized: "Sevgilinle")
        case .bff: String(localized: "Arkadaşınla")
        case .crew: String(localized: "Grubunla")
        }
    }

    private var names: String {
        let me = draft.myName.trimmed
        let other = draft.otherName.trimmed
        if draft.kind == .crew { return other.isEmpty ? String(localized: "Grubun") : other }
        return other.isEmpty ? me : "\(me) & \(other)"
    }

    private var days: String {
        let n = DayCount.days(from: draft.since)
        switch draft.kind {
        case .love: return String(localized: "\(n) gündür birlikte")
        case .bff: return String(localized: "\(n) gündür arkadaş")
        case .crew: return String(localized: "\(n) gündür bir arada")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TileCaption(caption)
            Text(verbatim: names)
                .font(Typography.serif(27))
                .tracking(-0.6)
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.top, 8)
            Text(verbatim: days)
                .font(.system(size: 13.5))
                .foregroundStyle(Palette.mute)
                .padding(.top, 3)
            if !draft.selectedTrackers.isEmpty {
                HStack(spacing: 8) {
                    ForEach(draft.selectedTrackers.prefix(5)) { t in
                        TrackerArt(for: t, isLit: true)
                            .frame(width: 36, height: 24)
                            .frame(width: 52, height: 40)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Palette.chip.opacity(0.7)))
                    }
                }
                .padding(.top, 16)
            }
        }
        .tile(padding: 18, glow: 0.7, glowAt: .topTrailing)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// "Koşullar · Gizlilik", quiet underlined links.
struct LegalLinks: View {
    var body: some View {
        HStack(spacing: 14) {
            Link("Koşullar", destination: Legal.terms)
            Text(verbatim: "·").foregroundStyle(Palette.faint)
            Link("Gizlilik", destination: Legal.privacy)
        }
        .font(.system(size: 11.5, weight: .medium))
        .foregroundStyle(Palette.mute)
        .tint(Palette.mute)
    }
}

enum Legal {
    static let terms = URL(string: "https://getseni.app/terms")!
    static let privacy = URL(string: "https://getseni.app/privacy")!
}
