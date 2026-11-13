import SwiftUI

/// Today's progress toward the goal, filling clockwise around `label`.
struct GoalRing<Label: View>: View {
    let share: Double
    var lineWidth: CGFloat = 4
    @ViewBuilder var label: Label

    var body: some View {
        ZStack {
            Circle().stroke(.orange.opacity(0.2), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: share)
                .stroke(.orange, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(Theme.Motion.standard, value: share)
            label
        }
    }
}
