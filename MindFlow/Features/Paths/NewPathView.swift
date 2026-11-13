import SwiftData
import SwiftUI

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
                    PathLevelOption(mode: mode, isSelected: level == mode) {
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
