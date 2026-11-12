import Foundation
import FoundationModels

/// A learning path as a model plans it, before it's stored: the on-device
/// model fills it through guided generation, Gemini through a schema of the
/// same shape (see `GeminiProvider`).
@Generable(description: "A learning path: a goal broken into lessons taken in order")
nonisolated struct PathPlanDraft: Codable, Sendable {
    @Guide(description: "The path, under 40 characters")
    var title: String
    @Guide(description: "What the learner gets out of it, in one sentence")
    var summary: String
    @Guide(description: "Lessons in order, each building on the ones before it", .count(3...7))
    var steps: [PathPlanDraftStep]
    @Guide(description: "Only when the goal is to understand and speak a language: its BCP 47 tag, like de-DE. Leave it out for anything else, including studying a language's history, literature or linguistics")
    var practiceLanguage: String?
}

@Generable
nonisolated struct PathPlanDraftStep: Codable, Sendable {
    @Guide(description: "The lesson topic, under 40 characters")
    var title: String
    @Guide(description: "What the learner can do after it, in one sentence")
    var objective: String
}

/// A checked plan: trimmed, with 3 to 7 usable steps.
nonisolated struct PathPlan: Equatable, Sendable {
    struct Step: Equatable, Sendable {
        let title: String
        let objective: String
    }

    static let minSteps = 3
    static let maxSteps = 7

    let title: String
    let summary: String
    let steps: [Step]
    /// The language the goal is to speak, when it is one.
    let practiceLanguage: PracticeLanguage?

    /// Throws `AIError.invalidPlan` when there aren't enough usable steps.
    init(_ draft: PathPlanDraft, goal: String) throws {
        let steps = draft.steps
            .map {
                Step(
                    title: $0.title.trimmingCharacters(in: .whitespacesAndNewlines),
                    objective: $0.objective.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            }
            .filter { !$0.title.isEmpty }
            .prefix(Self.maxSteps)
        guard steps.count >= Self.minSteps else { throw AIError.invalidPlan }
        let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.title = title.isEmpty ? goal.trimmingCharacters(in: .whitespacesAndNewlines) : title
        self.summary = draft.summary.trimmingCharacters(in: .whitespacesAndNewlines)
        self.steps = Array(steps)
        self.practiceLanguage = PracticeLanguage(tag: draft.practiceLanguage)
    }
}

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
