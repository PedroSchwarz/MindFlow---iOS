import SwiftUI

/// Shown instead of planning a language path for a free learner: lessons
/// written on the device get languages wrong too often to be worth it.
/// Unlocking Premium carries straight on with creating the path.
struct LanguagePremiumSheet: View {
    let language: PracticeLanguage
    let onUnlocked: () -> Void

    @Environment(SubscriptionStore.self) private var subscriptions
    @Environment(\.dismiss) private var dismiss
    @State private var showsPaywall = false

    /// "German" rather than "Deutsch": the sentence is in the app's language.
    private var languageName: String {
        let code = String(language.tag.prefix { $0 != "-" })
        return Locale.current.localizedString(forLanguageCode: code) ?? language.nativeName
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    VStack(alignment: .leading, spacing: 14) {
                        Image(systemName: "character.bubble.fill")
                            .font(.largeTitle)
                            .foregroundStyle(.tint)
                            .accessibilityHidden(true)
                        Text("Language paths are part of Premium")
                            .font(.title.bold())
                            .accessibilityAddTraits(.isHeader)
                        Text("Learning \(languageName) takes accurate phrases, grammar and pronunciation. The AI on this device can get them wrong, so language paths use our advanced AI, included with MindFlow Premium.")
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(alignment: .leading, spacing: 0) {
                        FeatureRow(
                            symbol: "text.book.closed",
                            title: "Reliable lessons",
                            detail: "Real phrases with translations, built around everyday situations."
                        )
                        Divider().padding(.vertical, 16)
                        FeatureRow(
                            symbol: "waveform",
                            title: "Pronunciation feedback",
                            detail: "Say a phrase aloud and hear how close you came, sound by sound."
                        )
                    }
                    .card()
                }
                .padding(Theme.Spacing.page)
            }
            .background(.canvas)
            .safeAreaBar(edge: .bottom) {
                VStack(spacing: 10) {
                    Button {
                        showsPaywall = true
                    } label: {
                        Text("Get MindFlow Premium")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                    Button("Not now") { dismiss() }
                        .font(.subheadline.weight(.medium))
                }
                .padding(.horizontal, Theme.Spacing.page)
                .padding(.bottom, 8)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                }
            }
            .sheet(isPresented: $showsPaywall) { PaywallView() }
            .onChange(of: subscriptions.hasPremium) { _, hasPremium in
                guard hasPremium else { return }
                dismiss()
                onUnlocked()
            }
        }
    }
}

#Preview {
    LanguagePremiumSheet(language: .german) {}
        .environment(SubscriptionStore(listen: false))
        .environment(AIRouter(cloudAvailable: { false }))
}
