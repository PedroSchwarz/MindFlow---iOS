import SwiftUI

/// On a language path a free learner already has: its lessons are written
/// on the device, which can get languages wrong.
struct LanguagePremiumNotice: View {
    let onGetPremium: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                Text("Lessons here are written on your device, which can get languages wrong. Premium uses our advanced AI for accurate language lessons and pronunciation feedback.")
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "character.bubble")
                    .foregroundStyle(.tint)
            }
            Button("Get MindFlow Premium", action: onGetPremium)
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.tint.opacity(0.1), in: .rect(cornerRadius: Theme.Radius.medium))
    }
}
