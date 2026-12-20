import SwiftData
import SwiftUI

struct LibraryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Conversation.updatedAt, order: .reverse) private var conversations: [Conversation]
    @Namespace private var zoom
    @Environment(ProfileStore.self) private var profile
    @State private var route: [Conversation] = []
    @State private var selectedTopicID: String?

    /// The topics lessons are about: the learner's interests first, in their
    /// order, then the rest by name.
    private var topics: [Topic] {
        let used = Set(conversations.compactMap(\.interestID))
        let interests = profile.interests.filter { used.contains($0.id) }
        let others = used.subtracting(interests.map(\.id))
            .compactMap(Topic.find)
            .sorted { String(localized: $0.name).localizedStandardCompare(String(localized: $1.name)) == .orderedAscending }
        return interests + others
    }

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
                    ConversationList(
                        conversations: conversations,
                        zoom: zoom,
                        topics: topics,
                        selectedTopicID: $selectedTopicID
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .cardBackground()
            .navigationTitle("Library")
            .tabBarShownAtRoot(route.isEmpty)
            // The last lesson on a topic was deleted: show them all again.
            .onChange(of: topics) {
                if let selectedTopicID, !topics.contains(where: { $0.id == selectedTopicID }) {
                    self.selectedTopicID = nil
                }
            }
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
