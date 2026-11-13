import Foundation
import Synchronization
import SwiftUI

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
