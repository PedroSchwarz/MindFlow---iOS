import SwiftUI

/// Where a path or a step's lesson is opened from the Paths tab.
enum PathsRoute: Hashable {
    case path(LearningPath)
    case lesson(Conversation)
}
