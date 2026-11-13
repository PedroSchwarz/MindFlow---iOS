import Foundation

/// What a quiz on a step's lesson did for its path.
struct PathStepOutcome: Equatable {
    let passed: Bool
    /// The step now up next; `nil` when not passed or none is left.
    let nextStep: String?
    let isPathComplete: Bool
}
