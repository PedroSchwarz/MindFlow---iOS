import SwiftData
import SwiftUI

@main
struct MindFlowApp: App {
    @State private var router: AIRouter
    @State private var profile = ProfileStore()
    @State private var subscriptions = SubscriptionStore()
    @State private var reminders = ReviewReminders()
    @Environment(\.scenePhase) private var scenePhase

    private let container: ModelContainer = {
        let schema = Schema(AppSchema.models)
        // `.automatic` syncs through the iCloud container in the entitlements
        // when the build is signed with it, and stays local otherwise.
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

    init() {
        // Before the router: its Gemini provider talks to Firebase.
        Firebase.configure()
        _router = State(initialValue: AIRouter())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .dismissesKeyboardOnTapOutside()
                .environment(router)
                .environment(profile)
                .environment(subscriptions)
                .environment(reminders)
                .onChange(of: subscriptions.hasPremium, initial: true) { _, hasPremium in
                    router.hasPremium = hasPremium
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { Task { await subscriptions.refresh() } }
                }
        }
        .modelContainer(container)
    }
}
