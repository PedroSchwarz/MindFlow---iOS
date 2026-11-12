import Foundation
import Synchronization
import SwiftUI

/// A topic the learner made, next to the built-in ones. Kept in the
/// profile, so it syncs through iCloud with the interests that use it.
nonisolated struct CustomTopic: Codable, Identifiable, Hashable, Sendable {
    let id: String
    /// As the learner typed it; shown untranslated.
    var name: String
    var symbol: String
    var color: TopicColor
    var createdAt: Date
    /// Questions to start with on Home, written for it when it's made.
    /// Empty until then, or when they couldn't be written.
    var starters: [String] = []

    static let maxNameLength = 40
    static let starterCount = 4

    init(name: String, symbol: String, color: TopicColor, now: Date = .now) {
        self.id = "custom-\(UUID().uuidString)"
        self.name = Self.cleaned(name)
        self.symbol = symbol
        self.color = color
        self.createdAt = now
    }

    /// Trimmed, with runs of whitespace collapsed.
    static func cleaned(_ name: String) -> String {
        name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    var topic: Topic {
        Topic(
            id: id,
            name: LocalizedStringResource(stringLiteral: name),
            symbol: symbol,
            color: color.color,
            starters: starters.map { LocalizedStringResource(stringLiteral: $0) },
            promptName: name,
            isCustom: true
        )
    }

    /// The icons a custom topic can take.
    static let symbols = [
        "book", "books.vertical", "text.book.closed", "globe", "globe.americas", "atom",
        "flask", "function", "brain", "chevron.left.forwardslash.chevron.right", "iphone", "airplane",
        "leaf", "tree", "pawprint", "mountain.2", "figure.run", "soccerball",
        "basketball", "figure.mind.and.body", "sparkles", "paintpalette", "paintbrush", "camera",
        "theatermasks", "pianokeys", "puzzlepiece", "heart", "dollarsign.circle", "building.columns",
        "chart.line.uptrend.xyaxis", "scalemass", "car", "map", "fork.knife", "cup.and.saucer",
    ]
}

/// The accents a custom topic can take: hues the built-in ones use, so
/// every topic reads well in light and dark mode.
nonisolated enum TopicColor: String, Codable, CaseIterable, Identifiable, Sendable {
    case blue, green, orange, red, pink, purple, yellow, teal

    var id: String { rawValue }

    /// For VoiceOver.
    var name: LocalizedStringResource {
        switch self {
        case .blue: "Blue"
        case .green: "Green"
        case .orange: "Orange"
        case .red: "Red"
        case .pink: "Pink"
        case .purple: "Purple"
        case .yellow: "Yellow"
        case .teal: "Teal"
        }
    }

    var color: Color {
        switch self {
        case .blue: .blue
        case .green: .green
        case .orange: .orange
        case .red: .red
        case .pink: .pink
        case .purple: .purple
        case .yellow: .yellow
        case .teal: .teal
        }
    }
}

/// The learner's own topics, readable from anywhere `Topic.find` is called.
/// `ProfileStore` keeps it current.
nonisolated enum TopicCatalog {
    private static let custom = Mutex<[Topic]>([])

    static var customTopics: [Topic] { custom.withLock { $0 } }

    static func setCustom(_ topics: [CustomTopic]) {
        let converted = topics.sorted { $0.createdAt < $1.createdAt }.map(\.topic)
        custom.withLock { $0 = converted }
    }
}
