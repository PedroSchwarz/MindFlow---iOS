import SwiftData
import SwiftUI

/// The Paths tab: goals broken into lessons taken in order.
struct PathsView: View {
    @Query(sort: \LearningPath.createdAt, order: .reverse) private var paths: [LearningPath]
    @Query(PathsView.recentLessonsDescriptor) private var recentLessons: [Conversation]
    @Environment(\.modelContext) private var modelContext
    @State private var route: [PathsRoute] = []
    @State private var showsNewPath = false
    @State private var pathToDelete: LearningPath?

    var body: some View {
        NavigationStack(path: $route) {
            Group {
                if paths.isEmpty {
                    ContentUnavailableView {
                        Label("No paths yet", systemImage: "map")
                    } description: {
                        Text("Name something you want to learn and get a path of short lessons, each unlocked by passing the one before.")
                    } actions: {
                        Button("New path", systemImage: "plus") { showsNewPath = true }
                            .buttonStyle(.glassProminent)
                            .controlSize(.large)
                    }
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 14) {
                            if !recentLessons.isEmpty {
                                RecentLessonsSection(lessons: recentLessons)
                                CardListHeader(title: "Paths")
                            }
                            ForEach(paths) { path in
                                NavigationLink(value: PathsRoute.path(path)) {
                                    PathCard(path: path)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button("Delete", systemImage: "trash", role: .destructive) {
                                        pathToDelete = path
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 24)
                    }
                }
            }
            .readableWidth()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .cardBackground()
            .navigationTitle("Paths")
            .toolbar {
                if !paths.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("New path", systemImage: "plus") { showsNewPath = true }
                    }
                }
            }
            .navigationDestination(for: PathsRoute.self) { route in
                switch route {
                case .path(let path): PathDetailView(path: path, route: $route)
                case .lesson(let conversation): LessonView(conversation: conversation)
                }
            }
            .sheet(isPresented: $showsNewPath) {
                NewPathView { path in route = [.path(path)] }
            }
            #if DEBUG
            // Launch with `-ShowNewPath YES` to open the new path sheet, or
            // `-OpenFirstPath YES` to open the newest path.
            .onAppear {
                if UserDefaults.standard.bool(forKey: "ShowNewPath") { showsNewPath = true }
                if UserDefaults.standard.bool(forKey: "OpenFirstPath"), let path = paths.first {
                    route = [.path(path)]
                }
            }
            #endif
            .deletePathConfirmation(path: $pathToDelete) { path in
                let lessons = path.lessons
                route.removeAll { destination in
                    switch destination {
                    case .path(let shown): shown == path
                    case .lesson(let shown): lessons.contains(shown)
                    }
                }
                withAnimation { path.delete(from: modelContext) }
                modelContext.saveChanges()
            }
        }
        #if DEBUG
        .onAppear(perform: seedSamplePath)
        #endif
    }

    /// The latest lessons taken in paths, for quick access.
    private static var recentLessonsDescriptor: FetchDescriptor<Conversation> {
        var descriptor = FetchDescriptor<Conversation>(
            predicate: #Predicate { $0.pathStep != nil },
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 5
        return descriptor
    }

    #if DEBUG
    /// Launch with `-SeedPath YES` to add a path with its first step passed.
    private func seedSamplePath() {
        guard UserDefaults.standard.bool(forKey: "SeedPath"), paths.isEmpty,
              let plan = try? PathPlan(
                PathPlanDraft(
                    title: "Investing basics",
                    summary: "Understand where your money goes, and why it grows.",
                    steps: [
                        PathPlanDraftStep(title: "What a stock is", objective: "Explain what owning a share means."),
                        PathPlanDraftStep(title: "Bonds and interest", objective: "Compare a bond with a savings account."),
                        PathPlanDraftStep(title: "Index funds", objective: "Say why spreading money out lowers risk."),
                        PathPlanDraftStep(title: "Building a portfolio", objective: "Pick a mix that fits a goal and a timeline."),
                    ]
                ),
                goal: "Understand how investing works"
              )
        else { return }
        let path = LearningPath.insert(
            goal: "Understand how investing works", plan: plan, topic: Topic.find("technology"),
            level: .beginner, into: modelContext
        )
        guard let first = path.orderedSteps.first else { return }
        _ = first.recordQuiz(correct: 4, of: 5)
        let lesson = Conversation(title: first.title, mode: .beginner, topic: path.topic)
        modelContext.insert(lesson)
        lesson.pathStep = first
    }
    #endif
}

extension View {
    func deletePathConfirmation(path: Binding<LearningPath?>, onDelete: @escaping (LearningPath) -> Void) -> some View {
        confirmationDialog(
            "Delete this path?",
            isPresented: Binding(get: { path.wrappedValue != nil }, set: { if !$0 { path.wrappedValue = nil } }),
            titleVisibility: .visible,
            presenting: path.wrappedValue
        ) { target in
            Button("Delete path", role: .destructive) { onDelete(target) }
        } message: { _ in
            Text("Its lessons are deleted too. Review cards from them stay.")
        }
    }
}

#Preview {
    let container: ModelContainer
    let plan: PathPlan
    do {
        container = try ModelContainer(
            for: Schema(AppSchema.models),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        plan = try PathPlan(
            PathPlanDraft(
                title: "Investing basics",
                summary: "Understand where your money goes and why.",
                steps: [
                    PathPlanDraftStep(title: "What a stock is", objective: "Explain what owning a share means."),
                    PathPlanDraftStep(title: "Bonds and interest", objective: "Compare a bond with a savings account."),
                    PathPlanDraftStep(title: "Index funds", objective: "Say why diversification lowers risk."),
                ]
            ),
            goal: "Understand how investing works"
        )
    } catch {
        fatalError("Couldn't make the preview data: \(error)")
    }
    LearningPath.insert(goal: "Understand how investing works", plan: plan, topic: nil, level: .beginner, into: container.mainContext)
    return PathsView()
        .modelContainer(container)
        .environment(AIRouter(cloudAvailable: { false }))
        .environment(ProfileStore(defaults: UserDefaults(suiteName: "preview")!, cloud: nil))
        .environment(SubscriptionStore(listen: false))
}
