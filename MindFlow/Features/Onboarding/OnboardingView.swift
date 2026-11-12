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

// MARK: - Pages

private struct WelcomePage: View {
    let onContinue: () -> Void
    @State private var appeared = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 40) {
                VStack(alignment: .leading, spacing: 18) {
                    Image("Logo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 64, height: 64)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Welcome to\n\(Text("MindFlow").foregroundStyle(.tint))")
                            .font(.largeTitle.bold())
                        Text("Learn anything, at your own pace.")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.top, 56)

                VStack(alignment: .leading, spacing: 0) {
                    FeatureRow(
                        symbol: "sparkles",
                        title: "Ask anything",
                        detail: "Get a quick answer, or a full lesson at your level."
                    )
                    Divider().padding(.vertical, 18)
                    FeatureRow(
                        symbol: "checklist",
                        title: "Make it stick",
                        detail: "Lock in what you learned with quizzes and follow-ups."
                    )
                    Divider().padding(.vertical, 18)
                    FeatureRow(
                        symbol: "lock.shield",
                        title: "Private by design",
                        detail: "Lessons are written on your device whenever possible, and sync only through your iCloud."
                    )
                }
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 12)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.bottom, 24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaBar(edge: .bottom) {
            PrimaryButton(title: "Continue", action: onContinue)
        }
        .toolbarVisibility(.hidden, for: .navigationBar)
        .onAppear {
            withAnimation(.smooth(duration: 0.6).delay(0.15)) { appeared = true }
        }
    }
}

/// An inset grouped row, as in Settings or Setup Assistant.
private struct NamePage: View {
    @Binding var name: String
    let onContinue: () -> Void
    @FocusState private var isFocused: Bool

    private var isValid: Bool { !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        Form {
            // Its own clear row: a section header would grey the title out.
            Section {
                PageHeader(
                    step: 1,
                    title: "What should we call you?",
                    message: "It's how MindFlow greets you."
                )
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
            }
            Section {
                TextField("Name", text: $name)
                    .textContentType(.givenName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.continue)
                    .focused($isFocused)
                    .onSubmit { if isValid { onContinue() } }
            } footer: {
                Text("Your name stays on your devices and in your iCloud.")
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaBar(edge: .bottom) {
            PrimaryButton(title: "Continue", isEnabled: isValid, action: onContinue)
        }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { isFocused = true }
    }
}

private struct InterestsPage: View {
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
                PageHeader(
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
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .safeAreaBar(edge: .bottom) {
            PrimaryButton(title: "Get Started", isEnabled: !selection.isEmpty, action: onFinish)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(allSelected ? "Clear" : "Select All") {
                    withAnimation(.snappy) {
                        selection = allSelected ? [] : allIDs
                    }
                }
            }
        }
    }
}

// MARK: - Components

/// The filled, rounded-rectangle button Apple's own onboarding uses.
private struct PrimaryButton: View {
    let title: LocalizedStringKey
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: 14))
        .controlSize(.large)
        .disabled(!isEnabled)
        .frame(maxWidth: 480)
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }
}

/// Which step this is, then the title and what it's for.
private struct PageHeader: View {
    let step: Int
    let title: LocalizedStringKey
    let message: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Step \(step) of 2")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.tint)
            Text(title)
                .font(.largeTitle.bold())
                .foregroundStyle(.primary)
            Text(message)
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.leading)
        .textCase(nil)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }
}

/// A small tinted icon beside the title, and the detail below it at the
/// full width.
private struct FeatureRow: View {
    let symbol: String
    let title: LocalizedStringKey
    let detail: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.tint)
                    .frame(width: 30, height: 30)
                    .background(.tint.opacity(0.12), in: .rect(cornerRadius: 8))
                    .accessibilityHidden(true)
                Text(title)
                    .font(.headline)
            }
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    OnboardingView()
        .environment(ProfileStore(defaults: UserDefaults(suiteName: "preview")!, cloud: nil))
}
