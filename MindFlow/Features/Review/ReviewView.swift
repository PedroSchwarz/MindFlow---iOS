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
                        .animation(Theme.Motion.standard, value: progress)
                    Text("^[\(dueCount) card](inflect: true) left")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }

                ZStack {
                    CardFace(card: card, isRevealed: isRevealed)
                        .id(card.id)
                        .transition(.asymmetric(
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
            .padding(.horizontal, Theme.Spacing.page)
            .padding(.bottom, 8)
            .readableBar()
        }
        .sensoryFeedback(.selection, trigger: isRevealed) { _, revealed in revealed }
        .sensoryFeedback(.impact(weight: .light), trigger: reviewedCount)
    }

    private func reveal() {
        guard !isRevealed else { return }
        withAnimation(Theme.Motion.standard) { isRevealed = true }
    }
}

/// The cards still waiting, peeking out under the current one.
private struct DeckLayers: View {
    let count: Int

    var body: some View {
        ZStack(alignment: .bottom) {
            ForEach((0..<max(count, 0)).reversed(), id: \.self) { index in
                let depth = CGFloat(index + 1)
                RoundedRectangle(cornerRadius: Theme.Radius.extraLarge)
                    .fill(Color.surface)
                    .opacity(1 - Double(depth) * 0.25)
                    .shadow(color: .black.opacity(0.06), radius: 6, y: 2)
                    .padding(.horizontal, depth * 14)
                    .offset(y: depth * 10)
            }
        }
        .accessibilityHidden(true)
    }
}

private struct CardFace: View {
    let card: ReviewCard
    let isRevealed: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                if let topic = card.topic {
                    IconTile(symbol: topic.symbol, color: topic.color, size: 32)
                    Text(topic.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(topic.color)
                }
                Spacer(minLength: 8)
                CardStatusTag(card: card)
            }

            Text(card.front)
                .font(.title2.bold())
                .fixedSize(horizontal: false, vertical: true)

            if isRevealed {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Answer", systemImage: "lightbulb.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                    MarkdownView(text: card.back)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.inset, in: .rect(cornerRadius: Theme.Radius.medium))
                .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "hand.tap.fill")
                        .font(.title2)
                        .foregroundStyle(.tint)
                        .symbolEffect(.pulse, options: .repeating)
                    Text("Recall the answer, then tap to check.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(16)
                .frame(maxWidth: .infinity, minHeight: 140)
                .background {
                    RoundedRectangle(cornerRadius: Theme.Radius.medium)
                        .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                        .foregroundStyle(.quaternary)
                }
                .transition(.opacity)
            }
        }
        .card(padding: 22, cornerRadius: Theme.Radius.extraLarge)
        .accessibilityElement(children: .contain)
        .accessibilityHint(isRevealed ? "" : "Double-tap to show the answer")
    }
}

/// Where a card is in learning: new, being relearned, learning or mastered.
private struct CardStatusTag: View {
    let card: ReviewCard

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(color.opacity(0.14), in: .capsule)
    }

    private var isNew: Bool { card.lastReviewedAt == nil }
    private var isRelearning: Bool { !isNew && card.repetitions == 0 }

    private var title: LocalizedStringKey {
        if isNew { return "New" }
        if isRelearning { return "Relearning" }
        return card.schedule.isMastered ? "Mastered" : "Learning"
    }

    private var symbol: String {
        if isNew { return "sparkles" }
        if isRelearning { return "arrow.counterclockwise" }
        return card.schedule.isMastered ? "checkmark.seal.fill" : "chart.line.uptrend.xyaxis"
    }

    private var color: Color {
        if isNew { return .accentColor }
        if isRelearning { return .orange }
        return card.schedule.isMastered ? .green : .teal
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
                                .font(.caption)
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
    let sessionGrades: [ReviewGrade: Int]
    let now: Date

    private var next: ReviewCard? { cards.min { $0.dueAt < $1.dueAt } }
    private var masteredCount: Int { cards.count { $0.schedule.isMastered } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                hero

                CardSection(title: "Coming up") {
                    Forecast(cards: cards, now: now)
                        .card(padding: 18, cornerRadius: Theme.Radius.large)
                }
                .padding(.top, 8)

                HStack(spacing: 12) {
                    Stat(symbol: "rectangle.stack", color: .accentColor, value: cards.count, label: "Cards")
                    Stat(symbol: "chart.line.uptrend.xyaxis", color: .teal, value: cards.count - masteredCount, label: "Learning")
                    Stat(symbol: "checkmark.seal", color: .green, value: masteredCount, label: "Mastered")
                }
            }
            .padding(Theme.Spacing.page)
        }
        .sensoryFeedback(.success, trigger: reviewedCount > 0)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                IconTile(symbol: "checkmark.seal.fill", color: .green, size: 56)
                    .symbolEffect(.bounce, options: .nonRepeating)
                Spacer()
                if let next {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Next card")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(next.dueAt, format: .relative(presentation: .named))
                            .font(.subheadline.weight(.semibold))
                    }
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(reviewedCount > 0 ? "Session done" : "All caught up")
                    .font(.title.bold())
                Text(reviewedCount > 0
                     ? "^[\(reviewedCount) card](inflect: true) reviewed. Each one comes back just before you'd forget it."
                     : "No cards are waiting. Take a quiz after a lesson to add more.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if reviewedCount > 0 {
                HStack(spacing: 8) {
                    ForEach(ReviewGrade.allCases, id: \.self) { grade in
                        VStack(spacing: 2) {
                            Text(sessionGrades[grade, default: 0], format: .number)
                                .font(.system(.title3, design: .rounded, weight: .bold))
                                .foregroundStyle(grade.tint)
                            Text(grade.title)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(grade.tint.opacity(0.1), in: .rect(cornerRadius: 14))
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .card(padding: 22)
    }
}

/// How many cards come due on each of the next seven days.
private struct Forecast: View {
    let cards: [ReviewCard]
    let now: Date

    private struct Day: Identifiable {
        let date: Date
        let count: Int
        var id: Date { date }
    }

    private var days: [Day] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        return (0..<7).compactMap { offset in
            guard let start = calendar.date(byAdding: .day, value: offset, to: today),
                  let end = calendar.date(byAdding: .day, value: 1, to: start) else { return nil }
            let count = cards.count { $0.dueAt < end && (offset == 0 || $0.dueAt >= start) }
            return Day(date: start, count: count)
        }
    }

    var body: some View {
        let days = days
        let peak = max(days.map(\.count).max() ?? 0, 1)
        VStack(alignment: .leading, spacing: 14) {
            Text(days.contains { $0.count > 0 }
                 ? "^[\(days.reduce(0) { $0 + $1.count }) card](inflect: true) this week"
                 : "Nothing due this week")
                .font(.subheadline.weight(.semibold))
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(days.enumerated(), id: \.element.id) { index, day in
                    VStack(spacing: 6) {
                        Text(day.count, format: .number)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(day.count > 0 ? .primary : .tertiary)
                        RoundedRectangle(cornerRadius: 6)
                            .fill(day.count > 0 ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                            .frame(height: day.count > 0 ? max(10, 72 * CGFloat(day.count) / CGFloat(peak)) : 6)
                        (index == 0 ? Text("Today") : Text(day.date, format: .dateTime.weekday(.abbreviated)))
                            .font(.caption)
                            .foregroundStyle(index == 0 ? .primary : .secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(day.date, format: .dateTime.weekday(.wide)))
                    .accessibilityValue(Text("^[\(day.count) card](inflect: true)"))
                }
            }
            .frame(height: 112, alignment: .bottom)
        }
    }
}

private struct Stat: View {
    let symbol: String
    let color: Color
    let value: Int
    let label: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            IconTile(symbol: symbol, color: color, size: 32)
            VStack(alignment: .leading, spacing: 0) {
                Text(value, format: .number)
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
                Text(label)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .card(padding: 14, cornerRadius: Theme.Radius.medium)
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
                                delete(card)
                            }
                        }
                        .contextMenu {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                delete(card)
                            }
                        }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .cardBackground()
            .overlay {
                if results.isEmpty, !query.isEmpty {
                    ContentUnavailableView.search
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

    private func delete(_ card: ReviewCard) {
        withAnimation { modelContext.delete(card) }
        modelContext.saveChanges()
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
        .card(padding: 14, cornerRadius: Theme.Radius.medium)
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
