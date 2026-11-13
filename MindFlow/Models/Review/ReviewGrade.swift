import Foundation

/// How well a card was remembered, from forgotten to effortless.
nonisolated enum ReviewGrade: String, CaseIterable, Sendable {
    case again, hard, good, easy

    /// SM-2's quality score: 0-5, with 3 and up a successful recall.
    var quality: Int {
        switch self {
        case .again: 1
        case .hard: 3
        case .good: 4
        case .easy: 5
        }
    }
}
