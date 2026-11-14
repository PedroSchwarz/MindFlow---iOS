import Foundation
import FoundationModels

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
    @Guide(description: "Answered by saying the correct option aloud instead of picking it; only when asked for")
    var spoken: Bool?
}
