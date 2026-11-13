import Foundation
import FoundationModels

/// A checked plan: trimmed, with 3 to 7 usable steps.
nonisolated struct PathPlan: Equatable, Sendable {
    struct Step: Equatable, Sendable {
        let title: String
        let objective: String
    }

    static let minSteps = 3
    static let maxSteps = 7

    let title: String
    let summary: String
    let steps: [Step]
    /// The language the goal is to speak, when it is one.
    let practiceLanguage: PracticeLanguage?

    /// Throws `AIError.invalidPlan` when there aren't enough usable steps.
    init(_ draft: PathPlanDraft, goal: String) throws {
        let steps = draft.steps
            .map {
                Step(
                    title: $0.title.trimmingCharacters(in: .whitespacesAndNewlines),
                    objective: $0.objective.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            }
            .filter { !$0.title.isEmpty }
            .prefix(Self.maxSteps)
        guard steps.count >= Self.minSteps else { throw AIError.invalidPlan }
        let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.title = title.isEmpty ? goal.trimmingCharacters(in: .whitespacesAndNewlines) : title
        self.summary = draft.summary.trimmingCharacters(in: .whitespacesAndNewlines)
        self.steps = Array(steps)
        self.practiceLanguage = PracticeLanguage(tag: draft.practiceLanguage)
    }
}
