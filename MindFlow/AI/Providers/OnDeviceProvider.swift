import Foundation
import FoundationModels

/// Apple's on-device model: private, free and offline, but small. Its
/// context window is about 4k tokens, so history is trimmed to a budget.
struct OnDeviceProvider: AIProvider {
    let kind: AIProviderKind = .onDevice

    /// Rough input budget in characters (≈4 per token), leaving room in the
    /// context window for instructions and the answer.
    static let inputBudget = 6_000

    /// A 250-word answer is about 400 tokens; this leaves room for Markdown
    /// and practice links but stops a model that won't stop.
    static let maximumAnswerTokens = 1_200

    enum Status: Equatable {
        case available
        case deviceNotEligible
        case appleIntelligenceOff
        case modelNotReady
        case unsupportedLanguage
        case unavailable
    }

    static var status: Status {
        let model = SystemLanguageModel.default
        switch model.availability {
        case .available:
            return model.supportsLocale() ? .available : .unsupportedLanguage
        case .unavailable(.deviceNotEligible): return .deviceNotEligible
        case .unavailable(.appleIntelligenceNotEnabled): return .appleIntelligenceOff
        case .unavailable(.modelNotReady): return .modelNotReady
        case .unavailable: return .unavailable
        }
    }

    static var isAvailable: Bool { status == .available }

    func streamText(
        instructions: String,
        history: [ChatTurn],
        prompt: String,
        attachment: Attachment?
    ) -> AsyncThrowingStream<String, Error> {
        // Its text, kept to about half the budget so history still fits.
        let withFile = attachment.map {
            [prompt, $0.describedText(limit: Self.inputBudget / 2)].filter { !$0.isEmpty }.joined(separator: "\n\n")
        } ?? prompt
        let fullPrompt = Self.prompt(withFile, after: history)
        // Each value is the whole answer so far, so only the newest matters.
        let (stream, continuation) = AsyncThrowingStream.makeStream(
            of: String.self,
            bufferingPolicy: .bufferingNewest(1)
        )
        let task = Task {
            do {
                let session = LanguageModelSession(instructions: instructions)
                var latest = ""
                do {
                    for try await snapshot in session.streamResponse(
                        to: fullPrompt,
                        options: GenerationOptions(maximumResponseTokens: Self.maximumAnswerTokens)
                    ) {
                        latest = snapshot.content
                        continuation.yield(latest)
                    }
                } catch LanguageModelSession.GenerationError.exceededContextWindowSize where !latest.isEmpty {
                    // Ran out of room mid-answer: keep what it wrote.
                }
                if latest.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    throw AIError.emptyAnswer
                }
                continuation.finish()
            } catch let error as LanguageModelSession.GenerationError {
                continuation.finish(throwing: Self.mapped(error))
            } catch {
                continuation.finish(throwing: error)
            }
        }
        continuation.onTermination = { _ in task.cancel() }
        return stream
    }

    func quiz(instructions: String, transcript: String) async throws -> QuizDraft {
        let session = LanguageModelSession(instructions: instructions)
        do {
            let response = try await session.respond(
                to: Self.trimmed(transcript, to: Self.inputBudget),
                generating: QuizDraft.self
            )
            return response.content
        } catch let error as LanguageModelSession.GenerationError {
            throw Self.mapped(error)
        }
    }

    func plan(instructions: String, goal: String) async throws -> PathPlanDraft {
        let session = LanguageModelSession(instructions: instructions)
        do {
            return try await session.respond(to: goal, generating: PathPlanDraft.self).content
        } catch let error as LanguageModelSession.GenerationError {
            throw Self.mapped(error)
        }
    }

    func starters(instructions: String, topic: String) async throws -> StartersDraft {
        let session = LanguageModelSession(instructions: instructions)
        do {
            return try await session.respond(to: topic, generating: StartersDraft.self).content
        } catch let error as LanguageModelSession.GenerationError {
            throw Self.mapped(error)
        }
    }

    /// The model sees one prompt: the most recent turns that fit the budget,
    /// then the new message.
    private static func prompt(_ prompt: String, after history: [ChatTurn]) -> String {
        guard !history.isEmpty else { return prompt }
        var budget = inputBudget - prompt.count
        var lines: [String] = []
        for turn in history.reversed() {
            let speaker = turn.role == .user ? "Learner" : "Tutor"
            let line = "\(speaker): \(turn.text)"
            guard line.count <= budget else { break }
            budget -= line.count
            lines.insert(line, at: 0)
        }
        guard !lines.isEmpty else { return prompt }
        return "Conversation so far:\n\(lines.joined(separator: "\n\n"))\n\nLearner: \(prompt)"
    }

    /// Keeps the end of [text]: in a transcript, the latest part matters most.
    private static func trimmed(_ text: String, to limit: Int) -> String {
        text.count <= limit ? text : String(text.suffix(limit))
    }

    private static func mapped(_ error: LanguageModelSession.GenerationError) -> Error {
        switch error {
        case .guardrailViolation, .refusal: AIError.blocked
        default: error
        }
    }
}
