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
            CaughtUpView(cards: cards, reviewedCount: reviewedCount)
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
        withAnimation(.smooth) {
            card.review(grade, now: now)
            modelContext.insert(ReviewLog(card: card, grade: grade, now: now))
            self.now = now
            isRevealed = false
            reviewedCount += 1
        }
    }
}

// MARK: - Session

private struct ReviewSession: View {
    let card: ReviewCard
    let dueCount: Int
    let reviewedCount: Int
    @Binding var isRevealed: Bool
    let now: Date
    let onGrade: (ReviewGrade) -> Void

    private var progress: Double {
        Double(reviewedCount) / Double(max(reviewedCount + dueCount, 1))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    ProgressView(value: progress)
                        .animation(.smooth, value: progress)
                    Text("^[\(dueCount) card](inflect: true) left")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }

                CardFace(card: card, isRevealed: isRevealed)
                    .id(card.id)
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
                    .onTapGesture { reveal() }
            }
            .padding(20)
        }
        .safeAreaInset(edge: .bottom) {
            Group {
                if isRevealed {
                    GradeBar(schedule: card.schedule, now: now, onGrade: onGrade)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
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
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
            .readableBar()
        }
        .sensoryFeedback(.selection, trigger: isRevealed) { _, revealed in revealed }
        .sensoryFeedback(.impact(weight: .light), trigger: reviewedCount)
    }

    private func reveal() {
        guard !isRevealed else { return }
        withAnimation(.smooth) { isRevealed = true }
    }
}

private struct CardFace: View {
    let card: ReviewCard
    let isRevealed: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let topic = card.topic {
                HStack(spacing: 10) {
                    IconTile(symbol: topic.symbol, color: topic.color, size: 32)
                    Text(topic.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(topic.color)
                }
            }

            Text(card.front)
                .font(.title2.bold())
                .fixedSize(horizontal: false, vertical: true)

            if isRevealed {
                Divider()
                MarkdownView(text: card.back)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            } else {
                Label("Recall the answer, then tap to check.", systemImage: "hand.tap")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: 240, alignment: .topLeading)
        .card(padding: 22, cornerRadius: 28)
        .accessibilityElement(children: .contain)
        .accessibilityHint(isRevealed ? "" : "Double-tap to show the answer")
    }
}

/// The four grades, each with when the card would come back.
private struct GradeBar: View {
    let schedule: CardSchedule
    let now: Date
    let onGrade: (ReviewGrade) -> Void

    var body: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                ForEach(ReviewGrade.allCases, id: \.self) { grade in
                    Button { onGrade(grade) } label: {
                        VStack(spacing: 2) {
                            Text(grade.title)
                                .font(.subheadline.weight(.semibold))
                            Text(Self.interval(schedule.next(grade, now: now).dueAt.timeIntervalSince(now)))
                                .font(.caption2)
                                .opacity(0.75)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.glass)
                    .tint(grade.tint)
                    .controlSize(.large)
                    .accessibilityHint(Text("Comes back in \(Self.interval(schedule.next(grade, now: now).dueAt.timeIntervalSince(now)))"))
                }
            }
        }
    }

    static func interval(_ seconds: TimeInterval) -> String {
        let units: Set<Duration.UnitsFormatStyle.Unit> = seconds < 86_400 ? [.minutes, .hours] : [.days]
        return Duration.seconds(seconds.rounded())
            .formatted(.units(allowed: units, width: .abbreviated, maximumUnitCount: 1))
    }
}

private extension ReviewGrade {
    var title: LocalizedStringKey {
        switch self {
        case .again: "Again"
        case .hard: "Hard"
        case .good: "Good"
        case .easy: "Easy"
        }
    }

    var tint: Color {
        switch self {
        case .again: .red
        case .hard: .orange
        case .good: .green
        case .easy: .blue
        }
    }
}

// MARK: - Caught up

private struct CaughtUpView: View {
    let cards: [ReviewCard]
    let reviewedCount: Int

    private var next: ReviewCard? { cards.min { $0.dueAt < $1.dueAt } }
    private var masteredCount: Int { cards.count { $0.schedule.isMastered } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 14) {
                    IconTile(symbol: "checkmark.seal.fill", color: .green, size: 56)
                    Text("All caught up")
                        .font(.title.bold())
                    VStack(alignment: .leading, spacing: 4) {
                        if reviewedCount > 0 {
                            Text("^[\(reviewedCount) card](inflect: true) reviewed. Nice work.")
                        }
                        if let next {
                            Text("Next card \(next.dueAt, format: .relative(presentation: .named)).")
                        } else {
                            Text("No cards are waiting.")
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
                .card(padding: 22)

                HStack(spacing: 12) {
                    Stat(symbol: "rectangle.stack", color: .accentColor, value: cards.count, label: "Cards")
                    Stat(symbol: "checkmark.seal", color: .green, value: masteredCount, label: "Mastered")
                }
            }
            .padding(20)
        }
        .sensoryFeedback(.success, trigger: reviewedCount > 0)
    }
}

private struct Stat: View {
    let symbol: String
    let color: Color
    let value: Int
    let label: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            IconTile(symbol: symbol, color: color, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(value, format: .number)
                    .font(.system(.title, design: .rounded, weight: .bold))
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
                Text(label)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .card(padding: 16, cornerRadius: 20)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - All cards

/// Every card, searchable, with when each comes back; swipe to delete.
private struct CardListView: View {
    @Query(sort: \ReviewCard.dueAt) private var cards: [ReviewCard]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var results: [ReviewCard] {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return cards }
        return cards.filter {
            $0.front.localizedStandardContains(query) || $0.back.localizedStandardContains(query)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(results) { card in
                    CardSummary(card: card)
                        .cardRow()
                        .swipeActions {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                withAnimation { modelContext.delete(card) }
                            }
                        }
                        .contextMenu {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                withAnimation { modelContext.delete(card) }
                            }
                        }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .cardBackground()
            .overlay {
                if results.isEmpty, !query.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            .searchable(text: $query, prompt: "Search cards")
            .navigationTitle("All cards")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }
}

/// A card in the list: its topic, question and when it comes back.
private struct CardSummary: View {
    let card: ReviewCard

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            IconTile(symbol: card.topic?.symbol ?? "rectangle.stack", color: card.topic?.color ?? .accentColor, size: 42)
            VStack(alignment: .leading, spacing: 6) {
                Text(card.front)
                    .font(.body.weight(.medium))
                    .lineLimit(2)
                status
                    .font(.caption.weight(.medium))
            }
            Spacer(minLength: 0)
        }
        .card(padding: 14, cornerRadius: 20)
    }

    @ViewBuilder
    private var status: some View {
        if card.schedule.isMastered {
            StatusLine(symbol: "checkmark.seal.fill", color: .green) { Text("Mastered") }
        } else if card.schedule.isDue(.now) {
            StatusLine(symbol: "clock.fill", color: .orange) { Text("Due now") }
        } else {
            StatusLine(symbol: "calendar", color: .secondary) {
                Text("Due \(card.dueAt, format: .relative(presentation: .named))")
            }
        }
    }
}

/// A small symbol and text, set tight.
private struct StatusLine<Title: View>: View {
    let symbol: String
    let color: Color
    @ViewBuilder let title: Title

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
            title
        }
        .foregroundStyle(color)
    }
}

#Preview {
    let container = try! ModelContainer(
        for: Schema(AppSchema.models),
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    let card = ReviewCard(
        front: "Why does sleep matter for memory?",
        back: "**It consolidates what you learned**\n\nDeep sleep replays the day's memories.",
        schedule: .initial(.now),
        interestID: "health"
    )
    container.mainContext.insert(card)
    return ReviewView().modelContainer(container)
}
