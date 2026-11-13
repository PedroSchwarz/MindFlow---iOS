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
                        ContentUnavailableView.search
                    }
                } else {
                    ConversationList(conversations: results, zoom: zoom)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .cardBackground()
            .navigationTitle("Search")
            .navigationDestination(for: Conversation.self) { conversation in
                LessonView(conversation: conversation)
                    .navigationTransition(.zoom(sourceID: conversation.id, in: zoom))
            }
        }
        .searchable(text: $query, prompt: "Lessons and answers")
    }
}

/// Lessons as cards, grouped by when they were last open; swipe to delete.
private struct ConversationList: View {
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

/// A lesson's card that opens it, without the list's own disclosure
/// chevron beside the card's.
struct ConversationLink: View {
    let conversation: Conversation
    let zoom: Namespace.ID

    var body: some View {
        ZStack {
            NavigationLink(value: conversation) { EmptyView() }
                .opacity(0)
            ConversationCard(conversation: conversation)
        }
        .matchedTransitionSource(id: conversation.id, in: zoom)
    }
}

/// How long ago a lesson was last open, for grouping the library.
enum LessonAge: CaseIterable {
    case today, yesterday, thisWeek, earlier

    var title: LocalizedStringKey {
        switch self {
        case .today: "Today"
        case .yesterday: "Yesterday"
        case .thisWeek: "Previous 7 days"
        case .earlier: "Earlier"
        }
    }

    static func of(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> LessonAge {
        if calendar.isDate(date, inSameDayAs: now) { return .today }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return .yesterday
        }
        if let weekAgo = calendar.date(byAdding: .day, value: -7, to: calendar.startOfDay(for: now)), date >= weekAgo {
            return .thisWeek
        }
        return .earlier
    }

    /// The lessons in each age that has any, newest age first; order
    /// within a group is kept.
    static func groups(_ conversations: [Conversation], now: Date = .now) -> [(age: LessonAge, conversations: [Conversation])] {
        let byAge = Dictionary(grouping: conversations) { of($0.updatedAt, now: now) }
        return allCases.compactMap { age in byAge[age].map { (age, $0) } }
    }
}
