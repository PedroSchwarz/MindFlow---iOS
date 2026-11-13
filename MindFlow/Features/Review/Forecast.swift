import SwiftUI

/// How many cards come due on each of the next seven days.
struct Forecast: View {
    let cards: [ReviewCard]
    let now: Date

    private struct Day: Identifiable {
        let date: Date
        let count: Int
        var id: Date { date }
    }

    private var days: [Day] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        return (0..<7).compactMap { offset in
            guard let start = calendar.date(byAdding: .day, value: offset, to: today),
                  let end = calendar.date(byAdding: .day, value: 1, to: start) else { return nil }
            let count = cards.count { $0.dueAt < end && (offset == 0 || $0.dueAt >= start) }
            return Day(date: start, count: count)
        }
    }

    var body: some View {
        let days = days
        let peak = max(days.map(\.count).max() ?? 0, 1)
        VStack(alignment: .leading, spacing: 14) {
            Text(days.contains { $0.count > 0 }
                 ? "^[\(days.reduce(0) { $0 + $1.count }) card](inflect: true) this week"
                 : "Nothing due this week")
                .font(.subheadline.weight(.semibold))
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(days.enumerated(), id: \.element.id) { index, day in
                    VStack(spacing: 6) {
                        Text(day.count, format: .number)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(day.count > 0 ? .primary : .tertiary)
                        RoundedRectangle(cornerRadius: 6)
                            .fill(day.count > 0 ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                            .frame(height: day.count > 0 ? max(10, 72 * CGFloat(day.count) / CGFloat(peak)) : 6)
                        (index == 0 ? Text("Today") : Text(day.date, format: .dateTime.weekday(.abbreviated)))
                            .font(.caption)
                            .foregroundStyle(index == 0 ? .primary : .secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(day.date, format: .dateTime.weekday(.wide)))
                    .accessibilityValue(Text("^[\(day.count) card](inflect: true)"))
                }
            }
            .frame(height: 112, alignment: .bottom)
        }
    }
}
