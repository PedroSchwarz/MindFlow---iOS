import SwiftUI

/// Asks once, before anything leaves the device, whether requests may go to
/// cloud AI. Apple requires explicit permission before personal data is
/// shared with a third-party AI, so this names the provider and what's sent.
/// The choice can be changed in Settings.
struct CloudConsentSheet: View {
    @Environment(AIRouter.self) private var router
    @Environment(\.dismiss) private var dismiss

    private static let applePrivacy = URL(string: "https://www.apple.com/legal/privacy/data/en/intelligence-engine/")!

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    VStack(alignment: .leading, spacing: 14) {
                        Image(systemName: "cloud.fill")
                            .font(.largeTitle)
                            .foregroundStyle(.tint)
                            .accessibilityHidden(true)
                        Text("Use cloud AI?")
                            .font(.title.bold())
                            .accessibilityAddTraits(.isHeader)
                        Text("MindFlow answers on your device whenever it can. Full lessons, photos and questions your device can't handle are sent to Apple's Private Cloud Compute to be answered.")
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(alignment: .leading, spacing: 0) {
                        FeatureRow(
                            symbol: "text.bubble",
                            title: "Only what's needed",
                            detail: "The conversation you're in, any photo or document text you add, and the interests and language you picked so answers fit you. Never your name, Apple Account or location. Recordings never leave your device."
                        )
                        Divider().padding(.vertical, 16)
                        FeatureRow(
                            symbol: "lock.shield",
                            title: "Not stored or seen",
                            detail: "Private Cloud Compute uses your request only to answer it. It isn't stored, and not even Apple can see it."
                        )
                        Divider().padding(.vertical, 16)
                        FeatureRow(
                            symbol: "hand.raised",
                            title: "Keep private details out",
                            detail: "Don't put things like your address, phone number or passwords in a lesson, since it may be sent to the cloud."
                        )
                        Divider().padding(.vertical, 16)
                        FeatureRow(
                            symbol: "checkmark.bubble",
                            title: "Check what matters",
                            detail: "AI can get things wrong. Double-check important facts before relying on them."
                        )
                        Divider().padding(.vertical, 16)
                        FeatureRow(
                            symbol: "gearshape",
                            title: "Your choice",
                            detail: "Without it, MindFlow works on your device only. Change it any time in Settings."
                        )
                    }
                    .card()

                    Text("If you're under 13, ask a parent or guardian before allowing cloud AI.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(alignment: .leading, spacing: 12) {
                        Link("Read the Privacy Policy", destination: AppLinks.privacy)
                        Link("How Apple Handles Data", destination: Self.applePrivacy)
                    }
                    .font(.subheadline.weight(.medium))
                }
                .padding(Theme.Spacing.page)
            }
            .background(.canvas)
            .safeAreaBar(edge: .bottom) {
                VStack(spacing: 10) {
                    Button {
                        choose(true)
                    } label: {
                        Text("Allow Cloud AI")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                    Button("Use On-Device Only") { choose(false) }
                        .font(.subheadline.weight(.medium))
                }
                .padding(.horizontal, Theme.Spacing.page)
                .padding(.bottom, 8)
            }
        }
        // A choice is needed: swiping it away would leave it unanswered.
        .interactiveDismissDisabled()
    }

    private func choose(_ allowed: Bool) {
        router.allowsCloud = allowed
        dismiss()
    }
}

#Preview {
    CloudConsentSheet()
        .environment(AIRouter(cloudAvailable: { false }))
}
