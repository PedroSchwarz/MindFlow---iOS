import Foundation
import UserNotifications

/// One reminder to schedule: when it fires and how many cards it announces.
nonisolated struct ReviewReminder: Equatable, Sendable {
    let date: Date
    let dueCount: Int

    /// The reminders for the `days` calendar days starting today, at `hour`:
    /// `minute` local time. A day gets one only when cards are due by then,
    /// and it counts all of them, so an ignored reminder comes back the next
    /// day with the cards still waiting. Times already past are skipped.
    static func plan(
        dueDates: [Date],
        now: Date,
        hour: Int,
        minute: Int,
        days: Int = 7,
        calendar: Calendar = .current
    ) -> [ReviewReminder] {
        let today = calendar.startOfDay(for: now)
        return (0..<days).compactMap { offset in
            // Calendar days, not 24-hour spans, so DST changes keep the time.
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day),
                  date > now
            else { return nil }
            let count = dueDates.count { $0 <= date }
            return count > 0 ? ReviewReminder(date: date, dueCount: count) : nil
        }
    }
}
