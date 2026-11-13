import Foundation
import Observation

@Observable
final class QuizViewModel {
    enum Phase: Equatable {
        case loading
        case failed(AIError)
        case question(index: Int)
        case finished
    }

    private(set) var phase: Phase = .loading
    private(set) var questions: [QuizQuestion] = []
    private(set) var source: AIProviderKind?
    /// The option picked for the current question; `nil` until one is.
    private(set) var selectedIndex: Int?
    private(set) var score = 0
    /// The option picked per question, `nil` for ones not reached.
    private(set) var answers: [Int?] = []

    func load(conversation: Conversation, router: any AIProviderSource) async {
        phase = .loading
        let messages = conversation.orderedMessages
        let transcript = Prompts.transcript(messages)
        do {
            let provider = try router.provider(for: .quiz, inputLength: transcript.count)
            source = provider.kind
            let draft = try await provider.quiz(
                instructions: Prompts.quiz(conversation.mode, explainIn: conversation.explanationLanguage),
                transcript: transcript
            )
            questions = try QuizQuestion.validated(draft, limit: Prompts.quizLength)
            score = 0
            answers = Array(repeating: nil, count: questions.count)
            selectedIndex = nil
            phase = .question(index: 0)
        } catch is CancellationError {
            return
        } catch {
            phase = .failed(error as? AIError ?? .network(error.localizedDescription))
        }
    }

    var current: QuizQuestion? {
        if case .question(let index) = phase { questions[index] } else { nil }
    }

    var progress: Double {
        guard !questions.isEmpty else { return 0 }
        switch phase {
        case .question(let index): return Double(index + (selectedIndex == nil ? 0 : 1)) / Double(questions.count)
        case .finished: return 1
        default: return 0
        }
    }

    func select(_ option: Int) {
        guard selectedIndex == nil, let current, case .question(let index) = phase else { return }
        selectedIndex = option
        answers[index] = option
        if option == current.correctIndex { score += 1 }
    }

    func next() {
        guard case .question(let index) = phase else { return }
        selectedIndex = nil
        phase = index + 1 < questions.count ? .question(index: index + 1) : .finished
    }

    /// Review cards for the answered questions, once the quiz is finished.
    func reviewCards(for conversation: Conversation) -> [ReviewCard] {
        guard phase == .finished else { return [] }
        return ReviewCard.cards(from: questions, answers: answers, conversation: conversation)
    }
}
