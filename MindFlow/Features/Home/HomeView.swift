import SwiftData
import SwiftUI

struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Conversation.updatedAt, order: .reverse) private var conversations: [Conversation]

    @State private var path: [Conversation] = []
    @State private var draft = ""
    @State private var mode: LessonMode = .student
    @State private var showsSettings = false
    @Namespace private var zoom

    private static let starters: [(LocalizedStringResource, String)] = [
        ("How do black holes form?", "sparkles"),
        ("Why is the sky blue?", "sun.max"),
        ("What makes a good argument?", "text.bubble"),
        ("How does compound interest work?", "chart.line.uptrend.xyaxis"),
    ]

    var body: some View {
        NavigationStack(path: $path) {
            // A list rather than a scroll view, so recent rows get native
            // swipe actions.
            List {
                Section {
                    starters
                        .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                if !conversations.isEmpty {
                    recent
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .navigationTitle("MindFlow")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Settings", systemImage: "gearshape") { showsSettings = true }
                }
            }
            .safeAreaInset(edge: .bottom) {
                ComposeBar(text: $draft, mode: $mode, onSend: start)
            }
            .navigationDestination(for: Conversation.self) { conversation in
                LessonView(conversation: conversation)
                    .navigationTransition(.zoom(sourceID: conversation.id, in: zoom))
            }
            .sheet(isPresented: $showsSettings) {
                SettingsView()
            }
        }
    }

    private var starters: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What do you want to learn?")
                .font(.title2.bold())
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(Self.starters, id: \.1) { starter in
                    Button {
                        draft = String(localized: starter.0)
                        start()
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            Image(systemName: starter.1)
                                .font(.title3)
                                .foregroundStyle(.tint)
                            Text(starter.0)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Spacer(minLength: 0)
                        }
                        .padding(16)
                        .frame(minHeight: 112)
                        .background(.fill.quinary, in: .rect(cornerRadius: 22))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var recent: some View {
        Section {
            ForEach(conversations.prefix(5)) { conversation in
                NavigationLink(value: conversation) {
                    ConversationRow(conversation: conversation)
                        .padding(.vertical, 4)
                }
                .matchedTransitionSource(id: conversation.id, in: zoom)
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
                .foregroundStyle(.primary)
                .textCase(nil)
        }
    }

    private func delete(_ conversation: Conversation) {
        withAnimation { modelContext.delete(conversation) }
    }

    /// Saves the question and opens the lesson, which writes the answer.
    private func start() {
        let question = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { return }
        let conversation = Conversation(title: question, mode: mode)
        modelContext.insert(conversation)
        let message = Message(role: .user, text: question)
        message.conversation = conversation
        modelContext.insert(message)
        draft = ""
        path.append(conversation)
    }
}

#Preview {
    HomeView()
        .environment(AIRouter(cloud: nil))
        .modelContainer(for: [Conversation.self, Message.self], inMemory: true)
}
