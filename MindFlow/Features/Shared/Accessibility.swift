import SwiftUI

extension Text {
    /// Text VoiceOver reads with the voice for `languageTag`, such as a
    /// German phrase in an English lesson. Looks the same as `Text(string)`.
    init(_ string: String, spokenIn languageTag: String) {
        var attributed = AttributedString(string)
        attributed.languageIdentifier = languageTag
        self.init(attributed)
    }
}
