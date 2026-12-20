import SwiftData
import SwiftUI

/// MindFlow on Apple Watch: ask a question, read lessons and paths, and
/// review cards. It comes with Premium, and reads the same iCloud store as
/// the iPhone app.
@main
struct MindFlowWatchApp: App {
    @State private var subscriptions = SubscriptionStore()
    @State private var router = WatchRouter()
    /// Keeps the learner's own topics current, so lessons show their names.
    @State private var profile = ProfileStore()
    @Environment(\.scenePhase) private var scenePhase

    private let container: ModelContainer = {
        #if DEBUG
        // Launch with `-WatchSampleData YES` for a few lessons, a path and
        // cards in a store that isn't kept.
        if WatchSampleData.isRequested { return WatchSampleData.container() }
        #endif
        let schema = Schema(AppSchema.models)
        // The same iCloud container as the iPhone app, when signed with it.
        let configuration = ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
        do {
            return try ModelContainer(
                for: schema,
                migrationPlan: MindFlowMigrationPlan.self,
                configurations: configuration
            )
        } catch {
            fatalError("Couldn't open the database: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            WatchRootView()
                .environment(subscriptions)
                .environment(router)
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { Task { await subscriptions.refresh() } }
                }
        }
        .modelContainer(container)
    }
}
