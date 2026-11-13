import Foundation
import FoundationModels

@Generable
nonisolated struct PathPlanDraftStep: Codable, Sendable {
    @Guide(description: "The lesson topic, under 40 characters")
    var title: String
    @Guide(description: "What the learner can do after it, in one sentence")
    var objective: String
}
