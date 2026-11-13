import Foundation
import SwiftData

/// A goal broken into lessons taken in order, each passed with a quiz.
@Model
final class LearningPath {
    #Index<LearningPath>([\.createdAt])

    var id: UUID = UUID()
    /// What the learner asked for, as typed.
    var goal: String = ""
    var title: String = ""
    var summary: String = ""
    /// The `Topic` it's about, if one was picked.
    var interestID: String?
    /// A `LessonMode` raw value; always a lesson level.
    var levelRaw: String = LessonMode.student.rawValue
    var createdAt: Date = Date.now
    /// The `PracticeLanguage` its lessons practice speaking, if any.
    var practiceLanguageTag: String?

    @Relationship(deleteRule: .cascade, inverse: \PathStep.path)
    var steps: [PathStep]? = []

    /// Share of a quiz to get right to pass a step.
    static let passScore = 0.7

    init(goal: String, plan: PathPlan, topic: Topic?, level: LessonMode, practiceLanguage: PracticeLanguage? = nil, now: Date = .now) {
        self.goal = goal.trimmingCharacters(in: .whitespacesAndNewlines)
        self.title = plan.title
        self.summary = plan.summary
        self.interestID = topic?.id
        self.levelRaw = level.rawValue
        self.createdAt = now
        self.practiceLanguageTag = (practiceLanguage ?? plan.practiceLanguage)?.tag
    }

    /// Stores a planned path with its steps.
    @discardableResult
    static func insert(
        goal: String,
        plan: PathPlan,
        topic: Topic?,
        level: LessonMode,
        practiceLanguage: PracticeLanguage? = nil,
        into context: ModelContext
    ) -> LearningPath {
        let path = LearningPath(goal: goal, plan: plan, topic: topic, level: level, practiceLanguage: practiceLanguage)
        context.insert(path)
        for (position, planned) in plan.steps.enumerated() {
            let step = PathStep(position: position, title: planned.title, objective: planned.objective)
            context.insert(step)
            step.path = path
        }
        return path
    }

    var level: LessonMode { LessonMode(rawValue: levelRaw) ?? .student }

    var topic: Topic? { Topic.find(interestID) }

    /// The language its lessons practice speaking; changing it affects
    /// answers written from then on.
    var practiceLanguage: PracticeLanguage? {
        get { PracticeLanguage(tag: practiceLanguageTag) }
        set { practiceLanguageTag = newValue?.tag }
    }

    /// Steps in order.
    var orderedSteps: [PathStep] {
        (steps ?? []).sorted { $0.position < $1.position }
    }

    var passedCount: Int { (steps ?? []).count(where: \.isPassed) }

    var progress: Double {
        let count = steps?.count ?? 0
        return count == 0 ? 0 : Double(passedCount) / Double(count)
    }

    var isComplete: Bool { !(steps ?? []).isEmpty && passedCount == steps?.count }

    /// The first step not passed yet; `nil` once the path is complete.
    var currentStep: PathStep? { orderedSteps.first { !$0.isPassed } }

    /// Each step unlocks once the one before it is passed.
    func status(of step: PathStep) -> PathStep.Status {
        if step.isPassed { return .passed }
        let steps = orderedSteps
        guard let index = steps.firstIndex(where: { $0 === step }) else { return .locked }
        return index == 0 || steps[index - 1].isPassed ? .available : .locked
    }
}

@Model
final class PathStep {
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

/// What a quiz on a step's lesson did for its path.
struct PathStepOutcome: Equatable {
    let passed: Bool
    /// The step now up next; `nil` when not passed or none is left.
    let nextStep: String?
    let isPathComplete: Bool
}
