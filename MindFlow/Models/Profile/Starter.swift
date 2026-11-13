import SwiftUI

/// A question to start with, about a topic.
nonisolated struct Starter: Identifiable, Hashable, Sendable {
    let topic: Topic
    let round: Int

    var id: String { "\(topic.id)-\(round)" }
    var question: LocalizedStringResource { topic.starters[round] }
}
