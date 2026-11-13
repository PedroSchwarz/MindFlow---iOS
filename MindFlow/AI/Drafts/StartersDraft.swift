import Foundation
import FoundationModels

/// First questions for a custom topic, for Home.
@Generable(description: "First questions a learner could ask about a topic")
nonisolated struct StartersDraft: Codable, Sendable {
    @Guide(description: "Concrete, curious questions, each under 60 characters", .count(4))
    var questions: [String]

    /// Trimmed, non-empty, at most `CustomTopic.starterCount`.
    var cleaned: [String] {
        questions
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .prefix(CustomTopic.starterCount)
            .map(\.self)
    }
}
