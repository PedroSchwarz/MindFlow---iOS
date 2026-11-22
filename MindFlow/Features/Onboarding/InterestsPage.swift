import SwiftUI

struct InterestsPage: View {
    @Binding var selection: Set<String>
    let onFinish: () -> Void

    @Environment(ProfileStore.self) private var profile

    /// Every topic, the learner's own included; read through the profile
    /// so a new one counts at once.
    private var allIDs: Set<String> {
        Set(Topic.builtIns.map(\.id) + profile.customTopics.map(\.id))
    }

    private var allSelected: Bool { selection == allIDs }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                OnboardingHeader(
                    step: 2,
                    title: "What are you curious about?",
                    message: "Pick a few topics. Lessons and suggestions lean on them, and you can change them anytime."
                )
                InterestsGrid(selection: $selection)
                Text(selection.isEmpty
                     ? "Pick at least one to continue."
                     : "\(selection.count) of \(allIDs.count) selected")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: selection.count)
            }
            .padding(.horizontal, Theme.Spacing.page)
            .padding(.bottom, 24)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(.canvas)
        .safeAreaBar(edge: .bottom) {
            OnboardingButton(title: "Get Started", isEnabled: !selection.isEmpty, action: onFinish)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(
                    allSelected ? "Clear" : "Select All",
                    systemImage: allSelected ? "circle.dashed" : "checkmark.circle"
                ) {
                    withAnimation(.snappy) {
                        selection = allSelected ? [] : allIDs
                    }
                }
            }
        }
    }
}
