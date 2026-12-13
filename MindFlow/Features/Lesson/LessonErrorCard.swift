import SwiftUI

struct LessonErrorCard: View {
    let error: AIError
    let retry: () -> Void
    @State private var showsPaywall = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(error.localizedDescription, systemImage: error == .needsPremium ? "sparkles" : "exclamationmark.triangle")
                .foregroundStyle(.secondary)
            AdaptiveStack {
                if error == .needsPremium {
                    Button("Get MindFlow Premium") { showsPaywall = true }
                        .buttonStyle(.borderedProminent)
                }
                Button("Try again", systemImage: "arrow.clockwise", action: retry)
                    .buttonStyle(.bordered)
            }
        }
        .sheet(isPresented: $showsPaywall) { PaywallView() }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.fill.quinary, in: .rect(cornerRadius: Theme.Radius.medium))
    }
}
