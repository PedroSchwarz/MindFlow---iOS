import Foundation

/// What the model made of one attempt at saying a phrase.
nonisolated struct PronunciationFeedback: Codable, Equatable, Sendable {
    /// How close it came. Coarse on purpose: finer scores vary from one try
    /// to the next.
    enum Rating: String, Codable, CaseIterable, Sendable {
        case good, close, tryAgain
    }

    static let maxTips = 3

    /// What the learner said, as the model heard it.
    var heard: String
    var rating: Rating
    /// The sounds to work on, one short sentence each; empty when good.
    var tips: [String]

    /// Trimmed, with at most `maxTips` non-empty tips.
    var cleaned: PronunciationFeedback {
        PronunciationFeedback(
            heard: heard.trimmingCharacters(in: .whitespacesAndNewlines),
            rating: rating,
            tips: tips
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .prefix(Self.maxTips)
                .map(\.self)
        )
    }
}
