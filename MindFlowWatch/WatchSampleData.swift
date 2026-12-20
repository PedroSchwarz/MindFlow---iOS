#if DEBUG
import Foundation
import SwiftData

/// A few lessons, a path and cards for previews and for trying the watch
/// app in the simulator, where there's no iCloud store to read.
enum WatchSampleData {
    /// Launch with `-WatchSampleData YES`.
    static var isRequested: Bool { UserDefaults.standard.bool(forKey: "WatchSampleData") }

    static func container() -> ModelContainer {
        let schema = Schema(AppSchema.models)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        guard let container = try? ModelContainer(for: schema, configurations: configuration) else {
            fatalError("Couldn't make the sample store")
        }
        fill(container.mainContext)
        return container
    }

    private static func fill(_ context: ModelContext) {
        let now = Date.now
        let lessons: [(String, String, String?, TimeInterval)] = [
            (
                "How does sleep affect memory?",
                "## Sleep and memory\nWhile you sleep, your brain **replays** the day and files it away.\n\n- Deep sleep strengthens facts\n- REM sleep links ideas together\n\nA short nap after studying helps too.",
                "health", -600
            ),
            (
                "Why do minor chords sound sad?",
                "A minor chord lowers the **third** by a half step, which makes it sound darker. Part of the feeling is learned: films and songs keep pairing minor keys with sad moments.",
                "music", -90_000
            ),
            (
                "What makes a password hard to crack?",
                "Length matters most. Each extra character multiplies the guesses an attacker needs, so a long passphrase beats a short, complicated one.",
                "technology", -400_000
            ),
        ]
        for (question, answer, topic, offset) in lessons {
            let conversation = Conversation(title: question, mode: .quick, topic: Topic.find(topic))
            conversation.updatedAt = now.addingTimeInterval(offset)
            context.insert(conversation)
            let asked = Message(role: .user, text: question)
            asked.createdAt = now.addingTimeInterval(offset - 30)
            asked.conversation = conversation
            context.insert(asked)
            let reply = Message(role: .model, text: answer, source: .cloud)
            reply.createdAt = now.addingTimeInterval(offset)
            reply.conversation = conversation
            context.insert(reply)
        }

        let titles = ["Notes and the staff", "Scales", "Building chords", "Chord progressions"]
        let draft = PathPlanDraft(
            title: "Music theory basics",
            summary: "From notes to simple chord progressions.",
            steps: titles.map { PathPlanDraftStep(title: $0, objective: "") }
        )
        if let plan = try? PathPlan(draft, goal: "Learn music theory") {
            let path = LearningPath.insert(
                goal: "Learn music theory", plan: plan, topic: Topic.find("music"), level: .beginner, into: context
            )
            if let step = path.orderedSteps.first {
                step.bestScore = 0.8
                step.passedAt = now.addingTimeInterval(-200_000)
                let lesson = Conversation(title: step.title, mode: .beginner, topic: path.topic)
                lesson.updatedAt = now.addingTimeInterval(-200_000)
                context.insert(lesson)
                lesson.pathStep = step
                let asked = Message(role: .user, text: step.title)
                asked.createdAt = now.addingTimeInterval(-200_100)
                asked.conversation = lesson
                context.insert(asked)
                let reply = Message(
                    role: .model,
                    text: "## Notes and the staff\nMusic is written on five lines called the **staff**. Each line and space is a note.",
                    source: .cloud
                )
                reply.createdAt = now.addingTimeInterval(-200_000)
                reply.conversation = lesson
                context.insert(reply)
            }
        }

        let cards: [(String, String, String)] = [
            ("How does sleep help memory?", "**It consolidates the day's learning**\n\nDeep sleep replays new memories so they last.", "health"),
            ("What does TCP add on top of IP?", "**Reliable, ordered delivery**\n\nIt numbers packets and resends the ones that get lost.", "technology"),
        ]
        for (front, back, topic) in cards {
            context.insert(ReviewCard(front: front, back: back, schedule: .initial(now), interestID: topic, now: now))
        }
        try? context.save()
    }
}
#endif
