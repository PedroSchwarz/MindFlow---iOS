import SwiftUI

/// A path as a card: its topic and title, what it's about, a track with
/// a segment per step, and the step to take next.
struct PathCard: View {
    let path: LearningPath
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var tint: Color { path.topic?.color ?? .accentColor }

    var body: some View {
        let steps = path.orderedSteps
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: path.topic?.symbol ?? "map")
                    .font(.title3)
                    .foregroundStyle(tint)
                    .frame(width: 44 * dynamicTypeSize.iconScale, height: 44 * dynamicTypeSize.iconScale)
                    .background(tint.opacity(0.15), in: .rect(cornerRadius: Theme.Radius.small))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(path.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                    Group {
                        if let topic = path.topic {
                            Text("\(Text(topic.name)) · \(Text(path.level.shortLabel))")
                        } else {
                            Text(path.level.shortLabel)
                        }
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .padding(.top, 4)
                    .accessibilityHidden(true)
            }

            if !path.summary.isEmpty {
                Text(path.summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 10) {
                StepTrack(path: path)

                HStack(spacing: 8) {
                    if path.isComplete {
                        Label("Complete", systemImage: "flag.checkered")
                            .foregroundStyle(.green)
                    } else if let next = path.currentStep {
                        Label {
                            Text("Up next: \(next.title)")
                                .foregroundStyle(.primary)
                        } icon: {
                            Image(systemName: "play.circle.fill")
                                .foregroundStyle(tint)
                        }
                    }
                    Spacer(minLength: 8)
                    Text("\(path.passedCount) of \(steps.count)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .font(.footnote.weight(.medium))
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.surface, in: .rect(cornerRadius: Theme.Radius.large))
        .contentShape(.rect(cornerRadius: Theme.Radius.large))
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text("\(path.passedCount) of \(steps.count) steps passed"))
    }

}
