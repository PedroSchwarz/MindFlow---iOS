import Foundation
import Observation

/// The watch has no on-device model, so every answer comes from Private
/// Cloud Compute, once the learner has allowed it on this watch.
@Observable
final class WatchRouter: AIProviderSource {
    /// Off until the learner says yes: nothing is sent without permission.
    var allowsCloud: Bool {
        didSet { defaults.set(allowsCloud, forKey: Self.allowsCloudKey) }
    }

    private let defaults: UserDefaults
    private static let allowsCloudKey = "allowsCloudAI"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.allowsCloud = defaults.bool(forKey: Self.allowsCloudKey)
    }

    /// Whether this watch can reach Private Cloud Compute at all.
    var isAvailable: Bool { AppleModelProvider.isPrivateCloudAvailable }

    func provider(for task: AITask, inputLength: Int, needsVision: Bool) throws -> any AIProvider {
        guard allowsCloud, isAvailable else { throw AIError.unavailable }
        return WatchProvider()
    }
}

/// Private Cloud Compute, asked to write for a small screen.
struct WatchProvider: AIProvider {
    private let cloud = AppleModelProvider.privateCloud

    private static let brevity = " The learner is reading on an Apple Watch: answer in under 120 words, "
        + "in short paragraphs, without tables or code blocks."

    var kind: AIProviderKind { cloud.kind }

    func streamText(
        instructions: String,
        history: [ChatTurn],
        prompt: String,
        attachment: Attachment?
    ) -> AsyncThrowingStream<String, Error> {
        cloud.streamText(
            instructions: instructions + Self.brevity,
            history: history,
            prompt: prompt,
            attachment: attachment
        )
    }

    func quiz(instructions: String, transcript: String) async throws -> QuizDraft {
        try await cloud.quiz(instructions: instructions, transcript: transcript)
    }

    func plan(instructions: String, goal: String) async throws -> PathPlanDraft {
        try await cloud.plan(instructions: instructions, goal: goal)
    }

    func starters(instructions: String, topic: String) async throws -> StartersDraft {
        try await cloud.starters(instructions: instructions, topic: topic)
    }
}
