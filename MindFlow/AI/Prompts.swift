import Foundation

/// System prompts, ported from the Flutter app.
enum Prompts {
    static let quizLength = 5

    private static let formatting =
        "Format with Markdown (short paragraphs, lists, bold key terms) when it helps. "
        + "Write formulas and symbols as plain text or Unicode (Na⁺, x², √2), never LaTeX: "
        + "it is shown as is. Answer in the language of the question. If you are not sure "
        + "about something, say so instead of guessing."

    static func answer(
        _ mode: LessonMode,
        topic: Topic? = nil,
        curriculum: String? = nil,
        on provider: AIProviderKind
    ) -> String {
        let role: String
        switch mode {
        case .quick:
            role = "You answer questions in a learning app. Be clear, accurate and brief: "
                + "lead with the direct answer, then add only the context that helps understand it."
        default:
            role = "You are a patient tutor in a learning app, teaching \(mode.audience). "
                + "Explain step by step, build on what the learner already knows, use a concrete "
                + "example or analogy, and end with one short question that checks their understanding."
        }
        // The small model drifts on long answers: keep it short and humble.
        let length = provider == .onDevice
            ? " Keep it under 250 words. Stick to well-established facts."
            : ""
        let about = topic.map {
            " The conversation is about \($0.promptName): answer from the perspective of this topic."
        } ?? ""
        let path = curriculum.map { " \($0)" } ?? ""
        return role + about + path + length + " " + formatting
    }

    static func plan(level: LessonMode, topic: Topic?) -> String {
        let about = topic.map {
            " The learner is interested in \($0.promptName): draw examples from it where they fit."
        } ?? ""
        return "You design learning paths. Break the learner's goal into "
            + "\(PathPlan.minSteps) to \(PathPlan.maxSteps) lessons taken in order, from the foundations "
            + "to applying them, for \(level.audience). Each lesson builds on the ones before it and "
            + "is small enough for one sitting. Give each a short title naming its topic and a "
            + "one-sentence objective saying what the learner can do after it. Also give the path a "
            + "short title and a one-sentence summary.\(about) Use the language of the goal."
    }

    static func quiz(_ mode: LessonMode) -> String {
        "You write quizzes that check what a learner understood from a conversation. "
            + "Write \(quizLength) multiple-choice questions for \(mode.audience) about the most "
            + "important ideas in it, from recall to applying them. Each has four plausible options "
            + "with exactly one correct, and a one-sentence explanation of why. Use the language of "
            + "the conversation."
    }

    static func transcript(_ messages: [Message]) -> String {
        messages
            .map { "\($0.role == .user ? "Learner" : "Answer"):\n\($0.text)" }
            .joined(separator: "\n\n")
    }
}
