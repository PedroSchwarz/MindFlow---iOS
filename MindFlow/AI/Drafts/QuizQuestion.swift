import Foundation
import FoundationModels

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
        guard let correctIndex = shuffled.firstIndex(of: correct) else { return nil }
        self.question = question
        self.options = shuffled
        self.correctIndex = correctIndex
        self.explanation = draft.explanation.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func validated(_ draft: QuizDraft, limit: Int = 5) throws -> [QuizQuestion] {
        let questions = draft.questions.compactMap(QuizQuestion.init).prefix(limit)
        guard !questions.isEmpty else { throw AIError.invalidQuiz }
        return Array(questions)
    }
}
