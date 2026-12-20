import SwiftUI

/// What a learner without Premium sees: what the watch app does, and the
/// way to get it here or on iPhone.
struct PremiumGateView: View {
    @State private var showsPaywall = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.title2)
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                Text("MindFlow \(Text("Premium").foregroundStyle(.tint))")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Text("MindFlow on Apple Watch comes with Premium. Ask questions, read your lessons and paths, and review your cards from your wrist.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                Button("See plans") { showsPaywall = true }
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 4)

                Text("Already subscribed on iPhone? It unlocks here by itself with the same Apple Account.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 6)
        }
        .sheet(isPresented: $showsPaywall) { WatchPaywallView() }
    }
}

#Preview {
    PremiumGateView()
        .environment(SubscriptionStore(listen: false))
}
