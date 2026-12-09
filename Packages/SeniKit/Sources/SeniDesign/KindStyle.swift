import SeniCore
import SwiftUI

/// How each connection kind looks: its mark and its light.
///
/// Only `.love` in v1. When the friend modes come back (see ConnectionKind), their looks were:
/// bff = `.rings` (two linked loops) in `.mint`, crew = `.loops` (three small loops) in `.amber`.
/// Keep those exact drawings: they live in Neon.swift (`ThreadFigure.rings` / `.loops`).
public extension ConnectionKind {
    var figure: ThreadFigure {
        switch self {
        case .love: .heart
        }
    }

    var tint: NeonTint {
        switch self {
        case .love: .rose
        }
    }
}
