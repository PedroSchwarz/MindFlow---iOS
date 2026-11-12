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
        try await structured(instructions: instructions, prompt: transcript, schema: Self.quizSchema, invalid: .invalidQuiz)
    }

    func plan(instructions: String, goal: String) async throws -> PathPlanDraft {
        try await structured(instructions: instructions, prompt: goal, schema: Self.planSchema, invalid: .invalidPlan)
    }

    /// A JSON answer in the shape of `schema`, decoded; `invalid` when it
    /// doesn't decode.
    private func structured<T: Decodable>(
        instructions: String,
        prompt: String,
        schema: Schema,
        invalid: AIError
    ) async throws -> T {
        let config = GenerationConfig(responseMIMEType: "application/json", responseSchema: schema)
        do {
            let response = try await model(instructions: instructions, config: config)
                .generateContent(prompt)
            try Self.checkBlocked(response)
            guard let json = response.text?.data(using: .utf8), !json.isEmpty else {
                throw AIError.emptyAnswer
            }
            return try JSONDecoder().decode(T.self, from: json)
        } catch is DecodingError {
            throw invalid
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

    /// Mirrors `PathPlanDraft`'s `@Guide`s.
    private static let planSchema = Schema.object(
        properties: [
            "title": .string(description: "The path, under 40 characters"),
            "summary": .string(description: "What the learner gets out of it, in one sentence"),
            "steps": .array(
                items: .object(
                    properties: [
                        "title": .string(description: "The lesson topic, under 40 characters"),
                        "objective": .string(description: "What the learner can do after it, in one sentence"),
                    ],
                    propertyOrdering: ["title", "objective"]
                ),
                description: "Lessons in order, each building on the ones before it",
                minItems: PathPlan.minSteps,
                maxItems: PathPlan.maxSteps
            ),
        ],
        propertyOrdering: ["title", "summary", "steps"]
    )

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
