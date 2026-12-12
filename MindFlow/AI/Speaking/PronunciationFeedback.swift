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

    /// Trimmed, with at most `maxTips` distinct, non-empty tips as plain
    /// text.
    var cleaned: PronunciationFeedback {
        var seen = Set<String>()
        return PronunciationFeedback(
            heard: heard.trimmingCharacters(in: .whitespacesAndNewlines),
            rating: rating,
            tips: tips
                .map(Self.plain)
                .filter { !$0.isEmpty && seen.insert($0).inserted }
                .prefix(Self.maxTips)
                .map(\.self)
        )
    }

    /// `tip` without the Markdown the model sometimes writes (shown as is)
    /// or a language tag it copies from the prompt, like "en-US".
    private static func plain(_ tip: String) -> String {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        let text = (try? AttributedString(markdown: tip, options: options)).map { String($0.characters) } ?? tip
        return text
            .replacing(/\s*\(?\b[a-z]{2,3}-[A-Z]{2}\b\)?\s*$/, with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
