import SwiftData
import SwiftUI

@main
struct MindFlowApp: App {
    @State private var router = AIRouter()
    @State private var profile = ProfileStore()

    private let container: ModelContainer = {
        let schema = Schema([Conversation.self, Message.self])
        // `.automatic` syncs through the iCloud container in the entitlements
        // when the build is signed with it, and stays local otherwise.
        let configuration = ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
        do {
            return try ModelContainer(for: schema, configurations: configuration)
        } catch {
            fatalError("Couldn't open the database: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(router)
                .environment(profile)
        }
        .modelContainer(container)
    }
}
