import Foundation

/// Where an answer was generated, shown to the learner next to it.
enum AIProviderKind: String, Codable, Sendable {
    case onDevice, cloud
}
