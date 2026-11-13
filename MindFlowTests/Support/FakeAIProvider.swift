import Foundation
@testable import MindFlow

/// A model with canned replies, so view models run without a real one.
final class FakeAIProvider: AIProvider {
    var kind: AIProviderKind = .onDevice
    /// Each value is yielded in turn as the answer grows.
    var answerSnapshots = ["A short", "A short answer."]
    var quizDraft = QuizDraft(questions: [])
    var planDraft = PathPlanDraft(title: "", summary: "", steps: [])
    var startersDraft = StartersDraft(questions: [])
    /// Thrown by every request instead of replying.
    var failure: Error?
    /// Leaves the answer stream open after the last snapshot, like a model
    /// that never stops.
    var neverFinishes = false

    private(set) var lastInstructions: String?
    private(set) var lastPrompt: String?

    func streamText(
        instructions: String,
        history: [ChatTurn],
        prompt: String,
        attachment: Attachment?
    ) -> AsyncThrowingStream<String, Error> {
        lastInstructions = instructions
        lastPrompt = prompt
        let (stream, continuation) = AsyncThrowingStream.makeStream(of: String.self)
        if let failure {
            continuation.finish(throwing: failure)
        } else {
            answerSnapshots.forEach { continuation.yield($0) }
            if !neverFinishes { continuation.finish() }
        }
        return stream
    }

    func quiz(instructions: String, transcript: String) async throws -> QuizDraft {
        lastInstructions = instructions
        if let failure { throw failure }
        return quizDraft
    }

    func plan(instructions: String, goal: String) async throws -> PathPlanDraft {
        lastInstructions = instructions
        if let failure { throw failure }
        return planDraft
    }

    func starters(instructions: String, topic: String) async throws -> StartersDraft {
        if let failure { throw failure }
        return startersDraft
    }
}

/// Always hands out the same fake, or fails to pick one.
final class FakeProviderSource: AIProviderSource {
    let provider: FakeAIProvider
    var failure: AIError?
    private(set) var requests: [AITask] = []

    init(provider: FakeAIProvider = FakeAIProvider(), failure: AIError? = nil) {
        self.provider = provider
        self.failure = failure
    }

    func provider(for task: AITask, inputLength: Int, needsVision: Bool) throws -> any AIProvider {
        requests.append(task)
        if let failure { throw failure }
        return provider
    }
}
