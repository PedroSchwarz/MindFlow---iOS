import Foundation
import SwiftData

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
