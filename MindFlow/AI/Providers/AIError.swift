import Foundation

enum AIError: LocalizedError, Equatable {
    /// No model can take the request: on-device AI is unavailable and cloud
    /// AI is off or not configured.
    case unavailable
    /// The free cloud answers for this month are used up.
    case needsPremium
    /// The model withheld the answer (safety, recitation…).
    case blocked
    case emptyAnswer
    case invalidQuiz
    case invalidPlan
    /// Only Premium includes it, e.g. pronunciation feedback.
    case premiumFeature
    /// A photo with no text to read needs Gemini, and cloud AI is off.
    case imageNeedsCloud
    case network(String)
    /// Only cloud AI could do it, and the learner is under 18.
    case adultsOnly

    var errorDescription: String? {
        switch self {
        case .unavailable:
            String(localized: "On-device AI isn't available here, and cloud AI is off. Turn it on in Settings to continue.")
        case .needsPremium:
            String(localized: "You've used this month's free cloud answers. MindFlow Premium unlocks unlimited lessons.")
        case .blocked:
            String(localized: "This answer was withheld. Try rephrasing the question.")
        case .emptyAnswer:
            String(localized: "The model didn't return an answer. Try again.")
        case .invalidQuiz:
            String(localized: "Couldn't write a quiz for this lesson. Try again.")
        case .invalidPlan:
            String(localized: "Couldn't plan a path for this goal. Try describing it differently.")
        case .imageNeedsCloud:
            String(localized: "This photo has no text to read on this device. Turn on cloud AI in Settings to learn from it.")
        case .premiumFeature:
            String(localized: "Pronunciation feedback comes with MindFlow Premium.")
        case .network(let detail):
            String(localized: "Couldn't reach the AI service. \(detail)")
        case .adultsOnly:
            String(localized: "This needs cloud AI, which is only for adults.")
        }
    }
}
