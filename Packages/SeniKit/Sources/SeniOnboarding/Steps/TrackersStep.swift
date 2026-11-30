import SeniCore
import SeniDesign
import SwiftUI

/// "Neyi sayalım?" A contact sheet of small line drawings, two to a row, divided by
/// hairlines (no boxes). Chosen ones are bright and their light is on; the rest sit back,
/// unlit. The last cell lets them write their own.
struct TrackersStep: View {
    let model: OnboardingModel
    @State private var isAdding = false
    @State private var newTitle = ""

    private let columns = [GridItem(.flexible(), spacing: 0), GridItem(.flexible(), spacing: 0)]

    var body: some View {
        StepScaffold(model: model, showsWordmark: true) {
            VStack(alignment: .leading, spacing: 0) {
                Title("Neyi\nsayalım?", size: 46)
                    .padding(.top, 14)
                    .rise(1)
                ScrollView(showsIndicators: false) {
                    LazyVGrid(columns: columns, spacing: 0) {
                        ForEach(Array(model.trackerOptions.enumerated()), id: \.element.id) { index, tracker in
                            cell(tracker, index: index).rise(index, base: 0.15)
                        }
                        ownCell(index: model.trackerOptions.count).rise(model.trackerOptions.count, base: 0.15)
                    }
                    .padding(.top, 20)
                    .padding(.bottom, 24)
                }
                .scrollBounceBehavior(.basedOnSize)
                // the sheet softens out at both ends (under the title, above the bottom row) instead of being cut
                .mask {
                    LinearGradient(stops: [.init(color: .black.opacity(0), location: 0),
                                           .init(color: .black, location: 0.05),
                                           .init(color: .black, location: 0.88),
                                           .init(color: .black.opacity(0), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
            }
        } aside: {
            Text("\(model.draft.trackerIDs.count) seçildi")
                .font(Typography.small)
                .foregroundStyle(Palette.mute)
                .contentTransition(.numericText())
                .animation(Motion.ease(0.4), value: model.draft.trackerIDs.count)
        } action: {
            GoButton(isEnabled: model.canContinue, action: model.goNext)
        }
        .alert("Ne sayalım?", isPresented: $isAdding) {
            TextField("Örn. Kim bulaşığı yıkadı", text: $newTitle)
            Button("Ekle") {
                withAnimation(Motion.ease(0.5)) { model.addCustomTracker(newTitle) }
                newTitle = ""
            }
            Button("Vazgeç", role: .cancel) { newTitle = "" }
        }
    }

    private func cell(_ tracker: Tracker, index: Int) -> some View {
        let isOn = model.draft.trackerIDs.contains(tracker.id)
        return Button {
            withAnimation(Motion.ease(0.45)) { model.toggle(tracker) }
        } label: {
            VStack(spacing: 12) {
                TrackerArt(for: tracker, isLit: isOn)
                    .frame(height: 70)
                Text(verbatim: tracker.title)
                    .font(Typography.serif(17))
                    .tracking(-0.2)
                    .foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2, reservesSpace: true)
                    .minimumScaleFactor(0.85)
            }
            .opacity(isOn ? 1 : 0.3)
            .padding(.top, 20)
            .padding(.bottom, 14)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .topTrailing) {
                SelectionDot(isOn: isOn)
                    .padding(.top, 14)
                    .padding(.trailing, 10)
            }
            .sheetLines(index: index)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityLabel(Text(verbatim: tracker.title))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func ownCell(index: Int) -> some View {
        Button { isAdding = true } label: {
            VStack(spacing: 12) {
                TrackerArt(.pen, isLit: false)
                    .frame(height: 70)
                    .opacity(0.45)
                Text("Kendin yaz")
                    .font(Typography.serif(17))
                    .tracking(-0.2)
                    .foregroundStyle(Palette.mute)
                    .lineLimit(2, reservesSpace: true)
            }
            .padding(.top, 20)
            .padding(.bottom, 14)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .sheetLines(index: index)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }
}

private extension View {
    /// Contact-sheet hairlines: a line above every cell, and one between the two columns.
    func sheetLines(index: Int) -> some View {
        overlay(alignment: .top) { Hairline() }
            .overlay(alignment: .leading) {
                if index.isMultiple(of: 2) == false {
                    Rectangle().fill(Palette.hairline).frame(width: 1).padding(.vertical, 14)
                }
            }
    }
}
