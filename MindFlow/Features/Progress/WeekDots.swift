import SwiftUI

/// The last 7 days: filled when the goal was met, outlined with activity.
struct WeekDots: View {
    let actions: [Int]
    let goal: Int
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.colorSchemeContrast) private var contrast

    /// Around a day with no activity; stronger with Increase Contrast.
    private var idleRing: AnyShapeStyle {
        contrast == .increased ? AnyShapeStyle(.secondary) : AnyShapeStyle(.separator)
    }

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
                            .strokeBorder(count > 0 || isToday ? AnyShapeStyle(.orange) : idleRing, lineWidth: 2)
                        if met {
                            Image(systemName: "checkmark")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                        } else if count > 0, differentiateWithoutColor {
                            // Activity short of the goal, told apart by more than the ring's color.
                            Circle()
                                .fill(.orange)
                                .frame(width: 8, height: 8)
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
