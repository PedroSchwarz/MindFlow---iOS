import SwiftData
import SwiftUI

struct LibraryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Conversation.updatedAt, order: .reverse) private var conversations: [Conversation]
    @Namespace private var zoom
    @State private var route: [Conversation] = []

    var body: some View {
        NavigationStack(path: $route) {
            Group {
                if conversations.isEmpty {
                    ContentUnavailableView(
                        "No lessons yet",
                        systemImage: "books.vertical",
                        description: Text("Questions you ask and lessons you take show up here.")
                    )
                } else {
                    ConversationList(conversations: conversations, zoom: zoom)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .cardBackground()
            .navigationTitle("Library")
            .navigationDestination(for: Conversation.self) { conversation in
                LessonView(conversation: conversation)
                    .navigationTransition(.zoom(sourceID: conversation.id, in: zoom))
            }
            #if DEBUG
            // Launch with `-OpenFirstLesson YES` to open the newest lesson.
            .onAppear {
                if UserDefaults.standard.bool(forKey: "OpenFirstLesson"), let first = conversations.first {
                    route = [first]
                }
            }
            #endif
        }
    }
}
