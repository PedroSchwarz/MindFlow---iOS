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
                    title: Self.shortened($0.title),
                    objective: $0.objective.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            }
            .filter { !$0.title.isEmpty }
            .prefix(Self.maxSteps)
        guard steps.count >= Self.minSteps else { throw AIError.invalidPlan }
        let title = Self.shortened(draft.title)
        self.title = title.isEmpty ? goal.trimmingCharacters(in: .whitespacesAndNewlines) : title
        self.summary = draft.summary.trimmingCharacters(in: .whitespacesAndNewlines)
        self.steps = Array(steps)
        self.practiceLanguage = Self.practiced(draft.practiceLanguage, goal: goal)
    }

    /// Titles longer than `maxTitleLength` lose a subtitle after a colon
    /// or dash, like "Integration Techniques: Substitution and Partial
    /// Fractions", or the second half of a pair, like "Numerical
    /// Differentiation and Symbolic Integration", or a qualifier, like
    /// "Differential Equations in Physical Systems", which the small model
    /// writes despite the prompt. A card shows the next step on one line.
    static let maxTitleLength = 40

    private static func shortened(_ title: String) -> String {
        var title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        for separator in [
            /:\s|\s[—–-]\s/,
            /,\s|\s(?:and|&|e|y|und|et|i|og|och|ve)\s/,
            /\s(?:with|for|in|using|con|com|para|en|em)\s/,
        ] {
            guard title.count > maxTitleLength,
                  let match = title.firstMatch(of: separator),
                  case let head = title[..<match.range.lowerBound].trimmingCharacters(in: .whitespaces),
                  head.count >= 3
            else { continue }
            title = head
        }
        return title
    }

    /// The language the planner says to practice, unless it's just the one
    /// the goal is written in: "Aprender a tocar violão" isn't a goal to
    /// speak Portuguese. A goal to speak it names it, and
    /// `PracticeLanguage.learned(in:)` finds it there.
    private static func practiced(_ tag: String?, goal: String) -> PracticeLanguage? {
        guard let language = PracticeLanguage(tag: tag) else { return nil }
        if let written = WrittenLanguage.code(of: goal), language.tag.lowercased().hasPrefix(written.lowercased()) {
            return nil
        }
        return language
    }
}
