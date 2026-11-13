import Foundation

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
