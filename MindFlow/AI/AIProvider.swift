import Foundation

/// Where an answer was generated, shown to the learner next to it.
enum AIProviderKind: String, Codable, Sendable {
    case onDevice, cloud
}

/// One earlier message, sent as context.
nonisolated struct ChatTurn: Sendable {
    enum Role: Sendable { case user, model }
    let role: Role
    /// With any attached file's text, for models that can't see it.
    let text: String
    /// Sent along to models that can see files.
    var attachment: Attachment? = nil
}

/// A model that can write answers and quizzes.
protocol AIProvider {
    var kind: AIProviderKind { get }

    /// Yields the whole answer so far, every time it grows. A model that
    /// can't see files reads the `attachment`'s text instead.
    func streamText(
        instructions: String,
        history: [ChatTurn],
        prompt: String,
        attachment: Attachment?
    ) -> AsyncThrowingStream<String, Error>

    func quiz(instructions: String, transcript: String) async throws -> QuizDraft

    func plan(instructions: String, goal: String) async throws -> PathPlanDraft

    func starters(instructions: String, topic: String) async throws -> StartersDraft
}

enum AIError: LocalizedError, Equatable {
    /// No model can take the request: on-device AI is unavailable and cloud
    /// AI is off or not configured.
    case unavailable
    /// The free cloud answers for this month are used up.
    case needsPremium
    /// The model withheld the answer (safety, recitation…).
    case blocked
    case emptyAnswer
    case invalidQuiz
    case invalidPlan
    /// Only Premium includes it, e.g. pronunciation feedback.
    case premiumFeature
    /// A photo with no text to read needs Gemini, and cloud AI is off.
    case imageNeedsCloud
    case network(String)

    var errorDescription: String? {
        switch self {
        case .unavailable:
            String(localized: "On-device AI isn't available here, and cloud AI is off. Turn it on in Settings to continue.")
        case .needsPremium:
            String(localized: "You've used this month's free cloud answers. MindFlow Premium unlocks unlimited lessons by Gemini.")
        case .blocked:
            String(localized: "This answer was withheld. Try rephrasing the question.")
        case .emptyAnswer:
            String(localized: "The model didn't return an answer. Try again.")
        case .invalidQuiz:
            String(localized: "Couldn't write a quiz for this lesson. Try again.")
        case .invalidPlan:
            String(localized: "Couldn't plan a path for this goal. Try describing it differently.")
        case .imageNeedsCloud:
            String(localized: "This photo has no text to read on this device. Turn on cloud AI in Settings so Gemini can look at it.")
        case .premiumFeature:
            String(localized: "Pronunciation feedback comes with MindFlow Premium.")
        case .network(let detail):
            String(localized: "Couldn't reach the AI service. \(detail)")
        }
    }
}
