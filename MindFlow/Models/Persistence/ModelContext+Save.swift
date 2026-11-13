import OSLog
import SwiftData

extension ModelContext {
    /// Saves right away rather than waiting for autosave, whose timing is
    /// hard to predict, so a change survives the app being closed and
    /// reaches CloudKit sooner. A failure is logged: the change stays in
    /// the context and autosave tries again.
    func saveChanges() {
        do {
            try save()
        } catch {
            Logger.persistence.error("Couldn't save: \(error.localizedDescription, privacy: .public)")
        }
    }
}

extension Logger {
    static let persistence = Logger(subsystem: "com.mindflow", category: "persistence")
}
