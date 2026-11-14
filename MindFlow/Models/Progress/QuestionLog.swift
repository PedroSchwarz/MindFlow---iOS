import Foundation
import SwiftData

/// One question asked, for the streak and daily activity. Kept when its
/// lesson is deleted: deleting material doesn't undo the day it was studied.
///
/// Its `id` is the question's message id, so a question logged twice (by the
/// backfill on two devices, say) still counts once.
@Model
final class QuestionLog {
    #Index<QuestionLog>([\.askedAt])

    var id: UUID = UUID()
    var askedAt: Date = Date.now

    init(question: Message) {
        self.id = question.id
        self.askedAt = question.createdAt
    }

    /// Logs `question`, a learner's message just inserted into `context`.
    static func record(_ question: Message, in context: ModelContext) {
        context.insert(QuestionLog(question: question))
    }

    /// When each logged question was asked, counting any logged twice once.
    static func dates(_ logs: [QuestionLog]) -> [Date] {
        Array(Dictionary(logs.map { ($0.id, $0.askedAt) }, uniquingKeysWith: min).values)
    }

    private static let backfilledKey = "questionLogBackfilled"

    /// Once per device, logs the questions asked before there was a log, so
    /// existing streaks carry over.
    @MainActor static func backfill(in context: ModelContext, defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: backfilledKey) else { return }
        let questions = (try? context.fetch(FetchDescriptor<Message>(
            predicate: #Predicate { $0.roleRaw == "user" }
        ))) ?? []
        let logged = Set(((try? context.fetch(FetchDescriptor<QuestionLog>())) ?? []).map(\.id))
        for question in questions where !logged.contains(question.id) {
            context.insert(QuestionLog(question: question))
        }
        context.saveChanges()
        defaults.set(true, forKey: backfilledKey)
    }
}
