import SwiftData
import SwiftUI

/// The lessons, most recent first, grouped by how long ago they were open.
struct WatchLessonsView: View {
    @Query(Self.lessons) private var conversations: [Conversation]

    /// More than this is easier to find on iPhone.
    private static var lessons: FetchDescriptor<Conversation> {
        var descriptor = FetchDescriptor<Conversation>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        descriptor.fetchLimit = 60
        return descriptor
    }

    var body: some View {
        List {
            ForEach(LessonAge.groups(conversations), id: \.age) { group in
                Section(group.age.title) {
                    ForEach(group.conversations) { conversation in
                        NavigationLink(value: WatchRoute.lesson(conversation)) {
                            WatchLessonRow(conversation: conversation)
                        }
                    }
                }
            }
        }
        .navigationTitle("Lessons")
        .overlay {
            if conversations.isEmpty {
                ContentUnavailableView {
                    Label("No lessons yet", systemImage: "books.vertical")
                } description: {
                    Text("Ask a question to start one.")
                }
            }
        }
    }
}

#if DEBUG
#Preview {
    NavigationStack { WatchLessonsView() }
        .modelContainer(WatchSampleData.container())
}
#endif
