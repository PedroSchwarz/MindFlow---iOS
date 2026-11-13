import SwiftData

/// The store as first shipped. A later release that changes a model adds
/// `SchemaV2` and a stage in `MindFlowMigrationPlan`, so existing stores
/// (and the copies CloudKit mirrors) migrate instead of failing to open.
enum SchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            Conversation.self, Message.self, ReviewCard.self, LearningPath.self, PathStep.self,
            QuizResult.self, ReviewLog.self,
        ]
    }
}
