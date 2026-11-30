import SwiftUI

/// A sentence that arrives the way it is read: one word group at a time
/// ("Evde mi," → "yolda mı," → "uyuyor mu." → "Hep ana ekranında."), each group rising in
/// softly. Groups end at commas and full stops. Use `PhraseReveal.timing` to know when the
/// last group lands (e.g. to start what comes next).
public struct PhraseReveal: View {
    let text: String
    let start: Double
    let step: Double
    let font: Font
    let color: Color
    let wordSpacing: CGFloat

    /// - Parameters:
    ///   - start: seconds until the first group appears.
    ///   - step: 1 = reading pace; smaller is quicker (0 = all at once).
    public init(_ text: String, start: Double, step: Double = 1, font: Font = .system(size: 14),
                color: Color = Palette.mute, wordSpacing: CGFloat = 3.8) {
        self.text = text
        self.start = start
        self.step = step
        self.font = font
        self.color = color
        self.wordSpacing = wordSpacing
    }

    /// The entrance of a single group: short, small, a little blur.
    static let entrance = Entrance(duration: 0.6, distance: 5, blur: 4)

    // MARK: Timing

    /// Word groups, split after commas, full stops, question and exclamation marks.
    public static func groups(_ text: String) -> [[String]] {
        var groups: [[String]] = [], current: [String] = []
        for word in text.split(separator: " ").map(String.init) {
            current.append(word)
            if let last = word.last, ",.?!:;".contains(last) {
                groups.append(current)
                current = []
            }
        }
        if !current.isEmpty { groups.append(current) }
        return groups
    }

    /// How long a reader stays on a group before the next one comes: a beat per group,
    /// a little per word, a longer breath after a full stop.
    static func readTime(_ group: [String]) -> Double {
        let ends = group.last?.last.map { ".?!".contains($0) } ?? false
        return 0.18 + 0.17 * Double(group.count) + (ends ? 0.15 : 0)
    }

    /// Seconds (after `start`) at which each group appears, and when the last one appears.
    public static func timing(_ text: String, step: Double = 1) -> (offsets: [Double], last: Double) {
        var offsets: [Double] = [], t = 0.0
        for group in groups(text) {
            offsets.append(t * step)
            t += readTime(group)
        }
        return (offsets, offsets.last ?? 0)
    }

    // MARK: View

    private struct Word: Identifiable {
        let id: Int
        let text: String
        let delay: Double
    }

    private var words: [Word] {
        let groups = Self.groups(text)
        let offsets = Self.timing(text, step: step).offsets
        var words: [Word] = []
        for (g, group) in groups.enumerated() {
            for word in group {
                words.append(Word(id: words.count, text: word, delay: start + offsets[g]))
            }
        }
        return words
    }

    public var body: some View {
        FlowLayout(spacing: wordSpacing, lineSpacing: 2) {
            ForEach(words) { word in
                Text(verbatim: word.text)
                    .font(font)
                    .foregroundStyle(color)
                    .fixedSize()
                    .rise(0, base: word.delay, Self.entrance)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: text))
    }
}

/// Lays words out left to right and wraps them like text.
struct FlowLayout: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.reduce(0) { $0 + $1.height } + lineSpacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width.map { min($0, width) } ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.items {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: .unspecified)
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row { var items: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = rows[rows.count - 1].items.isEmpty ? size.width : rows[rows.count - 1].width + spacing + size.width
            if needed > width, !rows[rows.count - 1].items.isEmpty {
                rows.append(Row())
            }
            var row = rows[rows.count - 1]
            row.width = row.items.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.items.append(index)
            rows[rows.count - 1] = row
        }
        return rows.filter { !$0.items.isEmpty }
    }
}
