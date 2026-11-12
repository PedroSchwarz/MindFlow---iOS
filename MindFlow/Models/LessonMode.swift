import Foundation

/// How deep an answer goes: a quick answer, or a lesson at a level.
enum LessonMode: String, CaseIterable, Identifiable, Codable {
    case quick, beginner, student, expert

    var id: String { rawValue }

    /// Where Home keeps the mode for new questions.
    static let storageKey = "lessonMode"

    var isLesson: Bool { self != .quick }

    var label: LocalizedStringResource {
        switch self {
        case .quick: "Quick answer"
        case .beginner: "Beginner lesson"
        case .student: "Student lesson"
        case .expert: "Expert lesson"
        }
    }

    var shortLabel: LocalizedStringResource {
        switch self {
        case .quick: "Quick"
        case .beginner: "Beginner"
        case .student: "Student"
        case .expert: "Expert"
        }
    }

    var symbol: String {
        switch self {
        case .quick: "bolt"
        case .beginner: "leaf"
        case .student: "graduationcap"
        case .expert: "brain.head.profile"
        }
    }

    /// Who the model writes for, as a prompt phrase.
    var audience: String {
        switch self {
        case .quick: "the learner"
        case .beginner:
            "a beginner: use plain words, explain any term you need, and avoid jargon"
        case .student:
            "a student with some background: introduce the proper terms and the reasoning behind them"
        case .expert:
            "an expert: be precise and technical, cover nuances and trade-offs, and skip the basics"
        }
    }
}
