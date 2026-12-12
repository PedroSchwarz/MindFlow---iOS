import Foundation

enum AIError: LocalizedError, Equatable {
    /// No model can take the request: on-device AI is unavailable and cloud
    /// AI is off or not configured.
    case unavailable
    /// The free cloud answers for this month are used up.
    case needsPremium
    /// The model withheld the answer (safety, recitation…). Its message
    /// points to help too: a learner in danger is often withheld as well.
    case blocked
    case emptyAnswer
    case invalidQuiz
    case invalidPlan
    /// Only Premium includes it, e.g. pronunciation feedback.
    case premiumFeature
    /// A photo with no text to read needs the cloud, and cloud AI is off.
    case imageNeedsCloud
    /// Apple's daily Private Cloud Compute limit for this learner is spent.
    case dailyLimitReached
    /// Nothing was heard in a pronunciation attempt.
    case notHeard
    /// This device can't recognize speech in the language practiced.
    case cantListen
    case network(String)

    var errorDescription: String? {
        switch self {
        case .unavailable:
            String(localized: "AI isn't available right now. MindFlow needs Apple Intelligence on this device, or cloud AI turned on in Settings.")
        case .needsPremium:
            String(localized: "You've used this month's free cloud answers. MindFlow Premium unlocks unlimited lessons.")
        case .blocked:
            String(localized: "This answer was withheld. Try asking another way. If you're going through something hard, please talk to a trusted adult or contact a helpline.")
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
        case .notHeard:
            String(localized: "Couldn't hear you. Try again a little closer to the microphone.")
        case .cantListen:
            String(localized: "This device can't check pronunciation in this language yet.")
        case .dailyLimitReached:
            String(localized: "You've reached today's limit for cloud answers. Try again tomorrow.")
        case .network(let detail):
            String(localized: "Couldn't reach the AI service. \(detail)")
        }
    }
}
