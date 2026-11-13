import SwiftData
import SwiftUI

struct LibraryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Conversation.updatedAt, order: .reverse) private var conversations: [Conversation]
    @Namespace private var zoom

    var body: some View {
        NavigationStack {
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
        }
    }
}
