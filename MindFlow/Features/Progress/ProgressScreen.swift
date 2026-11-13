import SwiftData
import SwiftUI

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
                    VStack(alignment: .leading, spacing: 16) {
                        StreakGoalCard(snapshot: snapshot)
                        if let recommendation = snapshot.recommendation {
                            LevelSuggestionCard(recommendation: recommendation)
                        }
                        StatGrid(snapshot: snapshot)
                        TopicBars(byTopic: snapshot.byTopic)
                    }
                    .padding(Theme.Spacing.page)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                }
                .cardBackground()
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

#Preview {
    ProgressScreen()
        .modelContainer(for: AppSchema.models, inMemory: true)
}
