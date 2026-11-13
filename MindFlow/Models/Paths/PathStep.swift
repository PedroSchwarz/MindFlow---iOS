import Foundation
import SwiftData

@Model
final class PathStep: Identifiable {
    enum Status { case passed, available, locked }

    var id: UUID = UUID()
    /// Order within the path, from 0.
    var position: Int = 0
    var title: String = ""
    /// What the learner can do after this step, in one sentence.
    var objective: String = ""
    /// Best quiz score on the lesson so far, from 0 to 1.
    var bestScore: Double?
    /// When a quiz first scored enough to pass; `nil` until then.
    var passedAt: Date?
    var path: LearningPath?

    /// The step's lesson once started; `nil` again if it's deleted, so the
    /// step can be taken again. Passing stays.
    @Relationship(deleteRule: .nullify, inverse: \Conversation.pathStep)
    var conversation: Conversation?

    init(position: Int, title: String, objective: String) {
        self.position = position
        self.title = title
        self.objective = objective
    }

    var isPassed: Bool { passedAt != nil }

    /// Tells the lesson where it sits in the path, for its instructions.
    var curriculum: String? {
        guard let path else { return nil }
        let steps = path.orderedSteps
        let earlier = steps.prefix { $0 !== self }.map(\.title)
        let previous = earlier.isEmpty
            ? "It is the first step."
            : "Earlier steps covered: \(earlier.joined(separator: "; ")). Build on them without repeating them."
        return "This lesson is step \(earlier.count + 1) of \(steps.count) in the learning path "
            + "\"\(path.title)\" toward the goal \"\(path.goal)\". \(previous) "
            + "By the end, the learner should be able to: \(objective) "
            + "Stay within this step; later steps cover the rest."
    }

    /// Keeps the best score and passes the step at `LearningPath.passScore`.
    /// A passed step stays passed, even when a retake scores lower.
    func recordQuiz(correct: Int, of total: Int, now: Date = .now) -> PathStepOutcome? {
        guard total > 0, let path else { return nil }
        let score = Double(correct) / Double(total)
        bestScore = max(score, bestScore ?? 0)
        if passedAt == nil, score >= LearningPath.passScore { passedAt = now }
        return PathStepOutcome(
            passed: isPassed,
            nextStep: isPassed ? path.currentStep?.title : nil,
            isPathComplete: path.isComplete
        )
    }
}
