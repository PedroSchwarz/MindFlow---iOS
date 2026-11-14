import SwiftUI

/// A topic the learner can follow. Conversations store only its `id`, so a
/// topic's name, color and symbol can change without touching them.
nonisolated struct Topic: Identifiable, Hashable, Sendable {
    let id: String
    let name: LocalizedStringResource
    let symbol: String
    let color: Color
    /// Concrete, curious first questions, answerable with a short lesson.
    let starters: [LocalizedStringResource]
    /// How the model is told about the topic: a built-in one's English id,
    /// a custom one's name.
    let promptName: String
    let isCustom: Bool

    init(
        id: String,
        name: LocalizedStringResource,
        symbol: String,
        color: Color,
        starters: [LocalizedStringResource],
        promptName: String? = nil,
        isCustom: Bool = false
    ) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.color = color
        self.starters = starters
        self.promptName = promptName ?? id
        self.isCustom = isCustom
    }

    static func == (lhs: Topic, rhs: Topic) -> Bool {
        lhs.id == rhs.id
            && lhs.symbol == rhs.symbol
            && lhs.color == rhs.color
            && String(localized: lhs.name) == String(localized: rhs.name)
            && lhs.starters.map { String(localized: $0) } == rhs.starters.map { String(localized: $0) }
            && lhs.promptName == rhs.promptName
            && lhs.isCustom == rhs.isCustom
    }

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

nonisolated extension Topic {
    /// Every topic there is to pick, in the order they're shown.
    static let builtIns: [Topic] = [
        Topic(
            id: "technology", name: "Technology", symbol: "desktopcomputer", color: .blue,
            starters: ["How does the internet actually move data?", "What makes a password hard to crack?"]
        ),
        Topic(
            id: "health", name: "Health", symbol: "heart.text.square", color: .green,
            starters: ["How does sleep affect memory?", "How does a vaccine train the immune system?"]
        ),
        Topic(
            id: "fitness", name: "Fitness", symbol: "figure.run", color: .orange,
            starters: ["Why do muscles get sore after a workout?", "Should I stretch before or after exercise?"]
        ),
        Topic(
            id: "movies", name: "Movies", symbol: "film", color: .red,
            starters: ["How does film music build tension?", "What does a film editor actually do?"]
        ),
        Topic(
            id: "music", name: "Music", symbol: "music.note", color: .pink,
            starters: ["Why do minor chords sound sad?", "How does tempo change a song's mood?"]
        ),
        Topic(
            id: "gaming", name: "Gaming", symbol: "gamecontroller", color: .purple,
            starters: ["What makes a game's difficulty feel fair?", "How do games generate random worlds?"]
        ),
        Topic(
            id: "food", name: "Food", symbol: "fork.knife", color: .brown,
            starters: ["Why does bread rise?", "What happens when food caramelizes?"]
        ),
    ]

    /// The built-in topics, then the learner's own, oldest first.
    static var all: [Topic] { builtIns + TopicCatalog.customTopics }

    /// `nil` for no topic, or one that no longer exists.
    static func find(_ id: String?) -> Topic? {
        guard let id else { return nil }
        return builtIns.first { $0.id == id } ?? TopicCatalog.customTopics.first { $0.id == id }
    }

    /// The topics with these ids, in catalog order, without unknown ones.
    static func ordered(_ ids: some Sequence<String>) -> [Topic] {
        let wanted = Set(ids)
        return all.filter { wanted.contains($0.id) }
    }

    /// Up to `count` starter questions across `topics`, taking each topic's
    /// first question before any second one, so several topics show up.
    static func starters(for topics: [Topic], count: Int = 4) -> [Starter] {
        var picked: [Starter] = []
        var round = 0
        while picked.count < count {
            let added = topics.filter { round < $0.starters.count }
            if added.isEmpty { break }
            for topic in added where picked.count < count {
                picked.append(Starter(topic: topic, round: round))
            }
            round += 1
        }
        return picked
    }
}
