#if os(iOS)
import SeniCloud
import SeniCore
import SeniDesign
import SwiftUI

/// The top of every sheet: a serif title, an optional quiet line under it, a round close button.
struct SheetHeader: View {
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).displayStyle(32).fixedSize(horizontal: false, vertical: true)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 13.5))
                        .foregroundStyle(Palette.mute)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            RoundIconButton("xmark", label: "Kapat", size: 36) { dismiss() }
        }
        .padding(.top, 26)
    }
}

extension View {
    /// The house sheet: aged black, rounded, a drag indicator.
    func seniSheet(_ detents: Set<PresentationDetent> = [.large]) -> some View {
        self
            .presentationDetents(detents)
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(34)
            .presentationBackground(Palette.background)
            .preferredColorScheme(.dark)
    }

    /// Scrolling content fades out under the sheet's grabber.
    func sheetTopFade() -> some View {
        overlay(alignment: .top) {
            LinearGradient(stops: [.init(color: Palette.background, location: 0), .init(color: Palette.background, location: 0.45),
                                   .init(color: Palette.background.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                .frame(height: 44)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
    }
}

/// "Durumun": every state as a tile with its drawing; the current one is lit. One tap sets it.
struct StatusPicker: View {
    let current: String?
    let onPick: (PresenceState) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var picked: String?

    private let options: [PresenceState] = [.home, .out, .onTheWay, .sleeping, .working, .coffee, .studying]
    private let columns = [GridItem(.flexible(), spacing: Tile.gap), GridItem(.flexible(), spacing: Tile.gap)]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                SheetHeader(title: "Şu an\nneredesin?",
                            subtitle: "Otomatik durum açıksa bir sonraki değişimde kendiliğinden güncellenir.")
                LazyVGrid(columns: columns, spacing: Tile.gap) {
                    ForEach(options.dropLast(), id: \.self) { state in option(state).frame(height: 112) }
                }
                .padding(.top, 22)
                if let last = options.last {
                    option(last).frame(height: 84).padding(.top, Tile.gap)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 30)
        }
        .sheetTopFade()
        .seniSheet([.large])
        .sensoryFeedback(.selection, trigger: picked)
    }

    private func option(_ state: PresenceState) -> some View {
        let isOn = state.rawValue == (picked ?? current)
        return Button {
            picked = state.rawValue
            onPick(state)
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(260))
                dismiss()
            }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    StatusLook.icon(state.rawValue).view.frame(height: 40, alignment: .leading)
                    Spacer(minLength: 0)
                    SelectionDot(isOn: isOn)
                }
                Spacer(minLength: 6)
                Text(verbatim: state.title)
                    .font(Typography.serif(19))
                    .foregroundStyle(Palette.ink)
            }
            .opacity(isOn ? 1 : 0.78)
            .tile(padding: 14, glow: isOn ? 1 : 0, glowAt: .topLeading, radius: 22)
        }
        .buttonStyle(TilePressStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// A date on a tile: the live answer on top ("12 gün sonra"), the wheel, then Kaydet / Kaldır.
struct DatePickSheet: View {
    enum Mode { case future, past }

    let title: LocalizedStringKey
    let mode: Mode
    @State var date: Date
    let range: ClosedRange<Date>
    let onClear: (() -> Void)?
    let onDone: (Date) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.neonTint) private var tint

    init(title: LocalizedStringKey, mode: Mode, date: Date, range: ClosedRange<Date>, onClear: (() -> Void)? = nil,
         onDone: @escaping (Date) -> Void) {
        self.title = title
        self.mode = mode
        _date = State(initialValue: min(max(date, range.lowerBound), range.upperBound))
        self.range = range
        self.onClear = onClear
        self.onDone = onDone
    }

    private var days: Int {
        let cal = Calendar(identifier: .gregorian)
        let d = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: date)).day ?? 0
        return abs(d)
    }

    private var answer: String {
        if days == 0 { return String(localized: "Bugün") }
        return mode == .future ? String(localized: "\(days) gün sonra") : String(localized: "\(days) gün önce")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SheetHeader(title: title)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: answer)
                    .font(Typography.serif(30))
                    .tracking(-0.6)
                    .foregroundStyle(Palette.ink)
                    .contentTransition(.numericText())
                    .animation(Motion.ease(0.3), value: days)
                Text(verbatim: date.formatted(.dateTime.day().month(.wide).year().weekday(.wide).locale(Locale(identifier: "tr_TR"))))
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.mute)
                    .padding(.top, 2)
                DatePicker("", selection: $date, in: range, displayedComponents: .date)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
                    .frame(height: 170)
                    .clipped()
                    .padding(.top, 10)
                    .environment(\.locale, Locale(identifier: "tr_TR"))
            }
            .tile(padding: 18, glow: 0.5, glowAt: .topLeading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 20)
            Spacer(minLength: 16)
            Button { onDone(date); dismiss() } label: {
                Text("Kaydet")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Palette.background)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(Capsule().fill(Palette.ink))
            }
            .buttonStyle(TilePressStyle())
            if let onClear {
                Button { onClear(); dismiss() } label: {
                    Text("Tarihi kaldır")
                        .font(.system(size: 14.5))
                        .foregroundStyle(Palette.mute)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
                .buttonStyle(TilePressStyle())
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .seniSheet([.height(onClear == nil ? 500 : 546)])
    }
}
#endif

#if os(iOS)
/// Before the system's notification prompt: say what will arrive (and that nothing else will).
struct NotificationPrimer: View {
    let snapshot: CornerSnapshot?
    let onAllow: () -> Void
    @Environment(\.dismiss) private var dismiss

    private var title: String {
        let name = snapshot?.partner.map { HomeCopy.first($0.name) }
        switch snapshot?.kind ?? .love {
        case .love: return name.map { String(localized: "\($0) seni özlediğinde haberin olsun.") }
            ?? String(localized: "Seni özlediğinde haberin olsun.")
        case .bff: return name.map { String(localized: "\($0) seni dürttüğünde haberin olsun.") }
            ?? String(localized: "Seni dürttüğünde haberin olsun.")
        case .crew: return String(localized: "Biri herkesi çağırdığında haberin olsun.")
        }
    }

    private var detail: String {
        switch snapshot?.kind ?? .love {
        case .love: String(localized: "Özledim, kalp atışı ve eve varınca. Başka hiçbir şey gelmez.")
        case .bff: String(localized: "Dürtünce, kalp atışı ve eve varınca. Başka hiçbir şey gelmez.")
        case .crew: String(localized: "Biri herkesi çağırınca ve eve varınca. Başka hiçbir şey gelmez.")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ThreadMark(snapshot?.kind.figure ?? .heart, delay: 0.25, duration: 1.4, width: 3)
                .frame(height: 110)
                .padding(.horizontal, -20)
                .padding(.top, 34)
            Text(verbatim: title)
                .displayStyle(30)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
            Text(verbatim: detail)
                .font(.system(size: 14))
                .foregroundStyle(Palette.mute)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
            Spacer(minLength: 20)
            Button {
                dismiss()
                onAllow()
            } label: {
                Text("Bildirimleri aç")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Palette.background)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(Capsule().fill(Palette.ink))
            }
            .buttonStyle(TilePressStyle())
            Button { dismiss() } label: {
                Text("Şimdi değil")
                    .font(.system(size: 14.5))
                    .foregroundStyle(Palette.mute)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
            }
            .buttonStyle(TilePressStyle())
            .padding(.top, 4)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 10)
        .seniSheet([.height(470)])
        .interactiveDismissDisabled(false)
    }
}
#endif
