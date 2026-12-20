import SwiftUI

/// A segment per step: filled once passed, lighter for the next, grey
/// while locked; all green when the path is complete.
struct StepTrack: View {
    let path: LearningPath
    var height: CGFloat = 6
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    private var tint: Color { path.topic?.color ?? .accentColor }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(path.orderedSteps) { step in
                let status = path.status(of: step)
                // Locked steps are hollow when color alone shouldn't tell them apart.
                let isHollow = differentiateWithoutColor && status == .locked
                Capsule()
                    .fill(isHollow ? AnyShapeStyle(.clear) : style(status))
                    .overlay {
                        if isHollow {
                            Capsule().strokeBorder(.secondary, lineWidth: 1)
                        }
                    }
                    .frame(height: height)
            }
        }
        .animation(Theme.Motion.standard, value: path.passedCount)
        .accessibilityHidden(true)
    }

    private func style(_ status: PathStep.Status) -> AnyShapeStyle {
        switch status {
        case .passed: AnyShapeStyle(path.isComplete ? Color.green : tint)
        case .available: AnyShapeStyle(tint.opacity(0.35))
        case .locked: AnyShapeStyle(.fill.tertiary)
        }
    }
}
