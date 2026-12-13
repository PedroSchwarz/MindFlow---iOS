import SwiftUI

/// Laid out like the welcome screen: logo and title on the left, then
/// each feature with its icon beside the title and the detail below.
struct PaywallHeader: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 32) {
            VStack(alignment: .leading, spacing: 16) {
                Image("Logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 56, height: 56)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text("MindFlow \(Text("Premium").foregroundStyle(.tint))")
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text("Deeper lessons whenever you want them.")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 0) {
                FeatureRow(
                    symbol: "sparkles",
                    title: "Full lessons with advanced AI",
                    detail: "Richer, more accurate lessons on any topic, at any level."
                )
                Divider().padding(.vertical, 16)
                FeatureRow(
                    symbol: "iphone.gen3",
                    title: "On every device",
                    detail: "Unlimited answers, even where Apple Intelligence isn't available."
                )
                Divider().padding(.vertical, 16)
                FeatureRow(
                    symbol: "doc.viewfinder",
                    title: "Photos and PDFs",
                    detail: "Snap your notes or add a document, and learn from it."
                )
                Divider().padding(.vertical, 16)
                FeatureRow(
                    symbol: "waveform",
                    title: "Pronunciation feedback",
                    detail: "In language paths, say a phrase and hear exactly what to work on."
                )
                Divider().padding(.vertical, 16)
                FeatureRow(
                    symbol: "lock.shield",
                    title: "Still private",
                    detail: "Only the conversation you're in is sent, and on-device features stay free."
                )
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 28)
        .padding(.top, 32)
        .padding(.bottom, 8)
        .frame(maxWidth: 560)
    }
}
