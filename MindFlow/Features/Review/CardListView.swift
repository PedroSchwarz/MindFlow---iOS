import SwiftData
import SwiftUI

/// Every card, searchable, with when each comes back; swipe to delete.
struct CardListView: View {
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
