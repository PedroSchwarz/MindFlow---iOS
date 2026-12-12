import SwiftData
import SwiftUI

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

#Preview {
    RootView()
        .environment(AIRouter(cloudAvailable: { false }))
        .environment(ProfileStore(defaults: UserDefaults(suiteName: "preview")!, cloud: nil))
        .environment(SubscriptionStore(listen: false))
        .environment(ReviewReminders(center: nil))
        .modelContainer(for: AppSchema.models, inMemory: true)
}
