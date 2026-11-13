import Foundation
import Testing
@testable import MindFlow

@Suite struct CardScheduleTests {
    private let calendar = Calendar(identifier: .gregorian)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func days(_ schedule: CardSchedule) throws -> Int {
        try #require(calendar.dateComponents([.day], from: now, to: schedule.dueAt).day)
    }

    @Test func newCardsAreDueRightAway() {
        let schedule = CardSchedule.initial(now)
        #expect(schedule.isDue(now))
        #expect(!schedule.isMastered)
    }

    @Test func goodRecallsSpreadOut() throws {
        var schedule = CardSchedule.initial(now)
        schedule = schedule.next(.good, now: now, calendar: calendar)
        #expect(schedule.intervalDays == 1)
        #expect(try days(schedule) == 1)
        schedule = schedule.next(.good, now: now, calendar: calendar)
        #expect(schedule.intervalDays == 6)
        schedule = schedule.next(.good, now: now, calendar: calendar)
        #expect(schedule.intervalDays == 15, "6 days × 2.5 ease")
        #expect(schedule.repetitions == 3)
        #expect(schedule.easeFactor == CardSchedule.defaultEase)
    }

    @Test func againStartsOverInTenMinutes() {
        let learned = CardSchedule(easeFactor: 2.5, intervalDays: 30, repetitions: 5, dueAt: now)
        let lapsed = learned.next(.again, now: now, calendar: calendar)
        #expect(lapsed.intervalDays == 0)
        #expect(lapsed.repetitions == 0)
        #expect(lapsed.dueAt == now.addingTimeInterval(CardSchedule.relearnDelay))
        #expect(lapsed.easeFactor < learned.easeFactor)
    }

    @Test func hardIsShorterAndEasyLongerThanGood() {
        let schedule = CardSchedule(easeFactor: 2.5, intervalDays: 6, repetitions: 2, dueAt: now)
        let hard = schedule.next(.hard, now: now, calendar: calendar).intervalDays
        let good = schedule.next(.good, now: now, calendar: calendar).intervalDays
        let easy = schedule.next(.easy, now: now, calendar: calendar).intervalDays
        #expect(hard < good)
        #expect(good < easy)
    }

    @Test func easeNeverDropsBelowTheMinimum() {
        var schedule = CardSchedule.initial(now)
        for _ in 0..<20 { schedule = schedule.next(.again, now: now, calendar: calendar) }
        #expect(schedule.easeFactor == CardSchedule.minimumEase)
    }

    @Test func threeWeeksIsMastered() {
        let schedule = CardSchedule(easeFactor: 2.5, intervalDays: 21, repetitions: 4, dueAt: now)
        #expect(schedule.isMastered)
    }
}

@Suite struct ReviewCardTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func question(_ text: String) throws -> QuizQuestion {
        try #require(QuizQuestion(QuizDraftQuestion(
            question: text,
            options: ["A", "B", "C", "D"],
            correctIndex: 0,
            explanation: "Because A."
        )))
    }

    @Test func quizAnswersBecomeCards() throws {
        let questions = try [question("Right?"), question("Missed?"), question("Skipped?")]
        let right = questions[0].correctIndex
        let wrong = (questions[1].correctIndex + 1) % 4
        let cards = ReviewCard.cards(from: questions, answers: [right, wrong, nil], conversation: nil, now: now)

        #expect(cards.count == 2, "unanswered questions are skipped")
        #expect(cards[0].front == "Right?")
        #expect(cards[0].back == "**A**\n\nBecause A.")
        #expect(!cards[0].schedule.isDue(now), "a right answer comes back tomorrow")
        #expect(cards[1].schedule.isDue(now), "a missed one is due right away")
    }

    @Test func reviewingReschedules() {
        let card = ReviewCard(front: "Q", back: "A", schedule: .initial(now), now: now)
        card.review(.good, now: now)
        #expect(card.intervalDays == 1)
        #expect(card.lastReviewedAt == now)
        #expect(!card.schedule.isDue(now))
    }
}
