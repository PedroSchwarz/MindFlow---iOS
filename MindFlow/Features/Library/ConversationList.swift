import SwiftData
import SwiftUI

/// Lessons as cards, grouped by when they were last open and filtered by
/// topic; swipe to delete.
struct ConversationList: View {
    @Environment(\.modelContext) private var modelContext
    let conversations: [Conversation]
    let zoom: Namespace.ID
    /// Topics to filter by; the bar shows when there are at least two.
    var topics: [Topic] = []
    @Binding var selectedTopicID: String?

    private var shown: [Conversation] {
        guard let selectedTopicID else { return conversations }
        return conversations.filter { $0.interestID == selectedTopicID }
    }

    var body: some View {
        List {
            if topics.count > 1 {
                TopicFilterBar(topics: topics, selection: $selectedTopicID)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            ForEach(LessonAge.groups(shown), id: \.age) { group in
                Section {
                    ForEach(group.conversations) { conversation in
                        ConversationLink(conversation: conversation, zoom: zoom)
                            .cardRow()
                            .swipeActions {
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    delete(conversation)
                                }
                            }
                            .contextMenu {
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    delete(conversation)
                                }
                            }
                    }
                } header: {
                    CardListHeader(title: group.age.title)
                }
                .listSectionSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .cardBackground()
        .readableWidth()
    }

    private func delete(_ conversation: Conversation) {
        withAnimation { modelContext.delete(conversation) }
        modelContext.saveChanges()
    }
}
