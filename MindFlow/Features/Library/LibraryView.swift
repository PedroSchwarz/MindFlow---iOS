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
            .navigationTitle("Library")
            .navigationDestination(for: Conversation.self) { conversation in
                LessonView(conversation: conversation)
                    .navigationTransition(.zoom(sourceID: conversation.id, in: zoom))
            }
        }
    }
}

struct SearchView: View {
    @Query(sort: \Conversation.updatedAt, order: .reverse) private var conversations: [Conversation]
    @State private var query = ""
    @Namespace private var zoom

    private var results: [Conversation] {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return conversations }
        return conversations.filter { conversation in
            conversation.title.localizedStandardContains(query)
                || conversation.orderedMessages.contains { $0.text.localizedStandardContains(query) }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if results.isEmpty {
                    if query.isEmpty {
                        ContentUnavailableView(
                            "Search your lessons",
                            systemImage: "magnifyingglass",
                            description: Text("Find any question, lesson or answer.")
                        )
                    } else {
                        ContentUnavailableView.search(text: query)
                    }
                } else {
                    ConversationList(conversations: results, zoom: zoom)
                }
            }
            .navigationTitle("Search")
            .navigationDestination(for: Conversation.self) { conversation in
                LessonView(conversation: conversation)
                    .navigationTransition(.zoom(sourceID: conversation.id, in: zoom))
            }
        }
        .searchable(text: $query, prompt: "Lessons and answers")
    }
}

private struct ConversationList: View {
    @Environment(\.modelContext) private var modelContext
    let conversations: [Conversation]
    let zoom: Namespace.ID

    var body: some View {
        List {
            ForEach(conversations) { conversation in
                NavigationLink(value: conversation) {
                    ConversationRow(conversation: conversation)
                }
                .matchedTransitionSource(id: conversation.id, in: zoom)
                .swipeActions {
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        withAnimation { modelContext.delete(conversation) }
                    }
                }
            }
        }
        .readableWidth()
    }
}
