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
        _router = State(initialValue: AIRouter())
    }

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            // Launch with `-StoreShot 1` (to 7) to show an App Store page,
            // `-StoreExport YES` to write them all as PNGs, or
            // `-StorePaywall YES` to open the paywall alone.
            if StoreExport.isRequested {
                StoreExportScreen()
            } else if UserDefaults.standard.bool(forKey: "StorePaywall") {
                // The subscriptions' review screenshot. Run from Xcode, so
                // the scheme's StoreKit configuration supplies the prices.
                PaywallView()
                    .environment(subscriptions)
            } else if let page = StorePage.launched {
                StorePageScreen(page: page)
            } else {
                app
            }
            #else
            app
            #endif
        }
        .modelContainer(container)
    }

    private var app: some View {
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
}
