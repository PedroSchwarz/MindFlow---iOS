import Foundation
import Observation
import SwiftData

/// The choices on the new path sheet, and planning the path from them.
@Observable
final class NewPathModel {
    var goal = ""
    var topicID: String?
    var level: LessonMode = .student
    /// `nil` lets the planner tell from the goal.
    var practiceLanguage: PracticeLanguage?
    private(set) var isPlanning = false
    private(set) var error: AIError?

    var trimmedGoal: String { goal.trimmingCharacters(in: .whitespacesAndNewlines) }
    var canCreate: Bool { !trimmedGoal.isEmpty && !isPlanning }

    /// Picked on the sheet, or plain from the goal ("learn German").
    var languageToPractice: PracticeLanguage? {
        practiceLanguage ?? PracticeLanguage.learned(in: trimmedGoal)
    }

    /// Has a model plan the path and stores it with its steps. Returns the
    /// new path, or `nil` when nothing was made; `error` then says why,
    /// unless the request was cancelled.
    func create(using providers: any AIProviderSource, in context: ModelContext) async -> LearningPath? {
        let goal = trimmedGoal
        guard !goal.isEmpty, !isPlanning else { return nil }
        let topic = Topic.find(topicID)
        // So the planner plans speaking lessons and the path turns practice on.
        let language = languageToPractice
        error = nil
        isPlanning = true
        defer { isPlanning = false }
        do {
            let provider = try providers.provider(for: .plan, inputLength: goal.count)
            let draft = try await provider.plan(
                instructions: Prompts.plan(
                    level: level, topic: topic, practicing: language,
                    writtenIn: WrittenLanguage.name(of: goal)
                ),
                goal: goal
            )
            let plan = try PathPlan(draft, goal: goal)
            let path = LearningPath.insert(
                goal: goal, plan: plan, topic: topic, level: level,
                practiceLanguage: language, into: context
            )
            context.saveChanges()
            return path
        } catch is CancellationError {
            return nil
        } catch {
            self.error = error as? AIError ?? .network(error.localizedDescription)
            return nil
        }
    }
}
