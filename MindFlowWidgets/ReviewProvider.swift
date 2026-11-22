import WidgetKit

/// One entry now and one each time another card comes due over the next
/// day, so the count goes up without the app running.
struct ReviewProvider: TimelineProvider {
    /// The widget's budget allows a few dozen updates a day.
    private static let maxEntries = 24

    func placeholder(in context: Context) -> ReviewEntry {
        .sample
    }

    func getSnapshot(in context: Context, completion: @escaping (ReviewEntry) -> Void) {
        let dates = SharedReviews.dueDates()
        completion(context.isPreview && dates.isEmpty ? .sample : ReviewEntry(date: .now, dueDates: dates))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ReviewEntry>) -> Void) {
        let dates = SharedReviews.dueDates()
        let now = Date.now
        let horizon = now.addingTimeInterval(24 * 3600)
        let upcoming = Array(Set(dates.filter { $0 > now && $0 <= horizon })).sorted().prefix(Self.maxEntries - 1)
        let entries = [ReviewEntry(date: now, dueDates: dates)]
            + upcoming.map { ReviewEntry(date: $0, dueDates: dates) }
        // The app reloads the widget whenever the cards change; past the
        // last entry, plan again for the cards due later.
        let later = dates.contains { $0 > (upcoming.last ?? now) }
        completion(Timeline(entries: entries, policy: later ? .after(upcoming.last ?? horizon) : .never))
    }
}
