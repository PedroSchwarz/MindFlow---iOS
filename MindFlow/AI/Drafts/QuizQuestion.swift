import Foundation
import FoundationModels

/// A checked quiz question, with its options shuffled so the right one isn't
/// always in the same place.
struct QuizQuestion: Identifiable, Equatable {
    /// Spoken questions in a quiz on a lesson practicing a language.
    static let spokenCount = 2
    /// The answer to a spoken question that wasn't said well enough: no
    /// option, so it counts as missed.
    static let missedSpoken = -1
    /// Fewer and it's hardly a choice.
    static let minimumOptions = 3

    let id = UUID()
    let question: String
    let options: [String]
    let correctIndex: Int
    let explanation: String
    /// Answered by saying the correct option aloud. The options stay for a
    /// learner who can't speak right now.
    var isSpoken: Bool

    var correctAnswer: String { options[correctIndex] }

    /// `nil` when the model's question can't be used. Options are tapped and
    /// spoken answers compared as plain text, so speak links and Markdown
    /// are dropped.
    init?(_ draft: QuizDraftQuestion) {
        // The small model sometimes repeats a wrong answer, or the right
        // one, among the wrong answers: repeats and blanks are dropped, and
        // the question stays while it has three distinct options.
        var options: [String] = []
        for option in Self.unlettered(([draft.answer] + draft.wrongAnswers).map(Self.plain))
        where !option.isEmpty && !options.contains(where: { $0.caseInsensitiveCompare(option) == .orderedSame }) {
            options.append(option)
        }
        let question = Self.plain(draft.question)
        guard !question.isEmpty,
              !Self.plain(draft.answer).isEmpty,
              options.count >= Self.minimumOptions
        else { return nil }

        let correct = options[0]
        let shuffled = options.shuffled()
        guard let correctIndex = shuffled.firstIndex(of: correct) else { return nil }
        self.question = question
        self.options = shuffled
        self.correctIndex = correctIndex
        self.explanation = Self.plain(draft.explanation)
        self.isSpoken = draft.spoken == true
    }

    /// `text` as it reads, without the Markdown the model copies from the
    /// lesson, like `**bold**`.
    private static func plain(_ text: String) -> String {
        let text = SpeakLinks.stripped(text)
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        let plain = (try? AttributedString(markdown: text, options: options)).map { String($0.characters) } ?? text
        return plain.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// `options` without the "A)" to "D)" the model sometimes writes before
    /// them, which would no longer match their letters once shuffled. Only
    /// when all of them have one, so an answer like "A. Lincoln" stays.
    private static func unlettered(_ options: [String]) -> [String] {
        let letter = /^[A-Da-d][).:]\s+/
        guard options.allSatisfy({ $0.contains(letter) }) else { return options }
        return options.map { $0.replacing(letter, with: "", maxReplacements: 1) }
    }

    /// The usable questions, up to `limit`. Without `phrases` (a lesson not
    /// practicing a language) none is spoken. With them, `spokenCount` are:
    /// the ones the model marked first, then any whose answer is a phrase
    /// the lesson taught, since the model doesn't always mark them.
    static func validated(_ draft: QuizDraft, limit: Int = 5, phrases: Set<String>? = nil) throws -> [QuizQuestion] {
        var questions = Array(draft.questions.compactMap(QuizQuestion.init).prefix(limit))
        guard !questions.isEmpty else { throw AIError.invalidQuiz }

        let taught = Set((phrases ?? []).map(normalized))
        var spoken = 0
        for index in questions.indices {
            let marked = phrases != nil && questions[index].isSpoken && spoken < spokenCount
            questions[index].isSpoken = marked
            if marked { spoken += 1 }
        }
        for index in questions.indices where spoken < spokenCount && !questions[index].isSpoken {
            guard taught.contains(normalized(questions[index].correctAnswer)) else { continue }
            questions[index].isSpoken = true
            spoken += 1
        }
        return questions
    }

    /// "Guten Tag!" and "guten tag" are the same phrase.
    private static func normalized(_ phrase: String) -> String {
        phrase
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    }
}
