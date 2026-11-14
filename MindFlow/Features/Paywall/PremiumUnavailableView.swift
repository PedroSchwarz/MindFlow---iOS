import SwiftUI

/// Shown in place of the store to a minor: everything Premium adds runs on
/// cloud AI, which is only for adults, so there's nothing to sell them.
struct PremiumUnavailableView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Image(systemName: "iphone")
                        .font(.largeTitle)
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                    Text("Premium isn't available")
                        .font(.title.bold())
                    Text("Premium's features use cloud AI, which is only for adults. Everything MindFlow does on this device stays free.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Theme.Spacing.page)
            }
            .background(.canvas)
            .safeAreaBar(edge: .bottom) {
                Button {
                    dismiss()
                } label: {
                    Text("Done")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .padding(.horizontal, Theme.Spacing.page)
                .padding(.bottom, 8)
            }
        }
    }
}

#Preview {
    PremiumUnavailableView()
}
