@testable import MindFlow

extension QuizDraftQuestion {
    /// A draft from four options and the index of the right one, as most
    /// tests think of a question.
    init(question: String, options: [String], correctIndex: Int, explanation: String, spoken: Bool? = nil) {
        var wrong = options
        let answer = wrong.remove(at: correctIndex)
        self.init(question: question, answer: answer, wrongAnswers: wrong, explanation: explanation, spoken: spoken)
    }
}
