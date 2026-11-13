import Foundation

/// Streaks and daily activity from when things were learned.
nonisolated enum StudyStats {
    /// Local calendar days in a row with activity, ending today. A streak
    /// that ended yesterday still counts: today can keep it going.
    static func streakDays(_ activity: [Date], now: Date, calendar: Calendar = .current) -> Int {
        let days = Set(activity.map { calendar.startOfDay(for: $0) })
        var current = calendar.startOfDay(for: now)
        if !days.contains(current) {
            current = calendar.date(byAdding: .day, value: -1, to: current)!
        }
        var streak = 0
        while days.contains(current) {
            streak += 1
            current = calendar.date(byAdding: .day, value: -1, to: current)!
        }
        return streak
    }

    /// How many actions fell on each of the `days` local calendar days
    /// ending today, oldest first.
    static func actionsPerDay(_ activity: [Date], now: Date, days: Int = 7, calendar: Calendar = .current) -> [Int] {
        let today = calendar.startOfDay(for: now)
        var counts = Array(repeating: 0, count: days)
        for date in activity {
            let day = calendar.startOfDay(for: date)
            guard let offset = calendar.dateComponents([.day], from: day, to: today).day,
                  (0..<days).contains(offset)
            else { continue }
            counts[days - 1 - offset] += 1
        }
        return counts
    }
}
