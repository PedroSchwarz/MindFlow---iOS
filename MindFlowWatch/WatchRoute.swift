import Foundation

/// Where the watch app's stack can go.
enum WatchRoute: Hashable {
    case lessons
    case paths
    case review
    case path(LearningPath)
    case lesson(Conversation)
    /// A question just asked here: its answer is written on arrival.
    case asked(Conversation)
}
