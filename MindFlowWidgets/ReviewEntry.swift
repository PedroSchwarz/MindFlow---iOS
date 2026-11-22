import WidgetKit

/// How many cards are due at `date`, and when the next one comes due.
struct ReviewEntry: TimelineEntry {
    let date: Date
    let dueCount: Int
    let nextDue: Date?

    init(date: Date, dueDates: [Date]) {
        self.date = date
        dueCount = dueDates.prefix { $0 <= date }.count
        nextDue = dueDates.first { $0 > date }
    }

    init(date: Date, dueCount: Int, nextDue: Date?) {
        self.date = date
        self.dueCount = dueCount
        self.nextDue = nextDue
    }

    static let sample = ReviewEntry(date: .now, dueCount: 6, nextDue: nil)
}
