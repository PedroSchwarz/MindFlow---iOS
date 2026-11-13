import Foundation
import SwiftData
import Testing
@testable import MindFlow

@Suite struct ReviewForecastTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()
    /// Noon GMT, so a few hours either way stays on the same day.
    private let now = Date(timeIntervalSince1970: 1_800_000_000 + 4 * 3_600)

    private func day(_ offset: Int, hour: Int = 9) -> Date {
        let start = calendar.startOfDay(for: now)
        return calendar.date(byAdding: DateComponents(day: offset, hour: hour), to: start) ?? start
    }

    @Test func todayIncludesOverdueCards() {
        let forecast = ReviewForecast(dueDates: [day(-3), day(0), day(0, hour: 20)], now: now, calendar: calendar)
        #expect(forecast.days.first?.count == 3)
    }

    @Test func countsEachDayAndStopsAfterAWeek() {
        let forecast = ReviewForecast(dueDates: [day(1), day(1), day(6), day(7)], now: now, calendar: calendar)
        #expect(forecast.days.map(\.count) == [0, 2, 0, 0, 0, 0, 1])
        #expect(forecast.total == 3, "a card due in a week falls outside it")
        #expect(forecast.peak == 2)
    }

    @Test func emptyWeekStillScalesBars() {
        let forecast = ReviewForecast(dueDates: [], now: now, calendar: calendar)
        #expect(forecast.days.count == 7)
        #expect(forecast.total == 0)
        #expect(forecast.peak == 1, "bars divide by the peak, so it never reaches zero")
    }

    @Test func daysStartAtMidnight() {
        let forecast = ReviewForecast(dueDates: [], now: now, calendar: calendar)
        #expect(forecast.days.first?.date == calendar.startOfDay(for: now))
        #expect(forecast.days.last?.date == day(6, hour: 0))
    }
}

@MainActor
@Suite struct ReviewSessionModelTests {
    let container: ModelContainer
    let context: ModelContext
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    init() throws {
        container = try ModelContainer(
            for: Schema(AppSchema.models),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        context = container.mainContext
    }

    private func card(dueIn seconds: TimeInterval) -> ReviewCard {
        let card = ReviewCard(front: "Q", back: "A", schedule: .initial(now.addingTimeInterval(seconds)), now: now)
        context.insert(card)
        return card
    }

    @Test func onlyDueCardsAreShown() {
        let session = ReviewSessionModel(now: now)
        let due = card(dueIn: -60)
        let later = card(dueIn: 3_600)
        #expect(session.due([due, later]).map(\.id) == [due.id])
    }

    @Test func gradingRecordsTheReviewAndMovesOn() throws {
        let session = ReviewSessionModel(now: now)
        let card = card(dueIn: 0)
        session.reveal()

        session.grade(card, .good, in: context, now: now)

        #expect(!session.isRevealed, "the next card starts hidden")
        #expect(session.reviewedCount == 1)
        #expect(session.grades == [.good: 1])
        #expect(card.lastReviewedAt == now)
        #expect(session.due([card]).isEmpty)
        let logs = try context.fetch(FetchDescriptor<ReviewLog>())
        #expect(logs.map(\.cardID) == [card.id])
    }

    @Test func aLapseComesBackAfterTheRelearnDelay() {
        let session = ReviewSessionModel(now: now)
        let card = card(dueIn: 0)
        session.grade(card, .again, in: context, now: now)
        #expect(session.due([card]).isEmpty)

        session.refresh(now: now.addingTimeInterval(CardSchedule.relearnDelay))
        #expect(session.due([card]).map(\.id) == [card.id])
    }

    @Test func talliesEachGrade() {
        let session = ReviewSessionModel(now: now)
        for grade in [ReviewGrade.again, .good, .good, .easy] {
            session.grade(card(dueIn: 0), grade, in: context, now: now)
        }
        #expect(session.grades == [.again: 1, .good: 2, .easy: 1])
        #expect(session.reviewedCount == 4)
    }
}
