import SwiftData
import SwiftUI

/// Ask a question, then the three places to read: review, lessons, paths.
struct WatchHomeView: View {
    @Environment(WatchRouter.self) private var router
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ReviewCard.dueAt) private var cards: [ReviewCard]
    @Query(Self.recentLessons) private var recent: [Conversation]
    @State private var path: [WatchRoute] = []
    @State private var showsConsent = false

    private static var recentLessons: FetchDescriptor<Conversation> {
        var descriptor = FetchDescriptor<Conversation>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        descriptor.fetchLimit = 3
        return descriptor
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    askRow
                        .listItemTint(.accentColor)
                }

                Section {
                    NavigationLink(value: WatchRoute.review) {
                        // Redrawn every minute; counted against the time now,
                        // since the timeline's own date is the minute's start.
                        TimelineView(.everyMinute) { _ in
                            let due = cards.count { $0.schedule.isDue(.now) }
                            HStack {
                                Label("Review", systemImage: "rectangle.stack")
                                Spacer(minLength: 4)
                                if due > 0 {
                                    Text(due, format: .number)
                                        .font(.footnote.weight(.semibold))
                                        .monospacedDigit()
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(.tint.opacity(0.3), in: .capsule)
                                        .accessibilityLabel("^[\(due) card](inflect: true) left")
                                }
                            }
                        }
                    }
                    NavigationLink(value: WatchRoute.lessons) {
                        Label("Lessons", systemImage: "books.vertical")
                    }
                    NavigationLink(value: WatchRoute.paths) {
                        Label("Paths", systemImage: "map")
                    }
                }

                if !recent.isEmpty {
                    Section("Recent") {
                        ForEach(recent) { conversation in
                            NavigationLink(value: WatchRoute.lesson(conversation)) {
                                WatchLessonRow(conversation: conversation)
                            }
                        }
                    }
                }
            }
            .navigationTitle("MindFlow")
            .navigationDestination(for: WatchRoute.self) { route in
                switch route {
                case .lessons: WatchLessonsView()
                case .paths: WatchPathsView()
                case .review: WatchReviewView()
                case .path(let path): WatchPathView(path: path)
                case .lesson(let conversation): WatchLessonView(conversation: conversation, answersOnArrival: false)
                case .asked(let conversation): WatchLessonView(conversation: conversation, answersOnArrival: true)
                }
            }
            .sheet(isPresented: $showsConsent) { WatchConsentView() }
        }
    }

    /// Opens dictation, scribble or the keyboard; until cloud AI is allowed
    /// on this watch, it asks for that first.
    @ViewBuilder
    private var askRow: some View {
        if router.allowsCloud {
            TextFieldLink(prompt: Text("Ask anything")) {
                Label("Ask a question", systemImage: "sparkles")
            } onSubmit: { question in
                ask(question)
            }
        } else {
            Button("Ask a question", systemImage: "sparkles") { showsConsent = true }
        }
    }

    /// Starts a quick-answer lesson, as Home does on iPhone.
    private func ask(_ text: String) {
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { return }
        let conversation = Conversation(title: question, mode: .quick)
        modelContext.insert(conversation)
        let message = Message(role: .user, text: question)
        message.conversation = conversation
        modelContext.insert(message)
        QuestionLog.record(message, in: modelContext)
        modelContext.saveChanges()
        path.append(.asked(conversation))
    }
}

#if DEBUG
#Preview {
    WatchHomeView()
        .environment(WatchRouter())
        .modelContainer(WatchSampleData.container())
}
#endif
