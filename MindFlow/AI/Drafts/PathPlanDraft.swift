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
