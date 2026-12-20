import SwiftData
import SwiftUI

/// A path's steps in order. A step with a lesson opens it; new steps are
/// started on iPhone, where their quiz is.
struct WatchPathView: View {
    let path: LearningPath

    var body: some View {
        List {
            // In the list, not the bar: a long title is clipped up there.
            VStack(alignment: .leading, spacing: 4) {
                Text(path.title)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                if !path.summary.isEmpty {
                    Text(path.summary)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .listRowBackground(Color.clear)

            Section {
                ForEach(Array(path.orderedSteps.enumerated()), id: \.element.id) { index, step in
                    let status = path.status(of: step)
                    if let lesson = step.conversation {
                        NavigationLink(value: WatchRoute.lesson(lesson)) {
                            row(step, number: index + 1, status: status)
                        }
                    } else {
                        row(step, number: index + 1, status: status)
                    }
                }
            } footer: {
                if !path.isComplete {
                    Text("Start the next lesson and take its quiz on iPhone.")
                }
            }
        }
        .navigationTitle("Path")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ step: PathStep, number: Int, status: PathStep.Status) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol(for: status))
                .foregroundStyle(status == .passed ? AnyShapeStyle(.green) : AnyShapeStyle(.secondary))
                // The same column for every status, so titles line up.
                .frame(width: 20)
                .accessibilityLabel(label(for: status))
            VStack(alignment: .leading, spacing: 2) {
                Text("Step \(number)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(step.title)
                    .font(.body.weight(.medium))
                if let best = step.bestScore {
                    Text("Best quiz: \(best.formatted(.percent.precision(.fractionLength(0))))")
                        .font(.caption2)
                        .foregroundStyle(status == .passed ? .green : .orange)
                }
            }
        }
        .opacity(status == .locked ? 0.6 : 1)
        .accessibilityElement(children: .combine)
    }

    private func symbol(for status: PathStep.Status) -> String {
        switch status {
        case .passed: "checkmark.circle.fill"
        case .available: "circle"
        case .locked: "lock.fill"
        }
    }

    private func label(for status: PathStep.Status) -> LocalizedStringKey {
        switch status {
        case .passed: "Passed"
        case .available: "Up next"
        case .locked: "Locked"
        }
    }
}

#if DEBUG
#Preview {
    let container = WatchSampleData.container()
    let path = try? container.mainContext.fetch(FetchDescriptor<LearningPath>()).first
    return NavigationStack {
        if let path { WatchPathView(path: path) }
    }
    .modelContainer(container)
}
#endif
