import SwiftData
import SwiftUI

/// The Review tab: due cards one at a time, each graded by how well it was
/// remembered, which schedules when it comes back.
struct ReviewView: View {
    @Query(sort: \ReviewCard.dueAt) private var cards: [ReviewCard]
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var modelContext
    @State private var now = Date.now
    @State private var isRevealed = false
    @State private var reviewedCount = 0
    @State private var sessionGrades: [ReviewGrade: Int] = [:]
    @State private var showsAllCards = false

    private var due: [ReviewCard] { cards.filter { $0.schedule.isDue(now) } }

    var body: some View {
        NavigationStack {
            content
                .readableWidth()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .cardBackground()
                .navigationTitle("Review")
                .toolbar {
                    if !cards.isEmpty {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("All cards", systemImage: "list.bullet") { showsAllCards = true }
                        }
                    }
                }
                .sheet(isPresented: $showsAllCards) { CardListView() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { now = .now }
        }
        #if DEBUG
        .onAppear {
            seedSampleCards()
            // Launch with `-ShowAllCards YES` to open the card list.
            if UserDefaults.standard.bool(forKey: "ShowAllCards") { showsAllCards = true }
        }
        #endif
        .task {
            // Brings back cards that came due meanwhile, like a lapse's
            // ten-minute relearn.
            while !Task.isCancelled {
                now = .now
                try? await Task.sleep(for: .seconds(30))
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if cards.isEmpty {
            ContentUnavailableView {
                Label("No cards yet", systemImage: "rectangle.stack")
            } description: {
                Text("Take a quiz after a lesson and its questions become cards, spaced out so they stick.")
            }
        } else if let card = due.first {
            ReviewSession(
                card: card,
                dueCount: due.count,
                reviewedCount: reviewedCount,
                isRevealed: $isRevealed,
                now: now,
                onGrade: { grade(card, $0) }
            )
        } else {
            CaughtUpView(cards: cards, reviewedCount: reviewedCount, sessionGrades: sessionGrades, now: now)
        }
    }

    #if DEBUG
    /// Launch with `-SeedReviewCards YES` to add a few due cards.
    private func seedSampleCards() {
        guard UserDefaults.standard.bool(forKey: "SeedReviewCards"), cards.isEmpty else { return }
        let samples: [(String, String, String)] = [
            ("How does sleep help memory?", "**It consolidates the day's learning**\n\nDeep sleep replays new memories so they last.", "health"),
            ("What does TCP add on top of IP?", "**Reliable, ordered delivery**\n\nIt numbers packets and resends the ones that get lost.", "technology"),
            ("Why do muscles get sore after a workout?", "**Tiny tears in the muscle fibers**\n\nRepairing them is what makes the muscle stronger.", "fitness"),
        ]
        for (front, back, topic) in samples {
            modelContext.insert(ReviewCard(front: front, back: back, schedule: .initial(.now), interestID: topic))
        }
    }
    #endif

    private func grade(_ card: ReviewCard, _ grade: ReviewGrade) {
        let now = Date.now
        withAnimation(Theme.Motion.standard) {
            card.review(grade, now: now)
            modelContext.insert(ReviewLog(card: card, grade: grade, now: now))
            self.now = now
            isRevealed = false
            reviewedCount += 1
            sessionGrades[grade, default: 0] += 1
        }
        modelContext.saveChanges()
    }
}

#Preview {
    let container: ModelContainer
    do {
        container = try ModelContainer(
            for: Schema(AppSchema.models),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    } catch {
        fatalError("Couldn't make the preview store: \(error)")
    }
    let card = ReviewCard(
        front: "Why does sleep matter for memory?",
        back: "**It consolidates what you learned**\n\nDeep sleep replays the day's memories.",
        schedule: .initial(.now),
        interestID: "health"
    )
    container.mainContext.insert(card)
    return ReviewView().modelContainer(container)
}
