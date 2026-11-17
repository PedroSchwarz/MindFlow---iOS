import FirebaseAILogic
import Foundation

/// Gemini through Firebase AI Logic: Firebase holds the key and only answers
/// requests that pass App Check, so nothing secret ships in the app.
struct GeminiProvider: AIProvider {
    let kind: AIProviderKind = .cloud
    let modelName: String

    static let defaultModel = "gemini-3.8-flash"

    /// Several times a full lesson, thinking included, so only a model
    /// that won't stop ever reaches it.
    static let maximumAnswerTokens = 8_192

    /// Stricter than Gemini's defaults, since learners can be any age.
    /// Sexual content is held back at the lowest level; the rest from
    /// medium, so history, biology and health lessons still get through.
    private static let safetySettings = [
        SafetySetting(harmCategory: .sexuallyExplicit, threshold: .blockLowAndAbove),
        SafetySetting(harmCategory: .harassment, threshold: .blockMediumAndAbove),
        SafetySetting(harmCategory: .hateSpeech, threshold: .blockMediumAndAbove),
        SafetySetting(harmCategory: .dangerousContent, threshold: .blockMediumAndAbove),
    ]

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
        prompt: String,
        attachment: Attachment?
    ) -> AsyncThrowingStream<String, Error> {
        let model = model(
            instructions: instructions,
            config: GenerationConfig(maxOutputTokens: Self.maximumAnswerTokens)
        )
        var parts: [any Part] = [TextPart(prompt)]
        if let attachment {
            parts.append(InlineDataPart(data: attachment.data, mimeType: attachment.mimeType))
        }
        let contents = history.map { turn in
            var turnParts: [any Part] = [TextPart(turn.text)]
            if let file = turn.attachment {
                turnParts.append(InlineDataPart(data: file.data, mimeType: file.mimeType))
            }
            return ModelContent(role: turn.role == .user ? "user" : "model", parts: turnParts)
        } + [ModelContent(role: "user", parts: parts)]

        // Each value is the whole answer so far, so only the newest matters.
        let (stream, continuation) = AsyncThrowingStream.makeStream(
            of: String.self,
            bufferingPolicy: .bufferingNewest(1)
        )
        let task = Task {
            do {
                var answer = ""
                do {
                    for try await chunk in try model.generateContentStream(contents) {
                        try Self.checkBlocked(chunk)
                        if let text = chunk.text, !text.isEmpty {
                            answer += text
                            continuation.yield(answer)
                        }
                    }
                } catch GenerateContentError.responseStoppedEarly(.maxTokens, let response) {
                    // Hit the length cap: keep what it wrote, plus the last chunk.
                    answer += response.text ?? ""
                    continuation.yield(answer)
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
        return stream
    }

    func quiz(instructions: String, transcript: String) async throws -> QuizDraft {
        try await structured(instructions: instructions, parts: [TextPart(transcript)], schema: Self.quizSchema, invalid: .invalidQuiz)
    }

    func plan(instructions: String, goal: String) async throws -> PathPlanDraft {
        try await structured(instructions: instructions, parts: [TextPart(goal)], schema: Self.planSchema, invalid: .invalidPlan)
    }

    func starters(instructions: String, topic: String) async throws -> StartersDraft {
        try await structured(instructions: instructions, parts: [TextPart(topic)], schema: Self.startersSchema, invalid: .emptyAnswer)
    }

    /// Rates `recording` (WAV) as an attempt at `phrase`. The recording is
    /// sent once and never kept.
    func pronunciation(
        phrase: String,
        language: PracticeLanguage,
        recording: Data,
        explainIn: String
    ) async throws -> PronunciationFeedback {
        let feedback: PronunciationFeedback = try await structured(
            instructions: Prompts.pronunciation(language, explainIn: explainIn),
            parts: [
                TextPart("Target phrase: \(phrase.trimmingCharacters(in: .whitespacesAndNewlines))"),
                InlineDataPart(data: recording, mimeType: "audio/wav"),
            ],
            schema: Self.pronunciationSchema,
            invalid: .emptyAnswer
        )
        return feedback.cleaned
    }

    /// A JSON answer in the shape of `schema`, decoded; `invalid` when it
    /// doesn't decode.
    private func structured<T: Decodable>(
        instructions: String,
        parts: [any Part],
        schema: Schema,
        invalid: AIError
    ) async throws -> T {
        let config = GenerationConfig(responseMIMEType: "application/json", responseSchema: schema)
        do {
            let response = try await model(instructions: instructions, config: config)
                .generateContent([ModelContent(role: "user", parts: parts)])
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
            safetySettings: Self.safetySettings,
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
                "spoken": .boolean(
                    description: "Answered by saying the correct option aloud instead of picking it; only when asked for"
                ),
            ],
            optionalProperties: ["spoken"],
            propertyOrdering: ["question", "options", "correctIndex", "explanation", "spoken"]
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
            "practiceLanguage": .enumeration(
                values: PracticeLanguage.allCases.map(\.tag),
                description: "Only when the goal is to understand and speak this language, so the learner "
                    + "practices hearing and saying it. Leave it out for anything else, including studying "
                    + "a language's history, literature or linguistics"
            ),
        ],
        optionalProperties: ["practiceLanguage"],
        propertyOrdering: ["title", "summary", "steps", "practiceLanguage"]
    )

    /// Mirrors `StartersDraft`.
    private static let startersSchema = Schema.object(properties: [
        "questions": .array(
            items: .string(),
            description: "Concrete, curious questions, each under 60 characters",
            minItems: CustomTopic.starterCount,
            maxItems: CustomTopic.starterCount
        ),
    ])

    /// Mirrors `PronunciationFeedback`.
    private static let pronunciationSchema = Schema.object(
        properties: [
            "heard": .string(description: "Exactly what the learner said, transcribed as heard, mistakes "
                + "included; empty when no speech was heard"),
            "rating": .enumeration(
                values: PronunciationFeedback.Rating.allCases.map(\.rawValue),
                description: "good: a native speaker would understand it easily. close: understandable, "
                    + "with a sound or two off. tryAgain: hard to understand, a different phrase, or no speech"
            ),
            "tips": .array(
                items: .string(),
                description: "Up to 3 specific sounds or words to fix, each saying what was heard and how "
                    + "to say it instead; empty when the rating is good"
            ),
        ],
        propertyOrdering: ["heard", "rating", "tips"]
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
