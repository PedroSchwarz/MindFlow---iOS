import SwiftData
import SwiftUI

/// Where a path or a step's lesson is opened from the Paths tab.
enum PathsRoute: Hashable {
    case path(LearningPath)
    case lesson(Conversation)
}

/// The Paths tab: goals broken into lessons taken in order.
struct PathsView: View {
    @Query(sort: \LearningPath.createdAt, order: .reverse) private var paths: [LearningPath]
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
                    List {
                        ForEach(paths) { path in
                            NavigationLink(value: PathsRoute.path(path)) {
                                PathRow(path: path)
                            }
                            .swipeActions {
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    pathToDelete = path
                                }
                            }
                            .contextMenu {
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    pathToDelete = path
                                }
                            }
                        }
                    }
                }
            }
            .readableWidth()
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
            .deletePathConfirmation(path: $pathToDelete) { path in
                route.removeAll { $0 == .path(path) }
                withAnimation { modelContext.delete(path) }
            }
        }
        #if DEBUG
        .onAppear(perform: seedSamplePath)
        #endif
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
        _ = path.orderedSteps.first?.recordQuiz(correct: 4, of: 5)
    }
    #endif
}

private struct PathRow: View {
    let path: LearningPath

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let topic = path.topic {
                Label {
                    Text(topic.name)
                } icon: {
                    Image(systemName: topic.symbol)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(topic.color)
            }
            Text(path.title)
                .font(.headline)
            if !path.summary.isEmpty {
                Text(path.summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            ProgressView(value: path.progress)
                .tint(path.isComplete ? .green : .accentColor)
                .padding(.top, 2)
            Group {
                if path.isComplete {
                    Label("Complete", systemImage: "flag.checkered")
                        .foregroundStyle(.green)
                } else if let next = path.currentStep {
                    Text("Step \(next.position + 1) of \(path.steps?.count ?? 0): \(next.title)")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Path

struct PathDetailView: View {
    let path: LearningPath
    @Binding var route: [PathsRoute]

    @Environment(\.modelContext) private var modelContext
    @State private var pathToDelete: LearningPath?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                PathHeader(path: path)

                VStack(spacing: 0) {
                    let steps = path.orderedSteps
                    ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                        StepRow(
                            step: step,
                            number: index + 1,
                            status: path.status(of: step),
                            isCurrent: step === path.currentStep,
                            isLast: index == steps.count - 1,
                            onOpen: { open(step) }
                        )
                    }
                }
            }
            .padding(20)
        }
        .readableWidth()
        .navigationTitle(path.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("More", systemImage: "ellipsis") {
                    Picker(selection: Binding(
                        get: { path.practiceLanguage },
                        set: { path.practiceLanguage = $0 }
                    )) {
                        Text("Off").tag(PracticeLanguage?.none)
                        ForEach(PracticeLanguage.allCases) { language in
                            Text(verbatim: language.nativeName).tag(Optional(language))
                        }
                    } label: {
                        Label("Speaking practice", systemImage: "waveform")
                    }
                    .pickerStyle(.menu)
                    Button("Delete path", systemImage: "trash", role: .destructive) {
                        pathToDelete = path
                    }
                }
            }
        }
        .deletePathConfirmation(path: $pathToDelete) { path in
            route.removeAll()
            modelContext.delete(path)
        }
    }

    /// Opens the step's lesson, starting it the first time.
    private func open(_ step: PathStep) {
        if let conversation = step.conversation {
            route.append(.lesson(conversation))
            return
        }
        let conversation = Conversation(title: step.title, mode: path.level, topic: path.topic)
        modelContext.insert(conversation)
        conversation.pathStep = step
        let message = Message(role: .user, text: step.title)
        modelContext.insert(message)
        message.conversation = conversation
        route.append(.lesson(conversation))
    }
}

private struct PathHeader: View {
    let path: LearningPath

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                if let topic = path.topic {
                    Label {
                        Text(topic.name)
                    } icon: {
                        Image(systemName: topic.symbol)
                    }
                    .foregroundStyle(topic.color)
                }
                Label {
                    Text(path.level.shortLabel)
                } icon: {
                    Image(systemName: path.level.symbol)
                }
                .foregroundStyle(.secondary)
                if let language = path.practiceLanguage {
                    Label {
                        Text(verbatim: language.nativeName)
                    } icon: {
                        Image(systemName: "waveform")
                    }
                    .foregroundStyle(.secondary)
                }
            }
            .font(.caption.weight(.semibold))

            Text(path.title)
                .font(.largeTitle.bold())
                .fixedSize(horizontal: false, vertical: true)

            if !path.summary.isEmpty {
                Text(path.summary)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 12) {
                ProgressView(value: path.progress)
                    .tint(path.isComplete ? .green : .accentColor)
                Text("\(path.passedCount) of \(path.steps?.count ?? 0)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
            .padding(.top, 4)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(path.passedCount) of \(path.steps?.count ?? 0) steps passed")
        }
    }
}

/// One step on the path's timeline: its marker, a line to the next, and
/// what it teaches.
private struct StepRow: View {
    let step: PathStep
    let number: Int
    let status: PathStep.Status
    let isCurrent: Bool
    let isLast: Bool
    let onOpen: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(spacing: 0) {
                marker
                if !isLast {
                    Rectangle()
                        .fill(status == .passed ? AnyShapeStyle(.green.opacity(0.5)) : AnyShapeStyle(.separator))
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Step \(number)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(step.title)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                if !step.objective.isEmpty {
                    Text(step.objective)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let best = step.bestScore {
                    Text("Best quiz: \(best.formatted(.percent.precision(.fractionLength(0))))")
                        .font(.caption)
                        .foregroundStyle(status == .passed ? .green : .orange)
                }
                if isCurrent {
                    Button(action: onOpen) {
                        Text(step.conversation == nil ? "Start lesson" : "Continue lesson")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 6)
                    }
                    .buttonStyle(.glassProminent)
                    .padding(.top, 6)
                } else if status == .passed {
                    Button("Open lesson", systemImage: "book", action: onOpen)
                        .font(.subheadline)
                        .buttonStyle(.borderless)
                        .padding(.top, 2)
                }
            }
            .padding(.bottom, isLast ? 0 : 28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .opacity(status == .locked ? 0.5 : 1)
        .accessibilityElement(children: .contain)
        .accessibilityValue(accessibilityStatus)
    }

    private var marker: some View {
        ZStack {
            Circle()
                .fill(markerFill)
            switch status {
            case .passed:
                Image(systemName: "checkmark")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.white)
            case .available:
                Text("\(number)")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.white)
            case .locked:
                Image(systemName: "lock.fill")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 32, height: 32)
    }

    private var markerFill: AnyShapeStyle {
        switch status {
        case .passed: AnyShapeStyle(.green)
        case .available: AnyShapeStyle(.tint)
        case .locked: AnyShapeStyle(.fill.tertiary)
        }
    }

    private var accessibilityStatus: Text {
        switch status {
        case .passed: Text("Passed")
        case .available: Text("Up next")
        case .locked: Text("Locked")
        }
    }
}

private extension View {
    func deletePathConfirmation(path: Binding<LearningPath?>, onDelete: @escaping (LearningPath) -> Void) -> some View {
        confirmationDialog(
            "Delete this path?",
            isPresented: Binding(get: { path.wrappedValue != nil }, set: { if !$0 { path.wrappedValue = nil } }),
            titleVisibility: .visible,
            presenting: path.wrappedValue
        ) { target in
            Button("Delete path", role: .destructive) { onDelete(target) }
        } message: { _ in
            Text("Its lessons stay in your Library.")
        }
    }
}

// MARK: - New path

/// Asks for a goal, a level and optionally a topic, then has a model plan
/// the path.
struct NewPathView: View {
    let onCreated: (LearningPath) -> Void

    @Environment(AIRouter.self) private var router
    @Environment(ProfileStore.self) private var profile
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var goal = ""
    @State private var topicID: String?
    @State private var level: LessonMode = .student
    /// `nil` lets the planner tell from the goal.
    @State private var practiceLanguage: PracticeLanguage?
    @State private var isPlanning = false
    @State private var error: AIError?
    @State private var showsPaywall = false
    @FocusState private var isGoalFocused: Bool

    private static let ideas: [LocalizedStringResource] = [
        "Understand how investing works",
        "Learn the basics of photography",
        "Get comfortable with statistics",
    ]

    private var trimmedGoal: String { goal.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var topics: [Topic] {
        let interests = profile.interests
        return interests + (Topic.builtIns + profile.customTopics.map(\.topic)).filter { !interests.contains($0) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What do you want to learn?", text: $goal, axis: .vertical)
                        .lineLimit(2...5)
                        .focused($isGoalFocused)
                        .submitLabel(.done)
                        .onSubmit(create)
                } header: {
                    Text("Goal")
                } footer: {
                    Text("A skill or subject, in your own words.")
                }

                if trimmedGoal.isEmpty {
                    Section("Ideas") {
                        ForEach(Self.ideas, id: \.key) { idea in
                            Button {
                                goal = String(localized: idea)
                            } label: {
                                Label {
                                    Text(idea).foregroundStyle(.primary)
                                } icon: {
                                    Image(systemName: "lightbulb")
                                }
                            }
                        }
                    }
                }

                Section {
                    Picker("Level", selection: $level) {
                        ForEach(LessonMode.allCases.filter(\.isLesson)) { mode in
                            Text(mode.shortLabel).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())

                    Picker("Topic", selection: $topicID) {
                        Text("None").tag(String?.none)
                        ForEach(topics) { topic in
                            Label {
                                Text(topic.name)
                            } icon: {
                                Image(systemName: topic.symbol)
                            }
                            .tag(Optional(topic.id))
                        }
                    }
                } footer: {
                    Text("Lessons are written for this level, with examples from the topic.")
                }

                Section {
                    Picker("Speaking practice", selection: $practiceLanguage) {
                        Text("Automatic").tag(PracticeLanguage?.none)
                        ForEach(PracticeLanguage.allCases) { language in
                            Text(verbatim: language.nativeName).tag(Optional(language))
                        }
                    }
                } footer: {
                    Text("For a language you want to speak: lessons mark phrases to hear and say aloud. Automatic turns it on when the goal is a language.")
                }

                if let error {
                    Section {
                        Label(error.localizedDescription, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.secondary)
                        if error == .needsPremium {
                            Button("Get MindFlow Premium") { showsPaywall = true }
                        }
                    }
                }
            }
            .disabled(isPlanning)
            .overlay {
                if isPlanning {
                    VStack(spacing: 14) {
                        ProgressView()
                            .controlSize(.large)
                        Text("Planning your path…")
                            .foregroundStyle(.secondary)
                    }
                    .padding(28)
                    .glassEffect(.regular, in: .rect(cornerRadius: 24))
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
            .animation(.smooth, value: isPlanning)
            .navigationTitle("New path")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create", systemImage: "checkmark", role: .confirm, action: create)
                        .disabled(trimmedGoal.isEmpty || isPlanning)
                }
            }
            .sheet(isPresented: $showsPaywall) { PaywallView() }
            .onAppear { isGoalFocused = true }
            .interactiveDismissDisabled(isPlanning)
        }
    }

    private func create() {
        let goal = trimmedGoal
        guard !goal.isEmpty, !isPlanning else { return }
        let topic = Topic.find(topicID)
        error = nil
        isGoalFocused = false
        isPlanning = true
        Task {
            defer { isPlanning = false }
            do {
                let provider = try router.provider(for: .plan, inputLength: goal.count)
                let draft = try await provider.plan(
                    instructions: Prompts.plan(level: level, topic: topic, practicing: practiceLanguage),
                    goal: goal
                )
                let plan = try PathPlan(draft, goal: goal)
                let path = LearningPath.insert(
                    goal: goal, plan: plan, topic: topic, level: level,
                    practiceLanguage: practiceLanguage, into: modelContext
                )
                dismiss()
                onCreated(path)
            } catch is CancellationError {
                return
            } catch {
                self.error = error as? AIError ?? .network(error.localizedDescription)
            }
        }
    }
}

#Preview {
    let container = try! ModelContainer(
        for: Schema(AppSchema.models),
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    let plan = try! PathPlan(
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
    LearningPath.insert(goal: "Understand how investing works", plan: plan, topic: nil, level: .beginner, into: container.mainContext)
    return PathsView()
        .modelContainer(container)
        .environment(AIRouter(cloud: nil))
        .environment(ProfileStore(defaults: UserDefaults(suiteName: "preview")!, cloud: nil))
        .environment(SubscriptionStore(listen: false))
}
