import Foundation
import SwiftData
import Testing
@testable import MindFlow

@Suite struct StudyStatsTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return calendar
    }()

    private func date(_ day: Int, _ hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour))!
    }

    @Test func noActivityNoStreak() {
        #expect(StudyStats.streakDays([], now: date(12), calendar: calendar) == 0)
    }

    @Test func countsDaysInARowEndingToday() {
        let activity = [date(10), date(11, 8), date(11, 22), date(12, 1)]
        #expect(StudyStats.streakDays(activity, now: date(12), calendar: calendar) == 3)
    }

    @Test func aStreakEndingYesterdayStillCounts() {
        let activity = [date(10), date(11)]
        #expect(StudyStats.streakDays(activity, now: date(12, 23), calendar: calendar) == 2)
    }

    @Test func aMissedDayBreaksIt() {
        let activity = [date(8), date(9), date(11)]
        #expect(StudyStats.streakDays(activity, now: date(12), calendar: calendar) == 1)
        #expect(StudyStats.streakDays(activity, now: date(13), calendar: calendar) == 0)
    }

    @Test func actionsPerDayIsOldestFirst() {
        let activity = [date(12, 9), date(12, 10), date(11), date(6), date(5)]
        let week = StudyStats.actionsPerDay(activity, now: date(12, 20), calendar: calendar)
        #expect(week == [1, 0, 0, 0, 0, 1, 2], "Nov 6 to Nov 12; Nov 5 is out of the week")
    }
}

@Suite struct LevelRecommendationTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func quiz(_ level: LessonMode, _ correct: Int, at minute: Int) -> LevelRecommendation.Quiz {
        .init(level: level, correct: correct, total: 5, date: start.addingTimeInterval(Double(minute) * 60))
    }

    @Test func nothingBeforeALessonQuiz() {
        #expect(LevelRecommendation(quizzes: []) == nil)
        #expect(LevelRecommendation(quizzes: [quiz(.quick, 5, at: 0)]) == nil)
    }

    @Test func oneQuizIsNotEnoughToMove() throws {
        let recommendation = try #require(LevelRecommendation(quizzes: [quiz(.beginner, 5, at: 0)]))
        #expect(recommendation.change == .keep)
        #expect(recommendation.level == .beginner)
    }

    @Test func stepsUpAfterStrongQuizzes() throws {
        let recommendation = try #require(LevelRecommendation(quizzes: [quiz(.beginner, 5, at: 0), quiz(.beginner, 5, at: 1)]))
        #expect(recommendation.change == .stepUp)
        #expect(recommendation.level == .student)
        #expect(recommendation.accuracy == 1)
    }

    @Test func stepsDownAfterWeakQuizzes() throws {
        let recommendation = try #require(LevelRecommendation(quizzes: [quiz(.expert, 1, at: 0), quiz(.expert, 2, at: 1)]))
        #expect(recommendation.change == .stepDown)
        #expect(recommendation.level == .student)
    }

    @Test func expertsAndBeginnersStayAtTheEnds() throws {
        let expert = try #require(LevelRecommendation(quizzes: [quiz(.expert, 5, at: 0), quiz(.expert, 5, at: 1)]))
        #expect(expert.change == .keep)
        let beginner = try #require(LevelRecommendation(quizzes: [quiz(.beginner, 0, at: 0), quiz(.beginner, 1, at: 1)]))
        #expect(beginner.change == .keep)
    }

    @Test func onlyTheLatestLevelCounts() throws {
        let recommendation = try #require(LevelRecommendation(quizzes: [
            quiz(.beginner, 0, at: 0), quiz(.beginner, 0, at: 1),
            quiz(.student, 5, at: 2), quiz(.student, 5, at: 3),
        ]))
        #expect(recommendation.basedOn == .student)
        #expect(recommendation.level == .expert)
    }

    @Test func slippingCardsSayReviewFirst() throws {
        let slipping = Array(repeating: LevelRecommendation.Card(easeFactor: 1.5, repetitions: 0), count: 5)
        let recommendation = try #require(LevelRecommendation(
            quizzes: [quiz(.student, 5, at: 0), quiz(.student, 5, at: 1)],
            cards: slipping
        ))
        #expect(recommendation.change == .reviewFirst)
        #expect(recommendation.level == .student)
    }
}

@MainActor
@Suite struct QuestionLogTests {
    private let container: ModelContainer
    private let context: ModelContext
    private let defaults: UserDefaults

    init() throws {
        container = try ModelContainer(
            for: Schema(AppSchema.models),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        context = ModelContext(container)
        defaults = UserDefaults(suiteName: "QuestionLogTests-\(UUID())")!
    }

    private func ask(_ text: String) -> Message {
        let conversation = Conversation(title: text, mode: .student, topic: nil)
        context.insert(conversation)
        let message = Message(role: .user, text: text)
        context.insert(message)
        message.conversation = conversation
        return message
    }

    private func logs() throws -> [QuestionLog] {
        try context.fetch(FetchDescriptor<QuestionLog>())
    }

    @Test func deletingALessonKeepsItsQuestionInTheLog() throws {
        let question = ask("Why is the sky blue?")
        QuestionLog.record(question, in: context)
        try context.save()

        context.delete(try #require(question.conversation))
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<Message>()) == 0)
        #expect(try logs().map(\.id) == [question.id])
    }

    @Test func backfillLogsEarlierQuestionsOnce() throws {
        let logged = ask("Logged already")
        QuestionLog.record(logged, in: context)
        _ = ask("Asked before the log")
        let answer = Message(role: .model, text: "Not a question")
        context.insert(answer)
        try context.save()

        QuestionLog.backfill(in: context, defaults: defaults)
        #expect(try logs().count == 2)

        _ = ask("Asked after the backfill, without logging")
        try context.save()
        QuestionLog.backfill(in: context, defaults: defaults)
        #expect(try logs().count == 2, "runs once per device")
    }

    @Test func aQuestionLoggedTwiceCountsOnce() throws {
        let question = ask("Synced from two devices")
        #expect(QuestionLog.dates([QuestionLog(question: question), QuestionLog(question: question)]) == [question.createdAt])
    }
}
