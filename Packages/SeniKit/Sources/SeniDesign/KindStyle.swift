import SeniCore
import SwiftUI

/// How each connection kind looks: its mark and its light.
public extension ConnectionKind {
    var figure: ThreadFigure {
        switch self {
        case .love: .heart
        case .bff: .rings
        case .crew: .loops
        }
    }

    var tint: NeonTint {
        switch self {
        case .love: .rose
        case .bff: .mint
        case .crew: .amber
        }
    }

    /// Position on the "who" wheel; also the order tints blend in.
    var wheelIndex: Int { Self.allCases.firstIndex(of: self) ?? 0 }

    /// Tint for a continuous wheel position (e.g. 0.5 = halfway from partner to friend).
    static func tint(at position: CGFloat) -> NeonTint {
        NeonTint.blend(allCases.map(\.tint), at: position)
    }
}
