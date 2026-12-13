import SwiftUI

/// The card up next, its answer once revealed, and the grade buttons.
struct ReviewSession: View {
    let card: ReviewCard
    let dueCount: Int
    let reviewedCount: Int
    let isRevealed: Bool
    let now: Date
    let onReveal: () -> Void
    let onGrade: (ReviewGrade) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var progress: Double {
        Double(reviewedCount) / Double(max(reviewedCount + dueCount, 1))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    ProgressView(value: progress)
                        .animation(Theme.Motion.standard, value: progress)
                    Text("^[\(dueCount) card](inflect: true) left")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
                .accessibilityElement(children: .combine)

                ZStack {
                    CardFace(card: card, isRevealed: isRevealed)
                        .id(card.id)
                        .transition(reduceMotion ? .opacity : .asymmetric(
                            insertion: .move(edge: .trailing).combined(with: .opacity),
                            removal: .move(edge: .leading).combined(with: .opacity)
                        ))
                        // A shortcut for the Show answer button, which VoiceOver
                        // uses; a Button here would swallow taps on links.
                        .onTapGesture(perform: reveal)
                        .accessibilityAddTraits(isRevealed ? [] : .isButton)
                        .shadow(color: .black.opacity(0.06), radius: 10, y: 3)
                }
                .background(alignment: .bottom) { DeckLayers(count: min(dueCount - 1, 2)) }
                .padding(.bottom, CGFloat(min(dueCount - 1, 2)) * 10)
                .animation(Theme.Motion.standard, value: dueCount)
            }
            .padding(Theme.Spacing.page)
        }
        .safeAreaBar(edge: .bottom) {
            Group {
                if isRevealed {
                    GradeBar(schedule: card.schedule, now: now, onGrade: onGrade)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                } else {
                    Button(action: reveal) {
                        Text("Show answer")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                    .transition(.opacity)
                }
            }
            .padding(.horizontal, Theme.Spacing.page)
            .padding(.bottom, 8)
            .readableBar()
        }
        .sensoryFeedback(.selection, trigger: isRevealed) { _, revealed in revealed }
        .sensoryFeedback(.impact(weight: .light), trigger: reviewedCount)
    }

    private func reveal() {
        guard !isRevealed else { return }
        onReveal()
    }
}
