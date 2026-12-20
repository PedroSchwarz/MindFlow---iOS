import SwiftData
import SwiftUI

struct HomeView: View {
    /// Set by the Ask widget: Home comes back to the top and focuses the
    /// question field.
    @Binding var asksQuestion: Bool

    @Environment(\.modelContext) private var modelContext
    @Environment(ProfileStore.self) private var profile
    @Environment(SubscriptionStore.self) private var subscriptions
    @Environment(AIRouter.self) private var router
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Query(sort: \Conversation.updatedAt, order: .reverse) private var conversations: [Conversation]

    @State private var path: [Conversation] = []
    @State private var draft = ""
    @State private var attachment: Attachment?
    @AppStorage(LessonMode.storageKey) private var mode = LessonMode.student
    @State private var selectedTopicID: String?
    @State private var showsSettings = false
    /// One slot for Home's sheets, so asking for one while another is up
    /// replaces it instead of leaving a flag stuck on.
    @State private var sheet: HomeSheet?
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
        Topic.starters(for: selectedTopic.map { [$0] } ?? profile.interests, count: sizeClass == .regular ? 8 : 4)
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
            .tabBarShownAtRoot(path.isEmpty)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    StreakChip { sheet = .progress }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Settings", systemImage: "gearshape") { showsSettings = true }
                }
            }
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .progress: ProgressScreen()
                case .paywall: PaywallView()
                }
            }
            .safeAreaBar(edge: .bottom) {
                ComposeBar(
                    text: $draft,
                    mode: $mode,
                    attachment: $attachment,
                    placeholder: selectedTopic.map { "Ask about \(String(localized: $0.name))" } ?? "Ask anything",
                    focusRequest: $asksQuestion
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
            // The question field is only on Home itself.
            .onChange(of: asksQuestion, initial: true) { _, asks in
                guard asks else { return }
                path = []
                showsSettings = false
                sheet = nil
            }
            #if DEBUG
            // Launch with `-ShowSettings YES` to open on Settings, or
            // `-ShowProgress YES` on Progress.
            .onAppear {
                if UserDefaults.standard.bool(forKey: "ShowSettings") { showsSettings = true }
                if UserDefaults.standard.bool(forKey: "ShowProgress") { sheet = .progress }
            }
            #endif
            // After the cloud AI question, which the tab view asks first:
            // two sheets at once would leave only one on screen.
            .task(id: router.hasChosenCloud) {
                guard !premiumOffered, router.hasChosenCloud || !router.isCloudAvailable else { return }
                // Let the move from onboarding, or the consent sheet, finish first.
                try? await Task.sleep(for: .seconds(0.6))
                guard !Task.isCancelled, !premiumOffered else { return }
                premiumOffered = true
                if !subscriptions.hasPremium, sheet == nil { sheet = .paywall }
            }
        }
    }

    /// Each card keeps its place when the topic changes and only its
    /// question crossfades, so nothing slides across the grid.
    private var startersGrid: some View {
        // An even count, so the grid splits cleanly at iPhone Duo's fold.
        // One per row on iPhone at the largest text sizes, so questions keep
        // a readable width.
        let columns = sizeClass == .regular ? 4 : dynamicTypeSize.isAccessibilitySize ? 1 : 2
        // Each starter carries its slot, so a stale row never indexes into
        // a shorter list (as when the interests are reset).
        let slots = starters.enumerated().map { StarterSlot(index: $0.offset, starter: $0.element) }
        let rows = stride(from: 0, to: slots.count, by: columns).map { start in
            Array(slots[start..<min(start + columns, slots.count)])
        }
        return VStack(alignment: .leading, spacing: 12) {
            Text("What do you want to learn?")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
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
        QuestionLog.record(message, in: modelContext)
        modelContext.saveChanges()
        draft = ""
        attachment = nil
        path.append(conversation)
    }
}

#Preview {
    let profile = ProfileStore(defaults: UserDefaults(suiteName: "preview")!, cloud: nil)
    profile.completeOnboarding(name: "Pedro", interestIDs: ["technology", "music", "food"])
    return HomeView(asksQuestion: .constant(false))
        .environment(AIRouter(cloudAvailable: { false }))
        .environment(profile)
        .environment(SubscriptionStore(listen: false))
        .environment(ReviewReminders(center: nil))
        .modelContainer(for: AppSchema.models, inMemory: true)
}
