/// Hands out the model for a request. `AIRouter` decides with its rules;
/// tests stand in a fake so view models can be checked without a model.
protocol AIProviderSource {
    /// `needsVision` is a photo with no text to read: only Gemini can see it.
    func provider(for task: AITask, inputLength: Int, needsVision: Bool) throws -> any AIProvider
}

extension AIProviderSource {
    func provider(for task: AITask, inputLength: Int) throws -> any AIProvider {
        try provider(for: task, inputLength: inputLength, needsVision: false)
    }
}
