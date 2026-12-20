import Foundation
import FoundationModels
import UIKit

/// Apple Foundation Models, on this device or on Private Cloud Compute.
///
/// On device: private, free and offline, but small. Its context window is
/// about 4k tokens, so history is trimmed to a budget.
/// Private Cloud Compute: Apple's larger server model, with a 32k-token
/// window, image input and a daily per-learner limit set by Apple. It needs
/// the `com.apple.developer.private-cloud-compute` managed entitlement.
struct AppleModelProvider: AIProvider {
    enum Model: Sendable {
        case onDevice, privateCloud
    }

    static let onDevice = AppleModelProvider(model: .onDevice)
    static let privateCloud = AppleModelProvider(model: .privateCloud)

    let model: Model

    var kind: AIProviderKind { model == .onDevice ? .onDevice : .cloud }

    /// Rough input budget in characters (≈4 per token), leaving room in the
    /// context window for instructions and the answer.
    static let onDeviceInputBudget = 6_000
    static let privateCloudInputBudget = 80_000

    var inputBudget: Int { model == .onDevice ? Self.onDeviceInputBudget : Self.privateCloudInputBudget }

    /// A 250-word answer is about 400 tokens; this leaves room for Markdown
    /// and practice links but stops a model that won't stop. A full lesson
    /// from the larger model runs longer.
    var maximumAnswerTokens: Int { model == .onDevice ? 1_200 : 4_000 }

    /// Only Private Cloud Compute is shown photos; the on-device model reads
    /// the text found in them.
    private var seesImages: Bool { model == .privateCloud }

    enum Status: Equatable {
        case available
        case deviceNotEligible
        case appleIntelligenceOff
        case modelNotReady
        case unsupportedLanguage
        case unavailable
    }

    /// The watch has no on-device model: there, every request goes to
    /// Private Cloud Compute.
    static var onDeviceStatus: Status {
        #if os(watchOS)
        return .deviceNotEligible
        #else
        let model = SystemLanguageModel.default
        switch model.availability {
        case .available:
            return model.supportsLocale() ? .available : .unsupportedLanguage
        case .unavailable(.deviceNotEligible): return .deviceNotEligible
        case .unavailable(.appleIntelligenceNotEnabled): return .appleIntelligenceOff
        case .unavailable(.modelNotReady): return .modelNotReady
        case .unavailable: return .unavailable
        }
        #endif
    }

    /// iOS 27 and an Apple Intelligence device. Network reachability isn't
    /// part of this: a request that can't get through fails with
    /// `AIError.network`.
    static var isPrivateCloudAvailable: Bool {
        guard #available(iOS 27.0, watchOS 27.0, *) else { return false }
        return PrivateCloudComputeLanguageModel().isAvailable
    }

    func streamText(
        instructions: String,
        history: [ChatTurn],
        prompt: String,
        attachment: Attachment?
    ) -> AsyncThrowingStream<String, Error> {
        // A model that sees the photo gets the photo; otherwise its text,
        // kept to about half the budget so history still fits.
        let fileText = attachment.flatMap { file in
            seesImages && file.kind == .image ? nil : file.describedText(limit: inputBudget / 2)
        }
        let withFile = [prompt, fileText ?? ""].filter { !$0.isEmpty }.joined(separator: "\n\n")
        let fullPrompt = Self.prompt(withFile, after: history, budget: inputBudget)
        // Earlier photos too, so follow-ups about a picture can still see it.
        let images = seesImages
            ? (history.compactMap(\.attachment) + [attachment].compactMap { $0 })
                .filter { $0.kind == .image }
                .compactMap { UIImage(data: $0.data)?.cgImage }
            : []
        let options = GenerationOptions(maximumResponseTokens: maximumAnswerTokens)
        // Each value is the whole answer so far, so only the newest matters.
        let (stream, continuation) = AsyncThrowingStream.makeStream(
            of: String.self,
            bufferingPolicy: .bufferingNewest(1)
        )
        let task = Task {
            do {
                let session = session(instructions: instructions)
                var latest = ""
                do {
                    for try await snapshot in Self.stream(session, fullPrompt, images: images, options: options) {
                        latest = snapshot.content
                        continuation.yield(AnswerText.cleaned(latest))
                    }
                } catch where Self.isContextFull(error) && !latest.isEmpty {
                    // Ran out of room mid-answer: keep what it wrote.
                }
                if latest.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    throw AIError.emptyAnswer
                }
                continuation.finish()
            } catch {
                continuation.finish(throwing: Self.mapped(error))
            }
        }
        continuation.onTermination = { _ in task.cancel() }
        return stream
    }

    func quiz(instructions: String, transcript: String) async throws -> QuizDraft {
        try await respond(instructions: instructions, to: Self.trimmed(transcript, to: inputBudget), generating: QuizDraft.self)
    }

    func plan(instructions: String, goal: String) async throws -> PathPlanDraft {
        try await respond(instructions: instructions, to: goal, generating: PathPlanDraft.self)
    }

    func starters(instructions: String, topic: String) async throws -> StartersDraft {
        try await respond(instructions: instructions, to: topic, generating: StartersDraft.self)
    }

    /// Tips in `language` (an English name, like "Portuguese") for the
    /// `missed` words of `phrase`, which came out as `heard`. The small model
    /// follows the language better from the prompt than the instructions.
    func pronunciationTips(
        instructions: String,
        phrase: String,
        heard: String,
        missed: [String],
        language: String
    ) async throws -> [String] {
        let words = missed.isEmpty ? "none, but other words were heard too" : missed.joined(separator: ", ")
        return try await respond(
            instructions: instructions,
            to: "Target phrase: \(phrase)\nHeard: \(heard)\nWords to fix: \(words)\nWrite the tips in \(language).",
            generating: PronunciationTips.self,
            retryingBlocked: true
        ).tips
    }

    /// A short structured answer can't fill the context window, so a full
    /// one means the model got stuck repeating itself (seen with quizzes
    /// and tips): it gets one more try in a fresh session. With
    /// `retryingBlocked`, so does an answer the guardrails withheld: for
    /// tips, which only see a lesson's phrase and a transcript, that's a
    /// false positive on the model's own wording, and the retry is still
    /// guarded.
    private func respond<Content: Generable>(
        instructions: String,
        to prompt: String,
        generating type: Content.Type,
        retryingBlocked: Bool = false
    ) async throws -> Content {
        do {
            do {
                return try await session(instructions: instructions).respond(to: prompt, generating: type).content
            } catch where Self.isContextFull(error) || (retryingBlocked && Self.mapped(error) as? AIError == .blocked) {
                return try await session(instructions: instructions).respond(to: prompt, generating: type).content
            }
        } catch {
            throw Self.mapped(error)
        }
    }

    /// The router only picks Private Cloud Compute where it's available, so
    /// the on-device fallback is for the compiler.
    private func session(instructions: String) -> LanguageModelSession {
        #if os(watchOS)
        return LanguageModelSession(model: PrivateCloudComputeLanguageModel(), instructions: instructions)
        #else
        if model == .privateCloud, #available(iOS 27.0, *) {
            return LanguageModelSession(model: PrivateCloudComputeLanguageModel(), instructions: instructions)
        }
        return LanguageModelSession(instructions: instructions)
        #endif
    }

    private static func stream(
        _ session: LanguageModelSession,
        _ prompt: String,
        images: [CGImage],
        options: GenerationOptions
    ) -> LanguageModelSession.ResponseStream<String> {
        guard !images.isEmpty, #available(iOS 27.0, *) else {
            return session.streamResponse(to: prompt, options: options)
        }
        return session.streamResponse(options: options) {
            prompt
            for image in images {
                FoundationModels.Attachment(image)
            }
        }
    }

    /// The model sees one prompt: the most recent turns that fit the budget,
    /// then the new message.
    private static func prompt(_ prompt: String, after history: [ChatTurn], budget: Int) -> String {
        guard !history.isEmpty else { return prompt }
        var budget = budget - prompt.count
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

    /// iOS 27 reports a full context as `LanguageModelError`; iOS 26 as
    /// `GenerationError`.
    private static func isContextFull(_ error: Error) -> Bool {
        if #available(iOS 27.0, *), case LanguageModelError.contextSizeExceeded = error { return true }
        #if !os(watchOS)
        if case LanguageModelSession.GenerationError.exceededContextWindowSize = error { return true }
        #endif
        return false
    }

    private static func mapped(_ error: Error) -> Error {
        if #available(iOS 27.0, *), let error = error as? PrivateCloudComputeLanguageModel.Error {
            switch error {
            case .quotaLimitReached: return AIError.dailyLimitReached
            case .networkFailure, .serviceUnavailable: return AIError.network(error.localizedDescription)
            @unknown default: return error
            }
        }
        // iOS 27 reports these as `LanguageModelError`; iOS 26 as
        // `GenerationError`.
        if #available(iOS 27.0, *), let error = error as? LanguageModelError {
            switch error {
            case .guardrailViolation, .refusal: return AIError.blocked
            default: break
            }
        }
        #if !os(watchOS)
        switch error {
        case LanguageModelSession.GenerationError.guardrailViolation,
             LanguageModelSession.GenerationError.refusal:
            return AIError.blocked
        default:
            break
        }
        #endif
        return error
    }
}
