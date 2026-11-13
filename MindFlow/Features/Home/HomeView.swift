import SwiftData
import SwiftUI

struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(ProfileStore.self) private var profile
    @Environment(SubscriptionStore.self) private var subscriptions
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Query(sort: \Conversation.updatedAt, order: .reverse) private var conversations: [Conversation]

    @State private var path: [Conversation] = []
    @State private var draft = ""
    @State private var attachment: Attachment?
    @AppStorage(LessonMode.storageKey) private var mode = LessonMode.student
    @State private var selectedTopicID: String?
    @State private var showsSettings = false
    @State private var showsPaywall = false
    @State private var showsProgress = false
    /// The paywall is offered once, right after onboarding.
    @AppStorage("premiumOffered") private var premiumOffered = false
    @Namespace private var zoom

    /// The topic filter, while it's still one of the learner's interests.
    private var selectedTopic: Topic? {
        profile.interests.first { $0.id == selectedTopicID }
    }

    private var recentConversations: [Conversation] {
        let matching = selectedTopic.map { topic in
            conversations.filter { $0.interestID == topic.id }
        } ?? conversations
        return Array(matching.prefix(5))
    }

    private var starters: [Starter] {
        // A row of three on iPad, two by two on iPhone.
        Topic.starters(for: selectedTopic.map { [$0] } ?? profile.interests, count: sizeClass == .regular ? 6 : 4)
    }

    var body: some View {
        NavigationStack(path: $path) {
            // A list rather than a scroll view, so recent rows get native
            // swipe actions.
            // Plain, so rows span the full width: the topic chips scroll edge
            // to edge, which inset grouped rows (clipped to their section's
            // rounded shape) can't.
            List {
                if profile.interests.count > 1 {
                    TopicFilterBar(topics: profile.interests, selection: $selectedTopicID)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                if !starters.isEmpty {
                    startersGrid
                        .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                if !recentConversations.isEmpty {
                    recent
                }
            }
            .listStyle(.plain)
            .readableWidth(960)
            .scrollContentBackground(.hidden)
            .cardBackground()
            .navigationTitle(profile.displayName.isEmpty ? "MindFlow" : "Hi, \(profile.displayName)")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    StreakChip { showsProgress = true }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Settings", systemImage: "gearshape") { showsSettings = true }
                }
            }
            .sheet(isPresented: $showsProgress) {
                ProgressScreen()
            }
            .safeAreaInset(edge: .bottom) {
                ComposeBar(
                    text: $draft,
                    mode: $mode,
                    attachment: $attachment,
                    placeholder: selectedTopic.map { "Ask about \(String(localized: $0.name))" } ?? "Ask anything"
                ) {
                    start(draft, topic: selectedTopic, file: attachment)
                }
            }
            .navigationDestination(for: Conversation.self) { conversation in
                LessonView(conversation: conversation)
                    .navigationTransition(.zoom(sourceID: conversation.id, in: zoom))
            }
            .navigationDestination(isPresented: $showsSettings) {
                SettingsView()
            }
            .sheet(isPresented: $showsPaywall) {
                PaywallView()
            }
            #if DEBUG
            // Launch with `-ShowSettings YES` to open on Settings, or
            // `-ShowProgress YES` on Progress.
            .onAppear {
                if UserDefaults.standard.bool(forKey: "ShowSettings") { showsSettings = true }
                if UserDefaults.standard.bool(forKey: "ShowProgress") { showsProgress = true }
            }
            #endif
            .task {
                guard !premiumOffered else { return }
                premiumOffered = true
                // Let the move from onboarding to Home finish first.
                try? await Task.sleep(for: .seconds(0.6))
                if !subscriptions.hasPremium { showsPaywall = true }
            }
        }
    }

    /// Each card keeps its place when the topic changes and only its
    /// question crossfades, so nothing slides across the grid.
    private var startersGrid: some View {
        let columns = sizeClass == .regular ? 3 : 2
        // Each starter carries its slot, so a stale row never indexes into
        // a shorter list (as when the interests are reset).
        let slots = starters.enumerated().map { StarterSlot(index: $0.offset, starter: $0.element) }
        let rows = stride(from: 0, to: slots.count, by: columns).map { start in
            Array(slots[start..<min(start + columns, slots.count)])
        }
        return VStack(alignment: .leading, spacing: 12) {
            Text("What do you want to learn?")
                .font(.title2.bold())
            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                ForEach(rows, id: \.first?.index) { row in
                    GridRow {
                        ForEach(row, id: \.index) { slot in
                            let starter = slot.starter
                            Button {
                                start(String(localized: starter.question), topic: starter.topic)
                            } label: {
                                StarterCard(starter: starter)
                            }
                            .buttonStyle(.plain)
                        }
                        // Keeps a short last row's cards the same width.
                        ForEach(row.count..<columns, id: \.self) { _ in
                            Color.clear.gridCellUnsizedAxes(.vertical)
                        }
                    }
                }
            }
        }
    }

    private var recent: some View {
        Section {
            ForEach(recentConversations) { conversation in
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
            Text("Recent")
                .font(.title3.bold())
                .foregroundStyle(Color.primary)
                .textCase(nil)
                .padding(.top, 8)
        }
        .listSectionSeparator(.hidden)
    }

    private func delete(_ conversation: Conversation) {
        withAnimation { modelContext.delete(conversation) }
        modelContext.saveChanges()
    }

    /// Saves the question and opens the lesson, which writes the answer.
    /// A file sent with nothing typed is named after the first answer.
    private func start(_ text: String, topic: Topic?, file: Attachment? = nil) {
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty || file != nil else { return }
        let title = question.isEmpty ? (file?.name ?? "") : question
        let conversation = Conversation(title: title, mode: mode, topic: topic)
        conversation.isUntitled = question.isEmpty
        modelContext.insert(conversation)
        let message = Message(role: .user, text: question)
        message.attachment = file
        message.conversation = conversation
        modelContext.insert(message)
        modelContext.saveChanges()
        draft = ""
        attachment = nil
        path.append(conversation)
    }
}

/// "All" plus a chip per interest; picking one scopes Home to that topic.
private struct TopicFilterBar: View {
    let topics: [Topic]
    @Binding var selection: String?

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                chip(title: "All", symbol: "square.grid.2x2", color: .accentColor, id: nil)
                ForEach(topics) { topic in
                    chip(title: topic.name, symbol: topic.symbol, color: topic.color, id: topic.id)
                }
            }
            // Lined up with the large title.
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func chip(title: LocalizedStringResource, symbol: String, color: Color, id: String?) -> some View {
        let isSelected = selection == id
        return Button {
            withAnimation(.snappy) { selection = id }
        } label: {
            Label {
                Text(title)
            } icon: {
                Image(systemName: symbol)
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .background(isSelected ? AnyShapeStyle(color) : AnyShapeStyle(Color(.secondarySystemGroupedBackground)), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A starter and the place it takes in the grid, which is its identity.
private struct StarterSlot {
    let index: Int
    let starter: Starter
}

private struct StarterCard: View {
    let starter: Starter

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: starter.topic.symbol)
                .font(.title3)
                .foregroundStyle(starter.topic.color)
            Text(starter.question)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        // A new question fades in over the old one, in place.
        .id(starter.id)
        .transition(.opacity)
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 112, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 22))
        .contentShape(.rect(cornerRadius: 22))
    }
}

#Preview {
    let profile = ProfileStore(defaults: UserDefaults(suiteName: "preview")!, cloud: nil)
    profile.completeOnboarding(name: "Pedro", interestIDs: ["technology", "music", "food"])
    return HomeView()
        .environment(AIRouter(cloud: nil))
        .environment(profile)
        .environment(SubscriptionStore(listen: false))
        .environment(ReviewReminders(center: nil))
        .modelContainer(for: AppSchema.models, inMemory: true)
}
