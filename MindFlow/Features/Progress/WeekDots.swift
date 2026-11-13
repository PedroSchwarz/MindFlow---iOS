import SwiftUI

/// The last 7 days: filled when the goal was met, outlined with activity.
struct WeekDots: View {
    let actions: [Int]
    let goal: Int

    var body: some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        HStack {
            ForEach(Array(actions.enumerated()), id: \.offset) { index, count in
                let day = calendar.date(byAdding: .day, value: index - (actions.count - 1), to: today)!
                let isToday = index == actions.count - 1
                let met = count >= goal
                VStack(spacing: 8) {
                    Text(day, format: .dateTime.weekday(.narrow))
                        .font(.caption.weight(isToday ? .bold : .regular))
                        .foregroundStyle(isToday ? .primary : .secondary)
                    ZStack {
                        Circle()
                            .fill(met ? AnyShapeStyle(.orange) : AnyShapeStyle(.clear))
                        Circle()
                            .strokeBorder(count > 0 || isToday ? AnyShapeStyle(.orange) : AnyShapeStyle(.separator), lineWidth: 2)
                        if met {
                            Image(systemName: "checkmark")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                        }
                    }
                    .frame(width: 30, height: 30)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(day, format: .dateTime.weekday(.wide)))
                .accessibilityValue(met ? Text("Goal met") : Text("^[\(count) action](inflect: true)"))
            }
        }
    }
}
