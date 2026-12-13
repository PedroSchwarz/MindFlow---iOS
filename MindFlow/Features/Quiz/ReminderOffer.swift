import SwiftUI

/// Offers review reminders right after a quiz added cards: the moment they
/// make sense. Shown once, while reminders are off.
struct ReminderOffer: View {
    @Environment(ReviewReminders.self) private var reminders
    @State private var isShown = false

    var body: some View {
        Group {
            if isShown {
                VStack(alignment: .leading, spacing: 12) {
                    Label("Get a nudge when cards are due?", systemImage: "bell.badge")
                        .font(.headline)
                    AdaptiveStack(spacing: 10) {
                        Button("Remind me") {
                            Task {
                                await reminders.setEnabled(true)
                                withAnimation { isShown = false }
                            }
                        }
                        .buttonStyle(.glassProminent)
                        Button("Not now") {
                            reminders.markOffered()
                            withAnimation { isShown = false }
                        }
                        .buttonStyle(.glass)
                    }
                    .font(.subheadline.weight(.semibold))
                }
                .card(padding: 16, cornerRadius: Theme.Radius.medium)
                .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }
        }
        .onAppear {
            // Decided once, so turning them on doesn't hide the card mid-tap.
            isShown = reminders.shouldOffer
        }
    }
}
