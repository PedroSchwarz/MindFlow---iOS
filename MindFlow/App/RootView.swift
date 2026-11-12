import SwiftData
import SwiftUI

enum AppTab: Hashable {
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
    @State private var selection: AppTab = .home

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
                ComingSoonView(
                    title: "Review",
                    symbol: "rectangle.stack",
                    message: "Spaced-repetition cards from your lessons arrive in the next milestone."
                )
            }
            Tab("Library", systemImage: "books.vertical", value: .library) {
                LibraryView()
            }
            Tab(value: .search, role: .search) {
                SearchView()
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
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
        .modelContainer(for: [Conversation.self, Message.self], inMemory: true)
}
