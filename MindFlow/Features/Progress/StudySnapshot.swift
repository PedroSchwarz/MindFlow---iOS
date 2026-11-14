import SwiftUI

/// Everything learned so far, read from the store: what was asked, quizzed
/// and reviewed, and when.
struct StudySnapshot {
    let streakDays: Int
    /// Actions per local day for the last 7 days, oldest first.
    let weekActions: [Int]
    let questionCount: Int
    let lessonCount: Int
    let quizCount: Int
    let quizAccuracy: Double?
    let cardCount: Int
    let masteredCardCount: Int
    let dueCardCount: Int
    /// Conversations per topic, most first.
    let byTopic: [(topic: Topic, count: Int)]
    let recommendation: LevelRecommendation?

    var todayActions: Int { weekActions.last ?? 0 }

    init(
        questions: [Message],
        conversations: [Conversation],
        quizzes: [QuizResult],
        questionLogs: [QuestionLog],
        reviews: [ReviewLog],
        cards: [ReviewCard],
        now: Date = .now
    ) {
        // From logs rather than lessons, so deleting a lesson or path keeps
        // the days it was studied. Totals below count what's still kept.
        let activity = QuestionLog.dates(questionLogs) + quizzes.map(\.createdAt) + reviews.map(\.reviewedAt)
        streakDays = StudyStats.streakDays(activity, now: now)
        weekActions = StudyStats.actionsPerDay(activity, now: now)
        questionCount = questions.count
        lessonCount = conversations.count { $0.mode.isLesson }
        quizCount = quizzes.count
        let asked = quizzes.reduce(0) { $0 + $1.questionCount }
        quizAccuracy = asked == 0 ? nil : Double(quizzes.reduce(0) { $0 + $1.correctCount }) / Double(asked)
        cardCount = cards.count
        masteredCardCount = cards.count { $0.schedule.isMastered }
        dueCardCount = cards.count { $0.schedule.isDue(now) }
        byTopic = Dictionary(grouping: conversations.compactMap(\.topic), by: \.self)
            .map { (topic: $0.key, count: $0.value.count) }
            .sorted { $0.count > $1.count }
        recommendation = LevelRecommendation(
            quizzes: quizzes.map { .init(level: $0.level, correct: $0.correctCount, total: $0.questionCount, date: $0.createdAt) },
            cards: cards.filter { $0.lastReviewedAt != nil }.map { .init(easeFactor: $0.easeFactor, repetitions: $0.repetitions) }
        )
    }
}
