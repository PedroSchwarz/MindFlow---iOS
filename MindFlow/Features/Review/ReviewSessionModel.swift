import Foundation
import Observation
import SwiftData

/// One sitting in the Review tab: which card shows, whether its answer is
/// revealed, and how the cards reviewed so far were graded.
@Observable
final class ReviewSessionModel {
    /// The time cards are judged due against; moved forward as time passes
    /// so cards that come due meanwhile appear.
    private(set) var now: Date
    private(set) var isRevealed = false
    private(set) var reviewedCount = 0
    private(set) var grades: [ReviewGrade: Int] = [:]

    init(now: Date = .now) {
        self.now = now
    }

    /// Cards due now, soonest first, from cards sorted by due date.
    func due(_ cards: [ReviewCard]) -> [ReviewCard] {
        cards.filter { $0.schedule.isDue(now) }
    }

    func reveal() {
        isRevealed = true
    }

    func refresh(now: Date = .now) {
        self.now = now
    }

    /// Schedules the card's next review, logs it for daily activity, and
    /// moves on to the next card.
    func grade(_ card: ReviewCard, _ grade: ReviewGrade, in context: ModelContext, now: Date = .now) {
        card.review(grade, now: now)
        context.insert(ReviewLog(card: card, grade: grade, now: now))
        self.now = now
        isRevealed = false
        reviewedCount += 1
        grades[grade, default: 0] += 1
    }
}
