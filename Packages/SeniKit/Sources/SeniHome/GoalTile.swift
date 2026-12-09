#if os(iOS)
import SeniCloud
import SeniCore
import SeniDesign
import SwiftUI

/// A goal ("Spor günleri"): this week, Monday to Sunday, one row of seven dots per person.
/// A lit dot = they did it that day; today's dot is ringed. Tap anywhere = I did it today
/// (tap again to take it back). Resets every Monday on its own (it only ever shows this week).
struct GoalTile: View {
    let tracker: CornerSnapshot.TrackerState
    let snapshot: CornerSnapshot
    let onToggle: () -> Void
    @State private var taps = 0
    @Environment(\.neonTint) private var tint

    private var today: Date { Date() }
    private var todayIndex: Int { GoalWeek.index(of: today) }
    private var doneToday: Bool { tracker.didMark(snapshot.me, on: today) }

    /// Me first, then everyone else in join order.
    private var people: [(id: UUID, name: String)] {
        let me = snapshot.myself.map { [(id: $0.id, name: String(localized: "Sen"))] } ?? []
        return me + snapshot.others.map { (id: $0.id, name: HomeCopy.first($0.name)) }
    }

    private static let dayLetters = ["P", "S", "Ç", "P", "C", "C", "P"]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 6) {
                TileCaption(tracker.title, lines: 1)
                Spacer(minLength: 4)
                TrackerArt(TrackerArt.motif(for: tracker.tracker), isLit: doneToday)
                    .frame(width: 40, height: 28)
                    .padding(.top, -4)
            }
            VStack(spacing: 9) {
                weekRow(name: "", marks: nil)
                ForEach(people, id: \.id) { person in
                    weekRow(name: person.name, marks: tracker.week(for: person.id, today: today))
                }
            }
            .padding(.top, 10)
            Text(doneToday ? "Bugün tamam · geri almak için dokun" : "Bugün yaptıysan dokun")
                .font(.system(size: 11))
                .foregroundStyle(doneToday ? Palette.ink.opacity(0.7) : Palette.faint)
                .padding(.top, 10)
                .contentTransition(.opacity)
        }
        .tile(glow: doneToday ? 0.45 : 0, glowAt: .bottomLeading)
        .contentShape(Rectangle())
        .onTapGesture {
            taps += 1
            onToggle()
        }
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
        .animation(Motion.ease(0.45), value: doneToday)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(tracker.title), bu hafta \(tracker.week(for: snapshot.me, today: today).filter { $0 }.count) gün"))
        .accessibilityAction(named: Text(doneToday ? "Bugünü geri al" : "Bugün yaptım")) { onToggle() }
    }

    /// Name, seven dots, the week's count. `marks: nil` = the day-letter header.
    private func weekRow(name: String, marks: [Bool]?) -> some View {
        HStack(spacing: 10) {
            Text(verbatim: name)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Palette.ink.opacity(0.8))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: 54, alignment: .leading)
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { d in
                    Group {
                        if let marks { dot(on: marks[d], day: d) } else {
                            Text(verbatim: Self.dayLetters[d])
                                .font(.system(size: 9.5, weight: d == todayIndex ? .bold : .medium))
                                .foregroundStyle(d == todayIndex ? Palette.ink.opacity(0.85) : Palette.faint)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Text(verbatim: marks.map { "\($0.filter { $0 }.count)" } ?? "")
                .font(Typography.serif(16))
                .foregroundStyle(Palette.ink)
                .contentTransition(.numericText())
                .frame(width: 22, alignment: .trailing)
        }
    }

    private func dot(on: Bool, day: Int) -> some View {
        let isToday = day == todayIndex
        let future = day > todayIndex
        return ZStack {
            if isToday {
                Circle().strokeBorder(Palette.ink.opacity(0.55), lineWidth: 1).frame(width: 18, height: 18)
            }
            Circle()
                .fill(on ? tint.mark.color : .clear)
                .overlay(Circle().strokeBorder(on ? .clear : Palette.ink.opacity(future ? 0.1 : 0.22), lineWidth: 1))
                .frame(width: on ? 11 : (future ? 6 : 9), height: on ? 11 : (future ? 6 : 9))
                .shadow(color: on ? tint.glow.color.opacity(0.75) : .clear, radius: 6)
        }
        .frame(height: 18)
    }
}
#endif
