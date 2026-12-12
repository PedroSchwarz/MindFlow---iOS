import Foundation
import FoundationModels

/// The answer is written out rather than picked by index: the small model
/// often pointed `correctIndex` at a wrong option while its explanation
/// named the right one. Generated in order, so the answer comes first.
@Generable
nonisolated struct QuizDraftQuestion: Codable, Sendable {
    @Guide(description: "The question, about one important idea of the lesson")
    var question: String
    @Guide(description: "The correct answer")
    var answer: String
    @Guide(description: "Three different plausible answers that are wrong, none the same as the correct answer", .count(3))
    var wrongAnswers: [String]
    @Guide(description: "Why the answer is correct, in one sentence")
    var explanation: String
    @Guide(description: "Answered by saying the correct answer aloud instead of picking it; only when asked for")
    var spoken: Bool?
}
