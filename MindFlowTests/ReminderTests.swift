import Foundation
import Testing
import UserNotifications
@testable import MindFlow

@Suite struct ReviewReminderPlanTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return calendar
    }()

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    private func plan(_ due: [Date], now: Date) -> [ReviewReminder] {
        ReviewReminder.plan(dueDates: due, now: now, hour: 19, minute: 0, calendar: calendar)
    }

    @Test func nothingDueNoReminders() {
        #expect(plan([], now: date(12, 9)).isEmpty)
    }

    @Test func remindsTodayForCardsDueByThen() {
        let reminders = plan([date(12, 8), date(12, 18)], now: date(12, 9))
        #expect(reminders.first == ReviewReminder(date: date(12, 19), dueCount: 2))
    }

    @Test func skipsTodayOnceItsTimeHasPassed() {
        let reminders = plan([date(12, 8)], now: date(12, 20))
        #expect(reminders.first?.date == date(13, 19))
    }

    @Test func ignoredCardsAreCountedAgainTheNextDay() {
        let reminders = plan([date(12, 8), date(14, 10)], now: date(12, 9))
        #expect(reminders.map(\.dueCount) == [1, 1, 2, 2, 2, 2, 2])
        #expect(reminders.count == 7)
    }

    @Test func daysBeforeTheFirstDueCardGetNone() {
        let reminders = plan([date(15, 12)], now: date(12, 9))
        #expect(reminders.first?.date == date(15, 19))
        #expect(reminders.count == 4, "Nov 15 to 18")
    }
}

@MainActor
@Suite struct ReviewRemindersSettingsTests {
    private func reminders() -> (ReviewReminders, UserDefaults) {
        let defaults = UserDefaults(suiteName: "ReminderTests-\(UUID().uuidString)")!
        return (ReviewReminders(defaults: defaults, center: nil), defaults)
    }

    @Test func offOnFirstLaunchAtSevenPM() {
        let (reminders, _) = reminders()
        #expect(!reminders.isEnabled)
        #expect(reminders.time == 19 * 60)
        #expect(reminders.shouldOffer)
    }

    @Test func offeredOnlyOnce() {
        let (reminders, defaults) = reminders()
        reminders.markOffered()
        #expect(!reminders.shouldOffer)
        #expect(!ReviewReminders(defaults: defaults, center: nil).shouldOffer)
    }

    @Test func savesTheSettings() async {
        let (reminders, defaults) = reminders()
        await reminders.setEnabled(true)
        await reminders.setTime(Calendar.current.date(bySettingHour: 8, minute: 30, second: 0, of: .now)!)
        let reopened = ReviewReminders(defaults: defaults, center: nil)
        #expect(reopened.isEnabled)
        #expect(reopened.time == 8 * 60 + 30)
        #expect(!reopened.shouldOffer)
    }
}

/// Stands in for the notification center, which drops requests without
/// permission.
final class FakeNotificationCenter: NotificationScheduling {
    var granted = true
    var requests: [UNNotificationRequest] = []

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool { granted }
    func authorizationStatus() async -> UNAuthorizationStatus { granted ? .authorized : .denied }
    func pendingIdentifiers() async -> [String] { requests.map(\.identifier) }
    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        requests.removeAll { identifiers.contains($0.identifier) }
    }
    func add(_ request: UNNotificationRequest) async throws { requests.append(request) }
}

@MainActor
@Suite struct ReviewRemindersSchedulingTests {
    let center = FakeNotificationCenter()
    let reminders: ReviewReminders

    init() {
        reminders = ReviewReminders(
            defaults: UserDefaults(suiteName: "ReminderTests-\(UUID().uuidString)")!,
            center: center
        )
    }

    @Test func schedulesADailyReminderWhileCardsAreDue() async throws {
        await reminders.setEnabled(true)
        await reminders.update(dueDates: [.now.addingTimeInterval(-60)])
        #expect((6...7).contains(center.requests.count), "one a day for the coming week")
        let first = try #require(center.requests.first)
        #expect(first.content.title == "Time to review")
        #expect(first.content.body.hasPrefix("1 card ready"))
        let trigger = try #require(first.trigger as? UNCalendarNotificationTrigger)
        #expect(trigger.dateComponents.hour == 19)
        #expect(trigger.dateComponents.minute == 0)
        #expect(!trigger.repeats)
    }

    @Test func reviewedCardsTakeTheirRemindersWithThem() async {
        await reminders.setEnabled(true)
        await reminders.update(dueDates: [.now.addingTimeInterval(-60)])
        await reminders.update(dueDates: [])
        #expect(center.requests.isEmpty)
    }

    @Test func leavesOtherNotificationsAlone() async throws {
        try await center.add(UNNotificationRequest(identifier: "other", content: UNNotificationContent(), trigger: nil))
        await reminders.setEnabled(true)
        await reminders.update(dueDates: [.now])
        await reminders.setEnabled(false)
        #expect(center.requests.map(\.identifier) == ["other"])
    }

    @Test func deniedPermissionKeepsThemOff() async {
        center.granted = false
        await reminders.setEnabled(true)
        #expect(!reminders.isEnabled)
        #expect(reminders.isDenied)
        await reminders.update(dueDates: [.now])
        #expect(center.requests.isEmpty)
    }

    @Test func movingTheTimeMovesTheReminders() async throws {
        await reminders.setEnabled(true)
        await reminders.update(dueDates: [.now.addingTimeInterval(-60)])
        await reminders.setTime(Calendar.current.date(bySettingHour: 23, minute: 45, second: 0, of: .now)!)
        let trigger = try #require(center.requests.first?.trigger as? UNCalendarNotificationTrigger)
        #expect(trigger.dateComponents.hour == 23)
        #expect(trigger.dateComponents.minute == 45)
    }
}
