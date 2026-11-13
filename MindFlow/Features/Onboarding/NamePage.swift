import SwiftUI

/// An inset grouped row, as in Settings or Setup Assistant.
struct NamePage: View {
    @Binding var name: String
    let onContinue: () -> Void
    @FocusState private var isFocused: Bool

    private var isValid: Bool { !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        Form {
            // Its own clear row: a section header would grey the title out.
            Section {
                OnboardingHeader(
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
            OnboardingButton(title: "Continue", isEnabled: isValid, action: onContinue)
        }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { isFocused = true }
    }
}
