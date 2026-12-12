import Foundation
import FoundationModels

/// What a model returns for a quiz, filled through guided generation.
@Generable(description: "A multiple-choice quiz about a lesson")
nonisolated struct QuizDraft: Codable, Sendable {
    @Guide(description: "The quiz questions", .count(5))
    var questions: [QuizDraftQuestion]
}
