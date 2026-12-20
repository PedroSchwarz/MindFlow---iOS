import SwiftUI

/// The app's shared measurements, so every screen rounds, spaces and
/// moves the same way and the look can be tuned in one place.
enum Theme {
    enum Radius {
        /// Chips, small boxes inside a card.
        static let small: Double = 12
        /// Option cards, inputs and rows.
        static let medium: Double = 20
        /// Standalone cards.
        static let large: Double = 24
        /// Hero cards, such as the review card.
        static let extraLarge: Double = 28
    }

    enum Spacing {
        /// Between a screen's edge and its content.
        static let page: Double = 20
        /// Inside a card.
        static let card: Double = 18
        /// Between stacked cards.
        static let stack: Double = 16
    }

    enum Motion {
        /// State changes within a screen.
        static let standard: Animation = .smooth
        /// Small toggles: selection, a control appearing.
        static let quick: Animation = .smooth(duration: 0.2)
        /// Text arriving as an answer streams in.
        static let streaming: Animation = .easeOut(duration: 0.3)
    }
}

// The watch has no grouped backgrounds: its screens sit on black.
#if !os(watchOS)
extension ShapeStyle where Self == Color {
    /// The background cards sit on.
    static var canvas: Color { Color(uiColor: .systemGroupedBackground) }
    /// A raised card on the canvas.
    static var surface: Color { Color(uiColor: .secondarySystemGroupedBackground) }
    /// A box set into a card.
    static var inset: Color { Color(uiColor: .tertiarySystemGroupedBackground) }
}
#endif
