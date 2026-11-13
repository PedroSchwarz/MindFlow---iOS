import Foundation
import FoundationModels

/// What a model returns for a quiz: the on-device model fills it through
/// guided generation, Gemini through a schema of the same shape (see
/// `GeminiProvider`).
@Generable(description: "A multiple-choice quiz about a lesson")
nonisolated struct QuizDraft: Codable, Sendable {
    @Guide(description: "The quiz questions", .count(5))
    var questions: [QuizDraftQuestion]
}
