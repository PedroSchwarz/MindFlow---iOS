import SwiftUI

struct StreakGoalCard: View {
    let snapshot: StudySnapshot
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage(DailyGoal.storageKey) private var goal = DailyGoal.initial

    private var share: Double { min(Double(snapshot.todayActions) / Double(goal.actions), 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            AdaptiveStack(spacing: 16) {
                Image(systemName: snapshot.streakDays > 0 ? "flame.fill" : "flame")
                    .font(.largeTitle)
                    .imageScale(.large)
                    .foregroundStyle(snapshot.streakDays > 0 ? AnyShapeStyle(.orange.gradient) : AnyShapeStyle(.secondary))
                    .symbolEffect(.bounce, options: .nonRepeating, value: snapshot.streakDays)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Group {
                        if snapshot.streakDays > 0 {
                            Text("^[\(snapshot.streakDays) day](inflect: true) in a row")
                        } else {
                            Text("Start a streak today")
                        }
                    }
                    .font(.title2.bold())
                    Text(snapshot.todayActions >= goal.actions
                         ? "Today's goal reached."
                         : "^[\(goal.actions - snapshot.todayActions) more action](inflect: true) for today's goal.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                GoalRing(share: share, lineWidth: 6) {
                    Text("\(min(snapshot.todayActions, goal.actions))/\(goal.actions)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                }
                .frame(width: 58 * dynamicTypeSize.iconScale, height: 58 * dynamicTypeSize.iconScale)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Today: \(snapshot.todayActions) of \(goal.actions)")
            }

            WeekDots(actions: snapshot.weekActions, goal: goal.actions)

            AdaptiveStack {
                Text("Questions, quizzes and card reviews count toward your goal.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 12)
                Menu {
                    Picker("Daily goal", selection: $goal) {
                        ForEach(DailyGoal.allCases) { goal in
                            Label {
                                Text("\(Text(goal.title)): ^[\(goal.actions) action](inflect: true) a day")
                            } icon: {
                                Image(systemName: goal.symbol)
                            }
                            .tag(goal)
                        }
                    }
                } label: {
                    Text("Goal: \(Text(goal.title))")
                        .font(.footnote.weight(.semibold))
                }
            }
        }
        .card(padding: 20)
    }
}
