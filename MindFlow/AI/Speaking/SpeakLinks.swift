import Foundation

/// In lessons practicing a language, each phrase to hear and say is a
/// Markdown link to `speak:`, like `[Guten Morgen](speak:)`.
nonisolated enum SpeakLinks {
    private static func pattern() -> Regex<(Substring, Substring)> {
        /\[([^\[\]\n]+)\]\(speak:[^)\s]*\)/
    }

    /// `text` with each speak link reduced to its phrase, for places that
    /// show or send it as plain text.
    static func stripped(_ text: String) -> String {
        text.replacing(pattern()) { String($0.output.1) }
    }

    /// The phrases `text` marks to hear and say, in order.
    static func phrases(in text: String) -> [String] {
        text.matches(of: pattern()).map { String($0.output.1) }
    }

    /// `text` with each speak link carrying its phrase, so a tap knows what
    /// to practice: `[Hallo](speak:Hallo)`, percent-encoded.
    static func addressed(_ text: String) -> String {
        text.replacing(pattern()) { match in
            let phrase = String(match.output.1)
            let encoded = phrase.addingPercentEncoding(withAllowedCharacters: unreserved) ?? ""
            return "[\(phrase)](speak:\(encoded))"
        }
    }

    /// The phrase a tapped speak link stands for.
    static func phrase(in url: URL) -> String? {
        guard url.scheme == "speak" else { return nil }
        return String(url.absoluteString.dropFirst("speak:".count)).removingPercentEncoding
    }

    private static let unreserved = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
    )
}
