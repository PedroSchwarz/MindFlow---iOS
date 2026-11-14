import SwiftData

/// Every model in the current store, for the app, tests and previews alike.
enum AppSchema {
    static var models: [any PersistentModel.Type] { SchemaV2.models }
}
