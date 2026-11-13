import SwiftUI

/// Welcome, the learner's name, then their interests. No account step:
/// iCloud carries the profile and lessons to their other devices.
struct OnboardingView: View {
    @Environment(ProfileStore.self) private var profile

    @State private var path: [Step] = []
    @State private var name = ""
    @State private var interests: Set<String> = []

    enum Step: Hashable { case name, interests }

    var body: some View {
        NavigationStack(path: $path) {
            WelcomePage { path.append(.name) }
                .navigationDestination(for: Step.self) { step in
                    switch step {
                    case .name:
                        NamePage(name: $name) { path.append(.interests) }
                    case .interests:
                        InterestsPage(selection: $interests) {
                            profile.completeOnboarding(name: name, interestIDs: interests)
                        }
                    }
                }
        }
        #if DEBUG
        .onAppear(perform: openRequestedStep)
        #endif
    }

    #if DEBUG
    /// Launch with `-OnboardingStep name` or `-OnboardingStep interests` to
    /// open on that step.
    private func openRequestedStep() {
        switch UserDefaults.standard.string(forKey: "OnboardingStep") {
        case "name": path = [.name]
        case "interests": path = [.name, .interests]
        default: break
        }
    }
    #endif
}

#Preview {
    OnboardingView()
        .environment(ProfileStore(defaults: UserDefaults(suiteName: "preview")!, cloud: nil))
}
