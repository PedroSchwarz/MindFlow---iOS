import SwiftUI

/// How long ago a lesson was last open, for grouping the library.
enum LessonAge: CaseIterable {
    case today, yesterday, thisWeek, earlier

    var title: LocalizedStringKey {
        switch self {
        case .today: "Today"
        case .yesterday: "Yesterday"
        case .thisWeek: "Previous 7 days"
        case .earlier: "Earlier"
        }
    }

    static func of(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> LessonAge {
        if calendar.isDate(date, inSameDayAs: now) { return .today }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return .yesterday
        }
        if let weekAgo = calendar.date(byAdding: .day, value: -7, to: calendar.startOfDay(for: now)), date >= weekAgo {
            return .thisWeek
        }
        return .earlier
    }

    /// The lessons in each age that has any, newest age first; order
    /// within a group is kept.
    static func groups(_ conversations: [Conversation], now: Date = .now) -> [(age: LessonAge, conversations: [Conversation])] {
        let byAge = Dictionary(grouping: conversations) { of($0.updatedAt, now: now) }
        return allCases.compactMap { age in byAge[age].map { (age, $0) } }
    }
}
