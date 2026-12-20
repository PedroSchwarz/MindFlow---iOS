import SwiftData
import SwiftUI

/// The learning paths with how far along each is.
struct WatchPathsView: View {
    @Query(sort: \LearningPath.createdAt, order: .reverse) private var paths: [LearningPath]

    var body: some View {
        List(paths) { path in
            NavigationLink(value: WatchRoute.path(path)) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(path.title)
                        .font(.body.weight(.medium))
                        .lineLimit(2)
                    ProgressView(value: path.progress)
                        .tint(path.isComplete ? .green : (path.topic?.color ?? .accentColor))
                        .accessibilityHidden(true)
                    Text("\(path.passedCount) of \(path.steps?.count ?? 0) steps")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
            }
        }
        .navigationTitle("Paths")
        .overlay {
            if paths.isEmpty {
                ContentUnavailableView {
                    Label("No paths yet", systemImage: "map")
                } description: {
                    Text("Create a learning path on iPhone and follow it here.")
                }
            }
        }
    }
}

#if DEBUG
#Preview {
    NavigationStack { WatchPathsView() }
        .modelContainer(WatchSampleData.container())
}
#endif
