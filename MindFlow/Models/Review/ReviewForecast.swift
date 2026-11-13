import Foundation

/// How many cards come due on each of the next few days. Today also
/// counts overdue cards, since they're waiting now.
nonisolated struct ReviewForecast: Equatable, Sendable {
    struct Day: Identifiable, Equatable, Sendable {
        /// The start of the day.
        let date: Date
        let count: Int
        var id: Date { date }
    }

    let days: [Day]

    init(dueDates: [Date], now: Date, dayCount: Int = 7, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        days = (0..<dayCount).compactMap { offset in
            guard let start = calendar.date(byAdding: .day, value: offset, to: today),
                  let end = calendar.date(byAdding: .day, value: 1, to: start)
            else { return nil }
            let count = dueDates.count { $0 < end && (offset == 0 || $0 >= start) }
            return Day(date: start, count: count)
        }
    }

    var total: Int { days.reduce(0) { $0 + $1.count } }

    /// The busiest day's count, at least 1, to scale bars against.
    var peak: Int { max(days.map(\.count).max() ?? 0, 1) }
}
