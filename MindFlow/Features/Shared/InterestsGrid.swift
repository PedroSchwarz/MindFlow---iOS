import SwiftUI

/// Every topic as a card to pick or unpick, the learner's own included,
/// and a card to make a new one. Meant for a grouped background.
struct InterestsGrid: View {
    @Binding var selection: Set<String>

    @Environment(ProfileStore.self) private var profile
    @State private var editing: TopicEditor.Target?

    private let columns = [GridItem(.adaptive(minimum: 140), spacing: 12)]

    var body: some View {
        // Read through the profile, so a new or edited topic shows at once.
        let custom = profile.customTopics.map(\.topic)
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(Topic.builtIns + custom) { topic in
                TopicCard(topic: topic, isSelected: selection.contains(topic.id)) {
                    withAnimation(.snappy) {
                        if selection.contains(topic.id) {
                            selection.remove(topic.id)
                        } else {
                            selection.insert(topic.id)
                        }
                    }
                }
                .contextMenu {
                    if topic.isCustom {
                        Button("Edit", systemImage: "pencil") { editing = .edit(topic.id) }
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            withAnimation {
                                selection.remove(topic.id)
                                profile.deleteTopic(topic.id)
                            }
                        }
                    }
                }
            }
            NewTopicCard { editing = .new }
        }
        .sensoryFeedback(.selection, trigger: selection)
        .sheet(item: $editing) { target in
            TopicEditor(target: target) { topic in
                // A new topic is picked right away.
                selection.insert(topic.id)
            }
        }
    }
}

#Preview {
    @Previewable @State var selection: Set<String> = ["music", "food"]
    ScrollView {
        InterestsGrid(selection: $selection).padding()
    }
    .background(.canvas)
    .environment(ProfileStore(defaults: UserDefaults(suiteName: "preview")!, cloud: nil))
    .environment(AIRouter(cloudAvailable: { false }))
}
