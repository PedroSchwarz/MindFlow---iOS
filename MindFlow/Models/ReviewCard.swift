import Foundation
import SwiftData

/// Something to recall: `front` asks, `back` answers. Kept when its
/// conversation is deleted: what was learned stays.
@Model
final class ReviewCard {
    var id: UUID = UUID()
    /// The conversation it came from, if it still exists.
    var conversationID: UUID?
    /// The `Topic` it's about.
    var interestID: String?
    var front: String = ""
    /// Markdown.
    var back: String = ""
    var easeFactor: Double = CardSchedule.defaultEase
    var intervalDays: Int = 0
    var repetitions: Int = 0
    var dueAt: Date = Date.now
    var lastReviewedAt: Date?
    var createdAt: Date = Date.now

    init(front: String, back: String, schedule: CardSchedule, conversationID: UUID? = nil, interestID: String? = nil, now: Date = .now) {
        self.front = front
        self.back = back
        self.conversationID = conversationID
        self.interestID = interestID
        self.createdAt = now
        self.schedule = schedule
    }

    var schedule: CardSchedule {
        get { CardSchedule(easeFactor: easeFactor, intervalDays: intervalDays, repetitions: repetitions, dueAt: dueAt) }
        set {
            easeFactor = newValue.easeFactor
            intervalDays = newValue.intervalDays
            repetitions = newValue.repetitions
            dueAt = newValue.dueAt
        }
    }

    var topic: Topic? { Topic.find(interestID) }

    /// Schedules the next review from how well it was remembered.
    func review(_ grade: ReviewGrade, now: Date = .now) {
        schedule = schedule.next(grade, now: now)
        lastReviewedAt = now
    }

    /// One card per quiz question: a missed one is due right away, a right
    /// one comes back tomorrow.
    static func cards(
        from questions: [QuizQuestion],
        answers: [Int?],
        conversation: Conversation?,
        now: Date = .now
    ) -> [ReviewCard] {
        zip(questions, answers).compactMap { question, answer in
            guard let answer else { return nil }
            let initial = CardSchedule.initial(now)
            let explanation = question.explanation.isEmpty ? "" : "\n\n\(SpeakLinks.stripped(question.explanation))"
            return ReviewCard(
                front: question.question,
                back: "**\(question.options[question.correctIndex])**\(explanation)",
                schedule: answer == question.correctIndex ? initial.next(.good, now: now) : initial,
                conversationID: conversation?.id,
                interestID: conversation?.interestID,
                now: now
            )
        }
    }
}

/// Every model in the store, for the app and previews alike.
enum AppSchema {
    static let models: [any PersistentModel.Type] = [
        Conversation.self, Message.self, ReviewCard.self, LearningPath.self, PathStep.self,
        QuizResult.self, ReviewLog.self,
    ]
}
