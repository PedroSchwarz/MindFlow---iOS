import SwiftUI

/// Why planning failed, with a way to Premium when that's the fix.
struct NewPathErrorCard: View {
    let error: AIError
    let onGetPremium: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(error.localizedDescription, systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline)
                .foregroundStyle(.primary)
                .symbolRenderingMode(.multicolor)
            if error == .needsPremium {
                Button("Get MindFlow Premium", action: onGetPremium)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.orange.opacity(0.12), in: .rect(cornerRadius: Theme.Radius.medium))
    }
}
