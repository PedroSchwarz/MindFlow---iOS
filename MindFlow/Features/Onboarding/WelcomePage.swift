import SwiftUI

struct WelcomePage: View {
    let onContinue: () -> Void
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 40) {
                VStack(alignment: .leading, spacing: 18) {
                    Image("Logo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 64, height: 64)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Welcome to\n\(Text("MindFlow").foregroundStyle(.tint))")
                            .font(.largeTitle.bold())
                            .accessibilityAddTraits(.isHeader)
                        Text("Learn anything, at your own pace.")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.top, 56)

                VStack(alignment: .leading, spacing: 0) {
                    FeatureRow(
                        symbol: "sparkles",
                        title: "Ask anything",
                        detail: "Get a quick answer, or a full lesson at your level."
                    )
                    Divider().padding(.vertical, 18)
                    FeatureRow(
                        symbol: "checklist",
                        title: "Make it stick",
                        detail: "Lock in what you learned with quizzes and follow-ups."
                    )
                    Divider().padding(.vertical, 18)
                    FeatureRow(
                        symbol: "lock.shield",
                        title: "Private by design",
                        detail: "Lessons are written on your device whenever possible, and sync only through your iCloud."
                    )
                }
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared || reduceMotion ? 0 : 12)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.bottom, 24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaBar(edge: .bottom) {
            OnboardingButton(title: "Continue", action: onContinue)
        }
        .toolbarVisibility(.hidden, for: .navigationBar)
        .onAppear {
            withAnimation(.smooth(duration: 0.6).delay(0.15)) { appeared = true }
        }
    }
}
