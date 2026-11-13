import Foundation
import Synchronization
import SwiftUI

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
