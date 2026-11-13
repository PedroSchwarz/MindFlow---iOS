import SwiftData
import SwiftUI

/// Lessons as cards, grouped by when they were last open; swipe to delete.
struct ConversationList: View {
    @Environment(\.modelContext) private var modelContext
    let conversations: [Conversation]
    let zoom: Namespace.ID

    var body: some View {
        List {
            ForEach(LessonAge.groups(conversations), id: \.age) { group in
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
