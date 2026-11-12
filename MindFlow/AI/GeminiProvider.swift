import FirebaseAILogic
import Foundation

/// Gemini through Firebase AI Logic: Firebase holds the key and only answers
/// requests that pass App Check, so nothing secret ships in the app.
struct GeminiProvider: AIProvider {
    let kind: AIProviderKind = .cloud
    let modelName: String

    static let defaultModel = "gemini-3.8-flash"

    /// Finish reasons that mean the answer was withheld.
    private static let blockedReasons: [FinishReason] = [
        .safety, .recitation, .blocklist, .prohibitedContent, .spii,
    ]

    /// The model from the `GeminiModel` build setting, or the default.
    init(modelName: String? = nil) {
        let configured = (Bundle.main.object(forInfoDictionaryKey: "GeminiModel") as? String)
            .flatMap { $0.isEmpty || $0.hasPrefix("$(") ? nil : $0 }
        self.modelName = modelName ?? configured ?? Self.defaultModel
    }

    func streamText(
        instructions: String,
        history: [ChatTurn],
        prompt: String
    ) -> AsyncThrowingStream<String, Error> {
        let model = model(instructions: instructions)
        let contents = history.map { turn in
            ModelContent(role: turn.role == .user ? "user" : "model", parts: turn.text)
        } + [ModelContent(role: "user", parts: prompt)]

        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var answer = ""
                    for try await chunk in try model.generateContentStream(contents) {
                        try Self.checkBlocked(chunk)
                        if let text = chunk.text, !text.isEmpty {
                            answer += text
                            continuation.yield(answer)
                        }
                    }
                    guard !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                        throw AIError.emptyAnswer
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: Self.mapped(error))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func quiz(instructions: String, transcript: String) async throws -> QuizDraft {
        let config = GenerationConfig(responseMIMEType: "application/json", responseSchema: Self.quizSchema)
        do {
            let response = try await model(instructions: instructions, config: config)
                .generateContent(transcript)
            try Self.checkBlocked(response)
            guard let json = response.text?.data(using: .utf8), !json.isEmpty else {
                throw AIError.emptyAnswer
            }
            return try JSONDecoder().decode(QuizDraft.self, from: json)
        } catch is DecodingError {
            throw AIError.invalidQuiz
        } catch {
            throw Self.mapped(error)
        }
    }

    // MARK: - Model

    private func model(instructions: String, config: GenerationConfig? = nil) -> GenerativeModel {
        FirebaseAI.firebaseAI(backend: .googleAI()).generativeModel(
            modelName: modelName,
            generationConfig: config,
            systemInstruction: ModelContent(role: "system", parts: instructions)
        )
    }

    /// Mirrors `QuizDraft`'s `@Guide`s, for Gemini's structured output.
    private static let quizSchema = Schema.object(properties: [
        "questions": .array(items: .object(
            properties: [
                "question": .string(description: "The question, about one important idea of the lesson"),
                "options": .array(
                    items: .string(),
                    description: "Four plausible answers, exactly one of them correct",
                    minItems: 4,
                    maxItems: 4
                ),
                "correctIndex": .integer(
                    description: "Index of the correct answer in options",
                    minimum: 0,
                    maximum: 3
                ),
                "explanation": .string(description: "Why that answer is correct, in one sentence"),
            ],
            propertyOrdering: ["question", "options", "correctIndex", "explanation"]
        )),
    ])

    // MARK: - Errors

    private static func checkBlocked(_ response: GenerateContentResponse) throws {
        if response.promptFeedback?.blockReason != nil { throw AIError.blocked }
        if let reason = response.candidates.first?.finishReason, blockedReasons.contains(reason) {
            throw AIError.blocked
        }
    }

    private static func mapped(_ error: Error) -> Error {
        switch error {
        case is AIError, is CancellationError:
            return error
        case GenerateContentError.internalError(let underlying):
            // Network, App Check and backend failures come wrapped in here.
            return mapped(underlying)
        case GenerateContentError.promptBlocked:
            return AIError.blocked
        case GenerateContentError.responseStoppedEarly(let reason, _) where blockedReasons.contains(reason):
            return AIError.blocked
        case let urlError as URLError:
            return urlError.code == .cancelled ? CancellationError() : AIError.network(urlError.localizedDescription)
        default:
            return AIError.network(String(describing: error))
        }
    }
}
