#if os(iOS)
import SeniCloud
import SeniCore
import SeniDesign
import SwiftUI

/// The trackers, live: the same contact sheet as onboarding (drawings, hairlines, no boxes),
/// with each cell showing its value. "Kim önde" cells: tap = +1 for me, hold = −1.
struct TrackerSheet: View {
    let snapshot: CornerSnapshot
    let onBump: (String, Int) -> Void
    let onPickReunion: () -> Void

    private let columns = [GridItem(.flexible(), spacing: 0), GridItem(.flexible(), spacing: 0)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 0) {
            ForEach(Array(snapshot.trackers.enumerated()), id: \.element.id) { index, t in
                cell(t, index: index)
            }
        }
        .overlay(alignment: .bottom) { Hairline() }
    }

    private func cell(_ t: CornerSnapshot.TrackerState, index: Int) -> some View {
        VStack(spacing: 10) {
            TrackerArt(for: t.tracker, isLit: true)
                .frame(height: 56)
            Text(verbatim: t.title)
                .font(.system(size: 12.5))
                .foregroundStyle(Palette.mute)
                .multilineTextAlignment(.center)
                .lineLimit(2, reservesSpace: true)
            value(t)
                .frame(minHeight: 34)
        }
        .padding(.top, 18)
        .padding(.bottom, 16)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .top) { Hairline() }
        .overlay(alignment: .leading) {
            if !index.isMultiple(of: 2) {
                Rectangle().fill(Palette.hairline).frame(width: 1).padding(.vertical, 14)
            }
        }
        .contentShape(Rectangle())
        .modifier(CellAction(style: t.style, onTap: { tap(t) }, onHold: { if t.style == .versus { onBump(t.id, -1) } }))
        .accessibilityElement(children: .combine)
    }

    private func tap(_ t: CornerSnapshot.TrackerState) {
        switch t.style {
        case .versus: onBump(t.id, 1)
        case .daysUntil: onPickReunion()
        default: break
        }
    }

    @ViewBuilder
    private func value(_ t: CornerSnapshot.TrackerState) -> some View {
        switch t.style {
        case .daysSince:
            // "Kaç yıllık arkadaşız" / "Grup kaç yıllık" read better in years
            if t.title.contains("yıl"), snapshot.daysTogether >= 365 {
                big("\(snapshot.daysTogether / 365)", unit: String(localized: "yıl"))
            } else {
                big("\(snapshot.daysTogether)", unit: String(localized: "gün"))
            }
        case .daysUntil:
            if let days = snapshot.daysUntilReunion {
                big(days == 0 ? String(localized: "Bugün") : "\(days)", unit: days == 0 ? nil : String(localized: "gün"))
            } else {
                Text("Tarih seç")
                    .font(Typography.small)
                    .foregroundStyle(Palette.ink)
                    .padding(.bottom, 3)
                    .overlay(alignment: .bottom) { Rectangle().fill(Palette.hairline).frame(height: 1) }
            }
        case .versus:
            score(t)
        case .distance:
            if let km = snapshot.partner?.km {
                big(km < 10 ? km.formatted(.number.precision(.fractionLength(1))) : "\(Int(km.rounded()))", unit: "km")
            } else {
                Text("Konum kapalı")
                    .font(Typography.small)
                    .foregroundStyle(Palette.mute)
            }
        case .steps:
            stepsLine
        }
    }

    private func big(_ number: String, unit: String?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(verbatim: number)
                .font(Typography.serif(28))
                .tracking(-0.6)
                .foregroundStyle(Palette.ink)
                .contentTransition(.numericText())
            if let unit {
                Text(verbatim: unit).font(.system(size: 12)).foregroundStyle(Palette.mute)
            }
        }
    }

    /// "3 · 5", me first; in a group, me vs the leader.
    private func score(_ t: CornerSnapshot.TrackerState) -> some View {
        let mine = t.count(for: snapshot.me)
        let theirs = snapshot.others.map { t.count(for: $0.id) }.max() ?? 0
        return VStack(spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: "\(mine)").contentTransition(.numericText(value: Double(mine)))
                Text(verbatim: "·").foregroundStyle(Palette.mute)
                Text(verbatim: "\(theirs)").contentTransition(.numericText(value: Double(theirs)))
            }
            .font(Typography.serif(28))
            .foregroundStyle(Palette.ink)
            Text("dokun +1").font(.system(size: 10.5)).foregroundStyle(Palette.faint)
        }
        .animation(Motion.ease(0.4), value: mine)
    }

    private var stepsLine: some View {
        let mine = snapshot.myself?.status?.steps
        let theirs = snapshot.partner?.status?.steps
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: mine.map(HomeCopy.steps) ?? "–")
            Text(verbatim: "·").foregroundStyle(Palette.mute)
            Text(verbatim: theirs.map(HomeCopy.steps) ?? "–")
        }
        .font(Typography.serif(20))
        .foregroundStyle(Palette.ink)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }
}

/// Tap and long-press on a tracker cell, with a light press and haptics.
private struct CellAction: ViewModifier {
    let style: Tracker.Style
    let onTap: () -> Void
    let onHold: () -> Void
    @State private var taps = 0

    func body(content: Content) -> some View {
        content
            .onTapGesture {
                taps += 1
                onTap()
            }
            .onLongPressGesture(minimumDuration: 0.5) { onHold() }
            .sensoryFeedback(.impact(weight: .light), trigger: taps)
    }
}

/// The status picker: every state as its drawing, two per row, chosen one lit with the underline.
struct StatusPicker: View {
    let current: String?
    let onPick: (PresenceState) -> Void
    @Environment(\.dismiss) private var dismiss

    private let options: [PresenceState] = [.home, .out, .onTheWay, .sleeping, .working, .coffee, .studying]
    private let columns = [GridItem(.flexible(), spacing: 0), GridItem(.flexible(), spacing: 0)]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Şu an\nneredesin?")
                .displayStyle(38)
                .padding(.top, 30)
            Text("Otomatik durum açıksa bir sonraki değişimde kendiliğinden güncellenir.")
                .font(Typography.small)
                .foregroundStyle(Palette.mute)
                .padding(.top, 8)
            ScrollView(showsIndicators: false) {
                LazyVGrid(columns: columns, spacing: 0) {
                    ForEach(Array(options.enumerated()), id: \.element) { index, state in
                        let isOn = state.rawValue == current
                        Button {
                            onPick(state)
                            dismiss()
                        } label: {
                            VStack(spacing: 10) {
                                StatusLook.icon(state.rawValue).view.frame(width: 96)
                                Text(verbatim: state.title)
                                    .font(Typography.serif(19))
                                    .foregroundStyle(Palette.ink)
                                    .padding(.bottom, 8)
                                    .overlay(alignment: .bottom) { if isOn { NeonUnderline().frame(width: 36) } }
                            }
                            .opacity(isOn ? 1 : 0.6)
                            .padding(.vertical, 16)
                            .frame(maxWidth: .infinity)
                            .overlay(alignment: .top) { Hairline() }
                            .overlay(alignment: .leading) {
                                if !index.isMultiple(of: 2) { Rectangle().fill(Palette.hairline).frame(width: 1).padding(.vertical, 14) }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .padding(.top, 18)
            }
        }
        .padding(.horizontal, 28)
        .presentationDetents([.large])
        .presentationBackground(Palette.background)
        .preferredColorScheme(.dark)
        .sensoryFeedback(.selection, trigger: current)
    }
}

/// A date in a quiet sheet (wheel), with "Tamam" and an optional "Kaldır".
struct DatePickSheet: View {
    let title: LocalizedStringKey
    @State var date: Date
    let range: ClosedRange<Date>
    let onClear: (() -> Void)?
    let onDone: (Date) -> Void
    @Environment(\.dismiss) private var dismiss

    init(title: LocalizedStringKey, date: Date, range: ClosedRange<Date>, onClear: (() -> Void)? = nil,
         onDone: @escaping (Date) -> Void) {
        self.title = title
        _date = State(initialValue: date)
        self.range = range
        self.onClear = onClear
        self.onDone = onDone
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                if let onClear {
                    Button("Kaldır") { onClear(); dismiss() }
                        .font(.system(size: 16))
                        .foregroundStyle(Palette.mute)
                }
                Spacer()
                Text(title).font(Typography.serif(17)).foregroundStyle(Palette.ink)
                Spacer()
                Button("Tamam") { onDone(date); dismiss() }
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Palette.ink)
            }
            .padding(.horizontal, 24)
            .padding(.top, 18)
            DatePicker("", selection: $date, in: range, displayedComponents: .date)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "tr_TR"))
        }
        .presentationDetents([.height(300)])
        .presentationBackground(Palette.surface)
        .preferredColorScheme(.dark)
    }
}
#endif
