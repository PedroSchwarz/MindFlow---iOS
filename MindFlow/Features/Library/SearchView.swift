import SwiftData
import SwiftUI

struct SearchView: View {
    @Query(sort: \Conversation.updatedAt, order: .reverse) private var conversations: [Conversation]
    @State private var query = ""
    @Namespace private var zoom
    @State private var route: [Conversation] = []

    private var results: [Conversation] {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return conversations }
        return conversations.filter { conversation in
            conversation.title.localizedStandardContains(query)
                || conversation.orderedMessages.contains { $0.text.localizedStandardContains(query) }
        }
    }

    var body: some View {
        NavigationStack(path: $route) {
            Group {
                if results.isEmpty {
                    if query.isEmpty {
                        ContentUnavailableView(
                            "Search your lessons",
                            systemImage: "magnifyingglass",
                            description: Text("Find any question, lesson or answer.")
                        )
                    } else {
                        ContentUnavailableView.search
                    }
                } else {
                    ConversationList(conversations: results, zoom: zoom, selectedTopicID: .constant(nil))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .cardBackground()
            .navigationTitle("Search")
            .tabBarShownAtRoot(route.isEmpty)
            .navigationDestination(for: Conversation.self) { conversation in
                LessonView(conversation: conversation)
                    .navigationTransition(.zoom(sourceID: conversation.id, in: zoom))
            }
        }
        .searchable(text: $query, prompt: "Lessons and answers")
    }
}
