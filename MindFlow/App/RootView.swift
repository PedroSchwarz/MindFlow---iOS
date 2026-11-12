import SwiftData
import SwiftUI

enum AppTab: String, Hashable {
    case home, paths, review, library, search
}

/// Onboarding until the learner finishes it, here or on another device.
struct RootView: View {
    @Environment(ProfileStore.self) private var profile

    var body: some View {
        ZStack {
            if profile.hasOnboarded {
                MainTabView()
                    .transition(.opacity)
            } else {
                OnboardingView()
                    .transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.4), value: profile.hasOnboarded)
    }
}

struct MainTabView: View {
    @State private var selection: AppTab = Self.initialTab
    @Query(sort: \ReviewCard.dueAt) private var cards: [ReviewCard]
    @Environment(\.scenePhase) private var scenePhase

    /// Read on every render; `scenePhase` re-renders it on returning.
    private var dueCount: Int {
        _ = scenePhase
        let now = Date.now
        return cards.prefix { $0.dueAt <= now }.count
    }

    var body: some View {
        TabView(selection: $selection) {
            Tab("Home", systemImage: "sparkles", value: .home) {
                HomeView()
            }
            Tab("Paths", systemImage: "map", value: .paths) {
                ComingSoonView(
                    title: "Learning paths",
                    symbol: "map",
                    message: "Step-by-step paths through a topic arrive in the next milestone."
                )
            }
            Tab("Review", systemImage: "rectangle.stack", value: .review) {
                ReviewView()
            }
            .badge(dueCount)
            Tab("Library", systemImage: "books.vertical", value: .library) {
                LibraryView()
            }
            Tab(value: .search, role: .search) {
                SearchView()
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
    }

    /// Launch with `-Tab review` (DEBUG) to open on that tab.
    private static var initialTab: AppTab {
        #if DEBUG
        UserDefaults.standard.string(forKey: "Tab").flatMap(AppTab.init(rawValue:)) ?? .home
        #else
        .home
        #endif
    }
}

private struct ComingSoonView: View {
    let title: LocalizedStringKey
    let symbol: String
    let message: LocalizedStringKey

    var body: some View {
        NavigationStack {
            ContentUnavailableView(title, systemImage: symbol, description: Text(message))
                .navigationTitle(title)
        }
    }
}

#Preview {
    RootView()
        .environment(AIRouter(cloud: nil))
        .environment(ProfileStore(defaults: UserDefaults(suiteName: "preview")!, cloud: nil))
        .environment(SubscriptionStore(listen: false))
        .modelContainer(for: AppSchema.models, inMemory: true)
}
