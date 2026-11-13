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
                    ScrollView {
                        LazyVStack(spacing: 14) {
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
                route.removeAll { $0 == .path(path) }
                withAnimation { modelContext.delete(path) }
                modelContext.saveChanges()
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

/// A path as a card: its topic and title, what it's about, a track with
/// a segment per step, and the step to take next.
private struct PathCard: View {
    let path: LearningPath

    private var tint: Color { path.topic?.color ?? .accentColor }

    var body: some View {
        let steps = path.orderedSteps
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: path.topic?.symbol ?? "map")
                    .font(.title3)
                    .foregroundStyle(tint)
                    .frame(width: 44, height: 44)
                    .background(tint.opacity(0.15), in: .rect(cornerRadius: Theme.Radius.small))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(path.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                    Group {
                        if let topic = path.topic {
                            Text("\(Text(topic.name)) · \(Text(path.level.shortLabel))")
                        } else {
                            Text(path.level.shortLabel)
                        }
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .padding(.top, 4)
            }

            if !path.summary.isEmpty {
                Text(path.summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 10) {
                StepTrack(path: path)

                HStack(spacing: 8) {
                    if path.isComplete {
                        Label("Complete", systemImage: "flag.checkered")
                            .foregroundStyle(.green)
                    } else if let next = path.currentStep {
                        Label {
                            Text("Up next: \(next.title)")
                                .foregroundStyle(.primary)
                        } icon: {
                            Image(systemName: "play.circle.fill")
                                .foregroundStyle(tint)
                        }
                    }
                    Spacer(minLength: 8)
                    Text("\(path.passedCount) of \(steps.count)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .font(.footnote.weight(.medium))
                .lineLimit(1)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.surface, in: .rect(cornerRadius: Theme.Radius.large))
        .contentShape(.rect(cornerRadius: Theme.Radius.large))
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text("\(path.passedCount) of \(steps.count) steps passed"))
    }

}

/// A segment per step: filled once passed, lighter for the next, grey
/// while locked; all green when the path is complete.
private struct StepTrack: View {
    let path: LearningPath
    var height: CGFloat = 6

    private var tint: Color { path.topic?.color ?? .accentColor }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(path.orderedSteps) { step in
                Capsule()
                    .fill(style(path.status(of: step)))
                    .frame(height: height)
            }
        }
        .animation(Theme.Motion.standard, value: path.passedCount)
        .accessibilityHidden(true)
    }

    private func style(_ status: PathStep.Status) -> AnyShapeStyle {
        switch status {
        case .passed: AnyShapeStyle(path.isComplete ? Color.green : tint)
        case .available: AnyShapeStyle(tint.opacity(0.35))
        case .locked: AnyShapeStyle(.fill.tertiary)
        }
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
            .padding(Theme.Spacing.page)
        }
        .readableWidth()
        .cardBackground()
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
            modelContext.saveChanges()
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
        modelContext.saveChanges()
        route.append(.lesson(conversation))
    }
}

/// The path's topic, level and title, what it covers, and how far along
/// it is.
private struct PathHeader: View {
    let path: LearningPath

    private var tint: Color { path.topic?.color ?? .accentColor }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                IconTile(symbol: path.topic?.symbol ?? "map", color: tint, size: 52)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        if let topic = path.topic {
                            Tag(title: Text(topic.name), symbol: nil, color: tint)
                        }
                        Tag(title: Text(path.level.shortLabel), symbol: path.level.symbol, color: .secondary)
                        if let language = path.practiceLanguage {
                            Tag(title: Text(verbatim: language.nativeName), symbol: "waveform", color: .secondary)
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(path.title)
                    .font(.title.bold())
                    .fixedSize(horizontal: false, vertical: true)
                if !path.summary.isEmpty {
                    Text(path.summary)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                StepTrack(path: path, height: 8)
                HStack {
                    if path.isComplete {
                        Label("Complete", systemImage: "flag.checkered")
                            .foregroundStyle(.green)
                    } else {
                        Text(path.progress, format: .percent.precision(.fractionLength(0)))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(path.passedCount) of \(path.steps?.count ?? 0)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
                .font(.footnote.weight(.medium))
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(path.passedCount) of \(path.steps?.count ?? 0) steps passed")
        }
        .card(padding: 20, cornerRadius: Theme.Radius.extraLarge)
    }
}

/// A small capsule label.
private struct Tag: View {
    let title: Text
    let symbol: String?
    let color: Color

    var body: some View {
        HStack(spacing: 4) {
            if let symbol {
                Image(systemName: symbol)
            }
            title
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(color)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(color.opacity(0.14), in: .capsule)
        .lineLimit(1)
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
            .card(padding: 16, cornerRadius: Theme.Radius.medium)
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.medium)
                    .strokeBorder(.tint, lineWidth: isCurrent ? 2 : 0)
            }
            .padding(.bottom, isLast ? 0 : 12)
        }
        .opacity(status == .locked ? 0.55 : 1)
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
                    .font(.caption)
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
/// the path. One scrolling page of cards, with the create button always in
/// reach at the bottom.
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

    private struct Idea: Identifiable {
        let text: LocalizedStringResource
        let symbol: String
        var id: String { text.key }
    }

    private static let ideas: [Idea] = [
        Idea(text: "Understand how investing works", symbol: "chart.line.uptrend.xyaxis"),
        Idea(text: "Learn the basics of photography", symbol: "camera"),
        Idea(text: "Get comfortable with statistics", symbol: "function"),
        Idea(text: "Speak everyday Spanish", symbol: "bubble.left.and.text.bubble.right"),
        Idea(text: "Understand how the brain learns", symbol: "brain"),
    ]

    private var trimmedGoal: String { goal.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canCreate: Bool { !trimmedGoal.isEmpty && !isPlanning }

    private var topics: [Topic] {
        let interests = profile.interests
        return interests + (Topic.builtIns + profile.customTopics.map(\.topic)).filter { !interests.contains($0) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    header
                    goalSection
                    levelSection
                    topicSection
                    speakingSection
                    if let error {
                        errorCard(error)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .padding(.horizontal, Theme.Spacing.page)
                .padding(.top, 4)
                .padding(.bottom, 24)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(.canvas)
            .disabled(isPlanning)
            .safeAreaBar(edge: .bottom) { createButton }
            .animation(Theme.Motion.standard, value: trimmedGoal.isEmpty)
            .animation(Theme.Motion.standard, value: error)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                        .disabled(isPlanning)
                }
            }
            .sheet(isPresented: $showsPaywall) { PaywallView() }
            .onAppear { isGoalFocused = true }
            .interactiveDismissDisabled(isPlanning)
            .sensoryFeedback(.selection, trigger: level)
            .sensoryFeedback(.selection, trigger: topicID)
        }
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("New path")
                .font(.largeTitle.bold())
            Text("Tell MindFlow what you want to learn. It plans a few steps, each a lesson and a quiz.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var goalSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("What do you want to learn?", text: $goal, axis: .vertical)
                .font(.title3.weight(.medium))
                .lineLimit(2...5)
                .focused($isGoalFocused)
                .submitLabel(.done)
                .onSubmit(create)
                .padding(18)
                .background(.surface, in: .rect(cornerRadius: Theme.Radius.medium))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.Radius.medium)
                        .strokeBorder(.tint, lineWidth: isGoalFocused ? 1.5 : 0)
                }
                .animation(Theme.Motion.quick, value: isGoalFocused)

            if trimmedGoal.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(Self.ideas) { idea in
                            Button {
                                goal = String(localized: idea.text)
                            } label: {
                                Label {
                                    Text(idea.text)
                                } icon: {
                                    Image(systemName: idea.symbol)
                                        .foregroundStyle(.tint)
                                }
                                .font(.subheadline.weight(.medium))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .background(.surface, in: .capsule)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, Theme.Spacing.page)
                }
                .scrollIndicators(.hidden)
                .padding(.horizontal, -20)
                .scrollClipDisabled()
                .transition(.opacity)
            }
        }
    }

    private var levelSection: some View {
        CardSection(title: "Level", footer: "Lessons are written for this level.") {
            HStack(spacing: 10) {
                ForEach(LessonMode.allCases.filter(\.isLesson)) { mode in
                    LevelCard(mode: mode, isSelected: level == mode) {
                        withAnimation(.snappy) { level = mode }
                    }
                }
            }
        }
    }

    private var topicSection: some View {
        CardSection(title: "Topic", footer: "Optional. Examples in each lesson come from it.") {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    TopicChip(title: "Any", symbol: "circle.dashed", color: .accentColor, isSelected: topicID == nil) {
                        withAnimation(.snappy) { topicID = nil }
                    }
                    ForEach(topics) { topic in
                        TopicChip(title: topic.name, symbol: topic.symbol, color: topic.color, isSelected: topicID == topic.id) {
                            withAnimation(.snappy) { topicID = topic.id }
                        }
                    }
                }
                .padding(.horizontal, Theme.Spacing.page)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -20)
            .scrollClipDisabled()
        }
    }

    private var speakingSection: some View {
        CardSection(
            title: "Speaking practice",
            footer: "For a language you want to speak, lessons mark phrases to hear and say aloud."
        ) {
            Menu {
                Picker("Speaking practice", selection: $practiceLanguage) {
                    Label("Automatic", systemImage: "wand.and.stars").tag(PracticeLanguage?.none)
                    Divider()
                    ForEach(PracticeLanguage.allCases) { language in
                        Text(verbatim: language.nativeName).tag(Optional(language))
                    }
                }
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "waveform")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.tint)
                        .frame(width: 36, height: 36)
                        .background(.tint.opacity(0.12), in: .rect(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 1) {
                        Group {
                            if let practiceLanguage {
                                Text(verbatim: practiceLanguage.nativeName)
                            } else {
                                Text("Automatic")
                            }
                        }
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                        Text(practiceLanguage == nil ? "On when the goal is a language" : "Phrases to say aloud in each lesson")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(14)
                .background(.surface, in: .rect(cornerRadius: Theme.Radius.medium))
                .contentShape(.rect(cornerRadius: Theme.Radius.medium))
            }
            .buttonStyle(.plain)
        }
    }

    private func errorCard(_ error: AIError) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(error.localizedDescription, systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline)
                .foregroundStyle(.primary)
                .symbolRenderingMode(.multicolor)
            if error == .needsPremium {
                Button("Get MindFlow Premium") { showsPaywall = true }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.orange.opacity(0.12), in: .rect(cornerRadius: Theme.Radius.medium))
    }

    private var createButton: some View {
        Button(action: create) {
            HStack(spacing: 10) {
                if isPlanning {
                    ProgressView()
                        .tint(.white)
                    Text("Planning your path…")
                } else {
                    Image(systemName: "map")
                    Text("Create path")
                }
            }
            .fontWeight(.semibold)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: 14))
        .controlSize(.large)
        .disabled(!canCreate)
        .frame(maxWidth: 480)
        .padding(.horizontal, Theme.Spacing.page)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .animation(Theme.Motion.quick, value: isPlanning)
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
                modelContext.saveChanges()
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

/// One level as a selectable card: its symbol, name and who it's for.
private struct LevelCard: View {
    let mode: LessonMode
    let isSelected: Bool
    let action: () -> Void

    private var detail: LocalizedStringKey {
        switch mode {
        case .beginner: "Plain words"
        case .student: "Terms and why"
        default: "Precise, technical"
        }
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: mode.symbol)
                    .font(.title3)
                    .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.tint))
                    .frame(width: 38, height: 38)
                    .background(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.tint.opacity(0.12)), in: .circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text(mode.shortLabel)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(.surface, in: .rect(cornerRadius: Theme.Radius.medium))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.medium)
                    .strokeBorder(.tint, lineWidth: isSelected ? 2 : 0)
            }
            .contentShape(.rect(cornerRadius: Theme.Radius.medium))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct TopicChip: View {
    let title: LocalizedStringResource
    let symbol: String
    let color: Color
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: symbol)
                    .foregroundStyle(isSelected ? .white : color)
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(isSelected ? color : .surface, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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
        .environment(AIRouter(cloud: nil))
        .environment(ProfileStore(defaults: UserDefaults(suiteName: "preview")!, cloud: nil))
        .environment(SubscriptionStore(listen: false))
}
