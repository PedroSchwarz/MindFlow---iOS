import SwiftData

/// Adds `QuestionLog`, so the streak outlives deleted lessons.
enum SchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)

    static var models: [any PersistentModel.Type] {
        SchemaV1.models + [QuestionLog.self]
    }
}
