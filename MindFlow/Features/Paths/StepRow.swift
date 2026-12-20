import SwiftUI

/// One step on the path's timeline: its marker, a line to the next, and
/// what it teaches.
struct StepRow: View {
    let step: PathStep
    let number: Int
    let status: PathStep.Status
    let isCurrent: Bool
    let isLast: Bool
    let onOpen: () -> Void
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(spacing: 0) {
                marker
                if !isLast {
                    Rectangle()
                        .fill(status == .passed ? AnyShapeStyle(.green.opacity(0.5)) : AnyShapeStyle(.separator))
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                }
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                Text("Step \(number)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityValue(accessibilityStatus)
                Text(step.title)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                if !step.objective.isEmpty {
                    Text(step.objective)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let best = step.bestScore {
                    Text("Best quiz: \(best.formatted(.percent.precision(.fractionLength(0))))")
                        .font(.caption)
                        .foregroundStyle(status == .passed ? .green : .orange)
                }
                if isCurrent {
                    Button(action: onOpen) {
                        Text(step.conversation == nil ? "Start lesson" : "Continue lesson")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 6)
                    }
                    .buttonStyle(.glassProminent)
                    .padding(.top, 6)
                } else if status == .passed {
                    Button("Open lesson", systemImage: "book", action: onOpen)
                        .font(.subheadline)
                        .buttonStyle(.borderless)
                        .padding(.top, 2)
                }
            }
            .card(padding: 16, cornerRadius: Theme.Radius.medium)
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.medium)
                    .strokeBorder(.tint, lineWidth: isCurrent ? 2 : 0)
            }
            .padding(.bottom, isLast ? 0 : 12)
        }
        .opacity(status == .locked ? (contrast == .increased ? 0.8 : 0.55) : 1)
        .accessibilityElement(children: .contain)
        .accessibilityValue(accessibilityStatus)
    }

    private var marker: some View {
        ZStack {
            Circle()
                .fill(markerFill)
            switch status {
            case .passed:
                Image(systemName: "checkmark")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.white)
            case .available:
                Text("\(number)")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.white)
            case .locked:
                Image(systemName: "lock.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 32 * dynamicTypeSize.iconScale, height: 32 * dynamicTypeSize.iconScale)
    }

    private var markerFill: AnyShapeStyle {
        switch status {
        case .passed: AnyShapeStyle(.green)
        case .available: AnyShapeStyle(.tint)
        case .locked: AnyShapeStyle(.fill.tertiary)
        }
    }

    private var accessibilityStatus: Text {
        switch status {
        case .passed: Text("Passed")
        case .available: Text("Up next")
        case .locked: Text("Locked")
        }
    }
}
