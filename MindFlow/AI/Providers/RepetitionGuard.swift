import Foundation

/// Spots a model stuck in a loop: the end of its answer is one stretch of
/// text written over and over. Small models do this, especially with
/// repetitive material like vocabulary lists, and never stop on their own.
nonisolated enum RepetitionGuard {
    /// A loop has to cover at least this many bytes...
    static let minimumLoopLength = 500
    /// ...and repeat its stretch at least this many times.
    static let minimumCopies = 4

    /// `text` cut after the first copy of the stretch it ends up repeating,
    /// or `nil` when it isn't looping.
    ///
    /// Numbers are ignored when comparing, so a list that keeps counting up
    /// ("12. Hallo", "13. Hallo") still counts as a loop.
    static func trimmed(_ text: String) -> String? {
        let bytes = text.utf8.map { (0x30...0x39).contains($0) ? UInt8(0x30) : $0 }
        let count = bytes.count
        guard count >= minimumLoopLength else { return nil }

        // For each period, how far back the text keeps matching itself one
        // period earlier. Mismatches usually show up at once, so this is
        // close to linear in practice.
        for period in 1...(count / minimumCopies) {
            var run = 0
            while run + period < count, bytes[count - 1 - run] == bytes[count - 1 - run - period] {
                run += 1
            }
            let loop = run + period
            guard loop >= minimumLoopLength, loop >= period * minimumCopies else { continue }
            return prefix(of: text, bytes: count - run, period: period)
        }
        return nil
    }

    /// `text` without a loop at its end.
    static func repaired(_ text: String) -> String {
        trimmed(text) ?? text
    }

    /// `text` up to the end of the first copy of the loop. The repeated
    /// stretch can start a little before that copy (say, at the line break
    /// ending the line before it), so the cut moves forward to the next line
    /// break, or else the next space, within one more period: that text is
    /// the start of the second copy, which reads the same as the first.
    private static func prefix(of text: String, bytes length: Int, period: Int) -> String {
        let utf8 = text.utf8
        var index = utf8.index(utf8.startIndex, offsetBy: length)
        while index < utf8.endIndex, index.samePosition(in: text.unicodeScalars) == nil {
            index = utf8.index(after: index)
        }
        if index > utf8.startIndex, text[..<index].last?.isWhitespace == true {
            return String(text[..<index]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let limit = utf8.index(index, offsetBy: period, limitedBy: utf8.endIndex) ?? utf8.endIndex
        let ahead = text[index..<limit]
        let end = ahead.firstIndex(where: \.isNewline)
            ?? ahead.firstIndex(where: \.isWhitespace)
            ?? index
        return String(text[..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
