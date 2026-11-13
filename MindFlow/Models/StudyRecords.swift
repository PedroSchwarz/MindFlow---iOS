import Foundation
import SwiftData

/// One finished quiz. Kept when its conversation is deleted, for progress
/// and the level suggestion.
@Model
final class QuizResult {
    #Index<QuizResult>([\.createdAt])

    var id: UUID = UUID()
    var conversationID: UUID?
    var interestID: String?
    /// The lesson's `LessonMode` raw value; `quick` for a quick answer.
    var levelRaw: String = LessonMode.quick.rawValue
    var correctCount: Int = 0
    var questionCount: Int = 0
    var createdAt: Date = Date.now

    init(conversation: Conversation?, correct: Int, of total: Int, now: Date = .now) {
        self.conversationID = conversation?.id
        self.interestID = conversation?.interestID
        self.levelRaw = (conversation?.mode ?? .quick).rawValue
        self.correctCount = correct
        self.questionCount = total
        self.createdAt = now
    }

    var level: LessonMode { LessonMode(rawValue: levelRaw) ?? .quick }
}

/// One review of a card, for daily activity: a card only holds its latest.
@Model
final class ReviewLog {
    #Index<ReviewLog>([\.reviewedAt])

    var id: UUID = UUID()
    var cardID: UUID?
    /// A `ReviewGrade` raw value.
    var gradeRaw: String = ReviewGrade.good.rawValue
    var reviewedAt: Date = Date.now

    init(card: ReviewCard, grade: ReviewGrade, now: Date = .now) {
        self.cardID = card.id
        self.gradeRaw = grade.rawValue
        self.reviewedAt = now
    }
}
