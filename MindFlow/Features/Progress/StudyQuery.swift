import SwiftData
import SwiftUI

/// Reads what a `StudySnapshot` needs, and hands it to `content`.
struct StudyQuery<Content: View>: View {
    @ViewBuilder let content: (StudySnapshot) -> Content

    @Query(filter: #Predicate<Message> { $0.roleRaw == "user" }) private var questions: [Message]
    @Query private var conversations: [Conversation]
    @Query private var quizzes: [QuizResult]
    @Query private var questionLogs: [QuestionLog]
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
            questionLogs: questionLogs,
            reviews: reviews,
            cards: cards
        ))
    }
}
