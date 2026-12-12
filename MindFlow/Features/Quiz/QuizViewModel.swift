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
    /// The language spoken questions are answered in; `nil` when there are
    /// none.
    private(set) var practiceLanguage: PracticeLanguage?

    /// `canCheckSpeech` is whether a spoken answer can be rated (Premium and
    /// cloud AI): without it, a language lesson's quiz is all multiple choice.
    func load(conversation: Conversation, router: any AIProviderSource, canCheckSpeech: Bool = false) async {
        phase = .loading
        let messages = conversation.orderedMessages
        let speaking = canCheckSpeech ? conversation.practiceLanguage : nil
        let transcript = Prompts.quizMaterial(
            messages.filter { $0.role == .model }.map(\.text),
            keepingPhrases: speaking != nil
        )
        do {
            let provider = try router.provider(for: .quiz, inputLength: transcript.count)
            source = provider.kind
            let draft = try await provider.quiz(
                instructions: Prompts.quiz(
                    conversation.mode,
                    explainIn: conversation.explanationLanguage,
                    practicing: speaking
                ),
                transcript: transcript
            )
            let phrases = speaking.map { _ in Set(messages.flatMap { SpeakLinks.phrases(in: $0.text) }) }
            questions = try QuizQuestion.validated(draft, limit: Prompts.quizLength, phrases: phrases)
            practiceLanguage = questions.contains(where: \.isSpoken) ? speaking : nil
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

    /// Answers the current spoken question with how it was said: good or
    /// close is right, try again misses it.
    func answerSpoken(_ rating: PronunciationFeedback.Rating) {
        guard let current, current.isSpoken else { return }
        select(rating == .tryAgain ? QuizQuestion.missedSpoken : current.correctIndex)
    }

    /// The learner can't speak right now: this and the rest of the spoken
    /// questions are answered by picking an option instead.
    func cantSpeak() {
        guard selectedIndex == nil, case .question(let index) = phase else { return }
        for later in index..<questions.count { questions[later].isSpoken = false }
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
