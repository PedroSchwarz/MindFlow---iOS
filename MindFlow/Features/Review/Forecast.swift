import SwiftUI

/// How many cards come due on each of the next seven days.
struct Forecast: View {
    let cards: [ReviewCard]
    let now: Date

    var body: some View {
        let forecast = ReviewForecast(dueDates: cards.map(\.dueAt), now: now)
        let days = forecast.days
        let peak = forecast.peak
        VStack(alignment: .leading, spacing: 14) {
            Text(forecast.total > 0
                 ? "^[\(forecast.total) card](inflect: true) this week"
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
                            .frame(height: day.count > 0 ? max(10, 72 * Double(day.count) / Double(peak)) : 6)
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
