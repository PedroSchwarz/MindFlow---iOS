import SwiftUI

/// Asks once, before a question leaves the watch, whether it may go to
/// cloud AI. The watch has no model of its own, so asking needs a yes.
struct WatchConsentView: View {
    @Environment(WatchRouter.self) private var router
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: "cloud.fill")
                    .font(.title2)
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                Text("Use cloud AI?")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Text("Questions you ask on Apple Watch are sent to Apple's Private Cloud Compute to be answered. Only the conversation you're in is sent. It isn't stored, and not even Apple can see it.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text("Don't put things like your address, phone number or passwords in a question.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text("If you're under 13, ask a parent or guardian before allowing cloud AI.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                Button("Allow Cloud AI") {
                    router.allowsCloud = true
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .padding(.top, 4)
            }
            .padding(.horizontal, 6)
        }
    }
}

#Preview {
    WatchConsentView()
        .environment(WatchRouter())
}
