import SwiftUI

/// The streak at a glance for Home's toolbar, with today's goal as a ring
/// around the flame.
struct StreakChip: View {
    let action: () -> Void
    @AppStorage(DailyGoal.storageKey) private var goal = DailyGoal.initial

    var body: some View {
        StudyQuery { snapshot in
            Button(action: action) {
                HStack(spacing: 6) {
                    GoalRing(share: min(Double(snapshot.todayActions) / Double(goal.actions), 1), lineWidth: 2.5) {
                        Image(systemName: snapshot.streakDays > 0 ? "flame.fill" : "flame")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(snapshot.streakDays > 0 ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                    }
                    .frame(width: 26, height: 26)
                    Text(snapshot.streakDays, format: .number)
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .contentTransition(.numericText())
                }
                .padding(.horizontal, 4)
            }
            .accessibilityLabel("Streak: ^[\(snapshot.streakDays) day](inflect: true)")
            .accessibilityValue("Today: \(snapshot.todayActions) of \(goal.actions)")
            .accessibilityHint("Shows your progress")
        }
    }
}
