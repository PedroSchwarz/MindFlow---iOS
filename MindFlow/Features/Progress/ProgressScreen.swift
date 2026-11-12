import SwiftData
import SwiftUI

/// Everything learned so far, read from the store: what was asked, quizzed
/// and reviewed, and when.
struct StudySnapshot {
    let streakDays: Int
    /// Actions per local day for the last 7 days, oldest first.
    let weekActions: [Int]
    let questionCount: Int
    let lessonCount: Int
    let quizCount: Int
    let quizAccuracy: Double?
    let cardCount: Int
    let masteredCardCount: Int
    let dueCardCount: Int
    /// Conversations per topic, most first.
    let byTopic: [(topic: Topic, count: Int)]
    let recommendation: LevelRecommendation?

    var todayActions: Int { weekActions.last ?? 0 }

    init(
        questions: [Message],
        conversations: [Conversation],
        quizzes: [QuizResult],
        reviews: [ReviewLog],
        cards: [ReviewCard],
        now: Date = .now
    ) {
        let activity = questions.map(\.createdAt) + quizzes.map(\.createdAt) + reviews.map(\.reviewedAt)
        streakDays = StudyStats.streakDays(activity, now: now)
        weekActions = StudyStats.actionsPerDay(activity, now: now)
        questionCount = questions.count
        lessonCount = conversations.count { $0.mode.isLesson }
        quizCount = quizzes.count
        let asked = quizzes.reduce(0) { $0 + $1.questionCount }
        quizAccuracy = asked == 0 ? nil : Double(quizzes.reduce(0) { $0 + $1.correctCount }) / Double(asked)
        cardCount = cards.count
        masteredCardCount = cards.count { $0.schedule.isMastered }
        dueCardCount = cards.count { $0.schedule.isDue(now) }
        byTopic = Dictionary(grouping: conversations.compactMap(\.topic), by: \.self)
            .map { (topic: $0.key, count: $0.value.count) }
            .sorted { $0.count > $1.count }
        recommendation = LevelRecommendation(
            quizzes: quizzes.map { .init(level: $0.level, correct: $0.correctCount, total: $0.questionCount, date: $0.createdAt) },
            cards: cards.filter { $0.lastReviewedAt != nil }.map { .init(easeFactor: $0.easeFactor, repetitions: $0.repetitions) }
        )
    }
}

/// Reads what a `StudySnapshot` needs, and hands it to `content`.
struct StudyQuery<Content: View>: View {
    @ViewBuilder let content: (StudySnapshot) -> Content

    @Query(filter: #Predicate<Message> { $0.roleRaw == "user" }) private var questions: [Message]
    @Query private var conversations: [Conversation]
    @Query private var quizzes: [QuizResult]
    @Query private var reviews: [ReviewLog]
    @Query private var cards: [ReviewCard]
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        // `scenePhase` re-reads "today" when the app comes back.
        let _ = scenePhase
        content(StudySnapshot(
            questions: questions,
            conversations: conversations,
            quizzes: quizzes,
            reviews: reviews,
            cards: cards
        ))
    }
}

// MARK: - Progress

/// The streak and daily goal, what was asked, quizzed and memorized, and the
/// topics explored most.
struct ProgressScreen: View {
    @Environment(\.dismiss) private var dismiss
    #if DEBUG
    @Environment(\.modelContext) private var modelContext
    #endif

    var body: some View {
        NavigationStack {
            StudyQuery { snapshot in
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        StreakGoalCard(snapshot: snapshot)
                        if let recommendation = snapshot.recommendation {
                            LevelCard(recommendation: recommendation)
                        }
                        StatGrid(snapshot: snapshot)
                        TopicBars(byTopic: snapshot.byTopic)
                    }
                    .padding(20)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("Progress")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
        #if DEBUG
        .onAppear(perform: seedActivity)
        #endif
    }

    #if DEBUG
    /// Launch with `-SeedActivity YES` to add a few days of quizzes, once.
    private func seedActivity() {
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: "SeedActivity"), !defaults.bool(forKey: "didSeedActivity") else { return }
        defaults.set(true, forKey: "didSeedActivity")
        let calendar = Calendar.current
        for (daysAgo, count) in [(0, 3), (1, 6), (2, 5), (4, 2)] {
            let day = calendar.date(byAdding: .day, value: -daysAgo, to: .now)!
            for index in 0..<count {
                let conversation = Conversation(title: "Sample", mode: .beginner, topic: Topic.find(index.isMultiple(of: 2) ? "technology" : "health"))
                modelContext.insert(conversation)
                modelContext.insert(QuizResult(conversation: conversation, correct: 5, of: 5, now: day))
            }
        }
    }
    #endif
}

private struct StreakGoalCard: View {
    let snapshot: StudySnapshot
    @AppStorage(DailyGoal.storageKey) private var goal = DailyGoal.initial

    private var share: Double { min(Double(snapshot.todayActions) / Double(goal.actions), 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 16) {
                Image(systemName: snapshot.streakDays > 0 ? "flame.fill" : "flame")
                    .font(.system(size: 40))
                    .foregroundStyle(snapshot.streakDays > 0 ? AnyShapeStyle(.orange.gradient) : AnyShapeStyle(.secondary))
                    .symbolEffect(.bounce, options: .nonRepeating, value: snapshot.streakDays)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Group {
                        if snapshot.streakDays > 0 {
                            Text("^[\(snapshot.streakDays) day](inflect: true) in a row")
                        } else {
                            Text("Start a streak today")
                        }
                    }
                    .font(.title2.bold())
                    Text(snapshot.todayActions >= goal.actions
                         ? "Today's goal reached."
                         : "^[\(goal.actions - snapshot.todayActions) more action](inflect: true) for today's goal.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                GoalRing(share: share, lineWidth: 6) {
                    Text("\(min(snapshot.todayActions, goal.actions))/\(goal.actions)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                }
                .frame(width: 58, height: 58)
                .accessibilityLabel("Today: \(snapshot.todayActions) of \(goal.actions)")
            }

            WeekDots(actions: snapshot.weekActions, goal: goal.actions)

            HStack {
                Text("Questions, quizzes and card reviews count toward your goal.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 12)
                Menu {
                    Picker("Daily goal", selection: $goal) {
                        ForEach(DailyGoal.allCases) { goal in
                            Label {
                                Text("\(Text(goal.title)): ^[\(goal.actions) action](inflect: true) a day")
                            } icon: {
                                Image(systemName: goal.symbol)
                            }
                            .tag(goal)
                        }
                    }
                } label: {
                    Text("Goal: \(Text(goal.title))")
                        .font(.footnote.weight(.semibold))
                }
            }
        }
        .padding(20)
        .background(.orange.opacity(0.1), in: .rect(cornerRadius: 24))
    }
}

/// Today's progress toward the goal, filling clockwise around `label`.
struct GoalRing<Label: View>: View {
    let share: Double
    var lineWidth: CGFloat = 4
    @ViewBuilder var label: Label

    var body: some View {
        ZStack {
            Circle().stroke(.orange.opacity(0.2), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: share)
                .stroke(.orange, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.smooth, value: share)
            label
        }
    }
}

/// The last 7 days: filled when the goal was met, outlined with activity.
private struct WeekDots: View {
    let actions: [Int]
    let goal: Int

    var body: some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        HStack {
            ForEach(Array(actions.enumerated()), id: \.offset) { index, count in
                let day = calendar.date(byAdding: .day, value: index - (actions.count - 1), to: today)!
                let isToday = index == actions.count - 1
                let met = count >= goal
                VStack(spacing: 8) {
                    Text(day, format: .dateTime.weekday(.narrow))
                        .font(.caption.weight(isToday ? .bold : .regular))
                        .foregroundStyle(isToday ? .primary : .secondary)
                    ZStack {
                        Circle()
                            .fill(met ? AnyShapeStyle(.orange) : AnyShapeStyle(.background))
                        Circle()
                            .strokeBorder(count > 0 || isToday ? AnyShapeStyle(.orange) : AnyShapeStyle(.separator), lineWidth: 2)
                        if met {
                            Image(systemName: "checkmark")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                        }
                    }
                    .frame(width: 30, height: 30)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(day, format: .dateTime.weekday(.wide)))
                .accessibilityValue(met ? Text("Goal met") : Text("^[\(count) action](inflect: true)"))
            }
        }
    }
}

private struct LevelCard: View {
    let recommendation: LevelRecommendation
    @AppStorage(LessonMode.storageKey) private var mode = LessonMode.student

    private var message: LocalizedStringKey {
        let accuracy = recommendation.accuracy.formatted(.percent.precision(.fractionLength(0)))
        let basedOn = String(localized: recommendation.basedOn.shortLabel)
        switch recommendation.change {
        case .stepUp: return "You've scored \(accuracy) in recent \(basedOn) quizzes. Ready for more depth."
        case .stepDown: return "Recent \(basedOn) quizzes scored \(accuracy). A gentler level will help it stick."
        case .reviewFirst: return "Quizzes are going well, but some cards keep slipping. Review them before stepping up."
        case .keep where recommendation.quizCount < 2: return "Take another quiz and MindFlow will suggest a level."
        case .keep: return "Recent quizzes scored \(accuracy). This level fits you."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                Text("Suggested level: \(Text(recommendation.level.shortLabel))")
                    .font(.headline)
            } icon: {
                Image(systemName: recommendation.level.symbol)
                    .foregroundStyle(.tint)
            }
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if mode != recommendation.level {
                Button("Use \(Text(recommendation.level.shortLabel)) for new lessons") {
                    withAnimation { mode = recommendation.level }
                }
                .buttonStyle(.glass)
                .font(.subheadline.weight(.semibold))
            } else if recommendation.change != .keep || recommendation.quizCount >= 2 {
                Label("New lessons use this level", systemImage: "checkmark")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.fill.quinary, in: .rect(cornerRadius: 24))
    }
}

private struct StatGrid: View {
    let snapshot: StudySnapshot

    var body: some View {
        let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
        LazyVGrid(columns: columns, spacing: 12) {
            StatTile(symbol: "bubble.left.and.text.bubble.right", value: Text(snapshot.questionCount, format: .number), label: "Questions asked")
            StatTile(symbol: "graduationcap", value: Text(snapshot.lessonCount, format: .number), label: "Lessons")
            StatTile(symbol: "checklist", value: Text(snapshot.quizCount, format: .number), label: "Quizzes")
            StatTile(
                symbol: "scope",
                value: snapshot.quizAccuracy.map { Text($0, format: .percent.precision(.fractionLength(0))) } ?? Text(verbatim: "–"),
                label: "Quiz accuracy"
            )
            StatTile(symbol: "checkmark.seal", value: Text("\(snapshot.masteredCardCount) of \(snapshot.cardCount)"), label: "Cards mastered")
            StatTile(symbol: "rectangle.stack", value: Text(snapshot.dueCardCount, format: .number), label: "Cards due")
        }
    }
}

private struct StatTile: View {
    let symbol: String
    let value: Text
    let label: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                value
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .contentTransition(.numericText())
                Text(label)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.fill.quinary, in: .rect(cornerRadius: 20))
        .accessibilityElement(children: .combine)
    }
}

private struct TopicBars: View {
    let byTopic: [(topic: Topic, count: Int)]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("By topic")
                .font(.title3.bold())
            if byTopic.isEmpty {
                Text("Lessons on a topic show up here.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                let most = Double(byTopic.first?.count ?? 1)
                ForEach(byTopic, id: \.topic) { topic, count in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Label {
                                Text(topic.name)
                            } icon: {
                                Image(systemName: topic.symbol)
                                    .foregroundStyle(topic.color)
                            }
                            .font(.subheadline.weight(.medium))
                            Spacer()
                            Text(count, format: .number)
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        // Most first: the first bar is full.
                        ProgressView(value: Double(count) / most)
                            .tint(topic.color)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

// MARK: - Streak chip

/// The streak at a glance for Home's toolbar, with today's goal as a ring
/// around the flame.
struct StreakChip: View {
    let action: () -> Void
    @AppStorage(DailyGoal.storageKey) private var goal = DailyGoal.initial

    var body: some View {
        StudyQuery { snapshot in
            Button(action: action) {
                HStack(spacing: 6) {
                    GoalRing(share: min(Double(snapshot.todayActions) / Double(goal.actions), 1), lineWidth: 2.5) {
                        Image(systemName: snapshot.streakDays > 0 ? "flame.fill" : "flame")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(snapshot.streakDays > 0 ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                    }
                    .frame(width: 26, height: 26)
                    Text(snapshot.streakDays, format: .number)
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .contentTransition(.numericText())
                }
                .padding(.horizontal, 4)
            }
            .accessibilityLabel("Streak: ^[\(snapshot.streakDays) day](inflect: true)")
            .accessibilityValue("Today: \(snapshot.todayActions) of \(goal.actions)")
            .accessibilityHint("Shows your progress")
        }
    }
}

#Preview {
    ProgressScreen()
        .modelContainer(for: AppSchema.models, inMemory: true)
}
