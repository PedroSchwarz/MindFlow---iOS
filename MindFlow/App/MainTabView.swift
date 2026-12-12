import SwiftData
import SwiftUI

struct MainTabView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var selection: AppTab = Self.initialTab
    @Query(sort: \ReviewCard.dueAt) private var cards: [ReviewCard]
    @Environment(\.scenePhase) private var scenePhase
    @Environment(ReviewReminders.self) private var reminders
    @Environment(AIRouter.self) private var router
    @State private var asksForCloudConsent = false
    /// Set by the Ask widget; Home clears it once the question field has focus.
    @State private var asksQuestion = false

    /// Read on every render; `scenePhase` re-renders it on returning.
    private var dueCount: Int {
        _ = scenePhase
        let now = Date.now
        return cards.prefix { $0.dueAt <= now }.count
    }

    var body: some View {
        TabView(selection: $selection) {
            Tab("Home", systemImage: "sparkles", value: .home) {
                HomeView(asksQuestion: $asksQuestion)
            }
            Tab("Paths", systemImage: "map", value: .paths) {
                PathsView()
            }
            Tab("Review", systemImage: "rectangle.stack", value: .review) {
                ReviewView()
            }
            .badge(dueCount)
            Tab("Library", systemImage: "books.vertical", value: .library) {
                LibraryView()
            }
            Tab(value: .search, role: .search) {
                SearchView()
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .task { QuestionLog.backfill(in: modelContext) }
        // Right after onboarding, or on the next launch for anyone who never
        // chose: before anything can be sent to the cloud.
        .onChange(of: router.hasChosenCloud, initial: true) { _, hasChosen in
            asksForCloudConsent = !hasChosen && router.isCloudAvailable
        }
        // Passed on explicitly: on a Mac, a sheet shown on launch is built
        // before it inherits the environment, and crashes without it.
        .sheet(isPresented: $asksForCloudConsent) { CloudConsentSheet().environment(router) }
        #if DEBUG
        .onAppear(perform: seedLessons)
        #endif
        // A sidebar on iPad, which can collapse back to the tab bar.
        .tabViewStyle(.sidebarAdaptable)
        // Plans reminders again whenever a card's due date changes, so they
        // never announce cards already reviewed.
        .task(id: cards.map(\.dueAt)) {
            WidgetSync.update(dueDates: cards.map(\.dueAt))
            await reminders.update(dueDates: cards.map(\.dueAt))
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task {
                await reminders.refreshPermission()
                await reminders.update(dueDates: cards.map(\.dueAt))
            }
        }
        .onChange(of: reminders.openReviewRequested, initial: true) { _, requested in
            guard requested else { return }
            selection = .review
            reminders.openReviewRequested = false
        }
        .onOpenURL { url in
            switch WidgetLink(url) {
            case .review: selection = .review
            case .ask:
                selection = .home
                asksQuestion = true
            case nil: break
            }
        }
    }

    #if DEBUG
    /// Launch with `-SeedLessons YES` to add a few lessons from the past
    /// week when there are none.
    private func seedLessons() {
        guard UserDefaults.standard.bool(forKey: "SeedLessons"),
              (try? modelContext.fetchCount(FetchDescriptor<Conversation>())) == 0
        else { return }
        let samples: [(String, LessonMode, String?, Double)] = [
            ("How does the internet actually move data?", .student, "technology", 0.2),
            ("Why do minor chords sound sad?", .beginner, "music", 3),
            ("Why does bread rise?", .quick, "food", 26),
            ("What makes a password hard to crack?", .expert, "technology", 74),
            ("How does sleep help memory?", .student, "health", 300),
        ]
        for (title, mode, topic, hoursAgo) in samples {
            let conversation = Conversation(title: title, mode: mode, topic: Topic.find(topic))
            conversation.updatedAt = .now.addingTimeInterval(-hoursAgo * 3600)
            modelContext.insert(conversation)
            let question = Message(role: .user, text: title)
            modelContext.insert(question)
            question.conversation = conversation
            QuestionLog.record(question, in: modelContext)
            let answer = Message(role: .model, text: "**A short answer.**\n\nA sample lesson for screenshots.", source: .onDevice)
            modelContext.insert(answer)
            answer.conversation = conversation
        }
    }
    #endif

    /// Launch with `-Tab review` (DEBUG) to open on that tab.
    private static var initialTab: AppTab {
        #if DEBUG
        UserDefaults.standard.string(forKey: "Tab").flatMap(AppTab.init(rawValue:)) ?? .home
        #else
        .home
        #endif
    }
}
