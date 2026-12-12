import Foundation

/// What a request is for; decides which model takes it.
enum AITask {
    case answer(LessonMode)
    case followUp
    case quiz
    case explain
    case plan
    case starters

    /// Writing a lesson or planning a path from scratch leans on world
    /// knowledge, which the small on-device model lacks: the cloud takes them
    /// for Premium learners.
    var prefersCloud: Bool {
        switch self {
        case .answer(let mode): mode.isLesson
        case .plan: true
        default: false
        }
    }
}
