import Foundation
import FoundationModels

/// What a model returns for a quiz: the on-device model fills it through
/// guided generation, Gemini through a JSON schema of the same shape.
@Generable(description: "A multiple-choice quiz about a lesson")
nonisolated struct QuizDraft: Codable, Sendable {
    @Guide(description: "The quiz questions", .count(5))
    var questions: [QuizDraftQuestion]
}

@Generable
nonisolated struct QuizDraftQuestion: Codable, Sendable {
    @Guide(description: "The question, about one important idea of the lesson")
    var question: String
    @Guide(description: "Four plausible answers, exactly one of them correct", .count(4))
    var options: [String]
    @Guide(description: "Index of the correct answer in options", .range(0...3))
    var correctIndex: Int
    @Guide(description: "Why that answer is correct, in one sentence")
    var explanation: String
}

extension QuizDraft {
    /// The JSON schema Gemini answers with; mirrors the `@Guide`s above.
    static var jsonSchema: [String: Any] { [
        "type": "object",
        "properties": [
            "questions": [
                "type": "array",
                "items": [
                    "type": "object",
                    "properties": [
                        "question": ["type": "string"],
                        "options": [
                            "type": "array",
                            "description": "Four plausible answers, exactly one of them correct",
                            "items": ["type": "string"],
                        ],
                        "correctIndex": [
                            "type": "integer",
                            "description": "Index of the correct answer in options",
                        ],
                        "explanation": [
                            "type": "string",
                            "description": "Why that answer is correct, in one sentence",
                        ],
                    ],
                    "required": ["question", "options", "correctIndex", "explanation"],
                ],
            ],
        ],
        "required": ["questions"],
    ] }
}

/// A checked quiz question, with its options shuffled so the right one isn't
/// always in the same place.
struct QuizQuestion: Identifiable, Equatable {
    let id = UUID()
    let question: String
    let options: [String]
    let correctIndex: Int
    let explanation: String

    /// `nil` when the model's question can't be used.
    init?(_ draft: QuizDraftQuestion) {
        let options = draft.options
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        let question = draft.question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty,
              options.count >= 2,
              !options.contains(where: \.isEmpty),
              Set(options).count == options.count,
              options.indices.contains(draft.correctIndex)
        else { return nil }

        let correct = options[draft.correctIndex]
        let shuffled = options.shuffled()
        self.question = question
        self.options = shuffled
        self.correctIndex = shuffled.firstIndex(of: correct)!
        self.explanation = draft.explanation.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func validated(_ draft: QuizDraft, limit: Int = 5) throws -> [QuizQuestion] {
        let questions = draft.questions.compactMap(QuizQuestion.init).prefix(limit)
        guard !questions.isEmpty else { throw AIError.invalidQuiz }
        return Array(questions)
    }
}
