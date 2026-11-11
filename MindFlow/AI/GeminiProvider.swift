import Foundation

/// Gemini over its REST API, for what the on-device model can't do well.
///
/// DEVELOPMENT ONLY: calls Gemini directly with a key from the build
/// settings. Before release this points at the proxy, which checks App Attest
/// and the subscription and holds the key.
struct GeminiProvider: AIProvider {
    let kind: AIProviderKind = .cloud
    let apiKey: String
    let model: String

    private static let baseURL = URL(string: "https://generativelanguage.googleapis.com/v1beta/models")!

    /// Finish reasons that mean the answer was withheld.
    private static let blockedReasons: Set<String> = [
        "SAFETY", "RECITATION", "BLOCKLIST", "PROHIBITED_CONTENT", "SPII",
    ]

    /// `nil` when no key is configured.
    static func fromBundle(_ bundle: Bundle = .main) -> GeminiProvider? {
        let key = (bundle.object(forInfoDictionaryKey: "GeminiAPIKey") as? String ?? "")
            .trimmingCharacters(in: .whitespaces)
        guard !key.isEmpty, !key.hasPrefix("$(") else { return nil }
        let model = (bundle.object(forInfoDictionaryKey: "GeminiModel") as? String)
            .flatMap { $0.isEmpty || $0.hasPrefix("$(") ? nil : $0 } ?? "gemini-3.8-flash"
        return GeminiProvider(apiKey: key, model: model)
    }

    func streamText(
        instructions: String,
        history: [ChatTurn],
        prompt: String
    ) -> AsyncThrowingStream<String, Error> {
        let request: URLRequest
        do {
            request = try makeRequest(
                method: "streamGenerateContent",
                query: [URLQueryItem(name: "alt", value: "sse")],
                body: body(instructions: instructions, history: history, prompt: prompt)
            )
        } catch {
            return AsyncThrowingStream { $0.finish(throwing: error) }
        }

        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let (bytes, response) = try await URLSession.shared.bytes(for: request)
                    try await Self.check(response, bytes: bytes)
                    var answer = ""
                    for try await line in bytes.lines {
                        guard line.hasPrefix("data:") else { continue }
                        let payload = Data(line.dropFirst(5).utf8)
                        let chunk = try JSONDecoder().decode(GeminiResponse.self, from: payload)
                        try Self.checkBlocked(chunk)
                        let text = chunk.text
                        if !text.isEmpty {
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
        var body = body(instructions: instructions, history: [], prompt: transcript)
        body["generationConfig"] = [
            "responseMimeType": "application/json",
            "responseJsonSchema": QuizDraft.jsonSchema,
        ]
        let request = try makeRequest(method: "generateContent", query: [], body: body)
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            try Self.check(response, data: data)
            let decoded = try JSONDecoder().decode(GeminiResponse.self, from: data)
            try Self.checkBlocked(decoded)
            guard let json = decoded.text.data(using: .utf8), !json.isEmpty else {
                throw AIError.emptyAnswer
            }
            return try JSONDecoder().decode(QuizDraft.self, from: json)
        } catch is DecodingError {
            throw AIError.invalidQuiz
        } catch {
            throw Self.mapped(error)
        }
    }

    // MARK: - Request

    private func body(instructions: String, history: [ChatTurn], prompt: String) -> [String: Any] {
        var contents: [[String: Any]] = history.map { turn in
            ["role": turn.role == .user ? "user" : "model", "parts": [["text": turn.text]]]
        }
        contents.append(["role": "user", "parts": [["text": prompt]]])
        return [
            "systemInstruction": ["parts": [["text": instructions]]],
            "contents": contents,
        ]
    }

    private func makeRequest(method: String, query: [URLQueryItem], body: [String: Any]) throws -> URLRequest {
        var url = Self.baseURL.appending(path: "\(model):\(method)")
        if !query.isEmpty { url.append(queryItems: query) }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        request.timeoutInterval = 90
        return request
    }

    // MARK: - Response

    private static func check(_ response: URLResponse, bytes: URLSession.AsyncBytes) async throws {
        guard let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) else { return }
        var data = Data()
        for try await byte in bytes { data.append(byte) }
        try check(response, data: data)
    }

    private static func check(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) else { return }
        let message = (try? JSONDecoder().decode(GeminiErrorEnvelope.self, from: data))?.error.message
        throw AIError.network(message ?? "HTTP \(http.statusCode)")
    }

    private static func checkBlocked(_ response: GeminiResponse) throws {
        if response.promptFeedback?.blockReason != nil { throw AIError.blocked }
        if let reason = response.candidates?.first?.finishReason, blockedReasons.contains(reason) {
            throw AIError.blocked
        }
    }

    private static func mapped(_ error: Error) -> Error {
        if error is AIError || error is CancellationError { return error }
        if let urlError = error as? URLError {
            return urlError.code == .cancelled ? CancellationError() : AIError.network(urlError.localizedDescription)
        }
        return error
    }
}

nonisolated private struct GeminiResponse: Decodable {
    struct Candidate: Decodable {
        let content: Content?
        let finishReason: String?
    }
    struct Content: Decodable { let parts: [Part]? }
    struct Part: Decodable {
        let text: String?
        /// Thought summaries, which aren't part of the answer.
        let thought: Bool?
    }
    struct PromptFeedback: Decodable { let blockReason: String? }

    let candidates: [Candidate]?
    let promptFeedback: PromptFeedback?

    var text: String {
        (candidates?.first?.content?.parts ?? [])
            .filter { $0.thought != true }
            .compactMap(\.text)
            .joined()
    }
}

nonisolated private struct GeminiErrorEnvelope: Decodable {
    struct Body: Decodable { let message: String }
    let error: Body
}
