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

    /// The lessons taken in its steps, in step order.
    var lessons: [Conversation] {
        orderedSteps.compactMap(\.conversation)
    }

    /// Deletes the path with its steps and their lessons. Review cards and
    /// quiz results made from those lessons stay: what was learned is kept.
    func delete(from context: ModelContext) {
        for lesson in lessons {
            context.delete(lesson)
        }
        context.delete(self)
    }
}
