import SwiftUI

/// Which step this is, then the title and what it's for.
struct OnboardingHeader: View {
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
                .accessibilityAddTraits(.isHeader)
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
