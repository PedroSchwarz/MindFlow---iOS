import SwiftUI

/// Renders the Markdown the models write: headings, paragraphs, bullet and
/// numbered lists, quotes and code blocks, with inline styling.
///
/// SwiftUI's `Text` only renders inline Markdown, so blocks are parsed here.
/// It re-parses on every streamed update, which is cheap at lesson length.
struct MarkdownView: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(MarkdownBlock.parse(text).enumerated()), id: \.offset) { _, block in
                view(for: block)
            }
        }
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func view(for block: MarkdownBlock) -> some View {
        switch block {
        case .heading(let level, let content):
            inline(content)
                .font(level == 1 ? .title2.bold() : level == 2 ? .title3.bold() : .headline)
                .padding(.top, 4)
        case .paragraph(let content):
            inline(content)
                .lineSpacing(3)
        case .bullets(let items):
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("•").foregroundStyle(.tint)
                        inline(item).lineSpacing(3)
                    }
                }
            }
        case .numbered(let items):
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(index + 1).")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        inline(item).lineSpacing(3)
                    }
                }
            }
        case .quote(let content):
            inline(content)
                .foregroundStyle(.secondary)
                .padding(.leading, 14)
                .overlay(alignment: .leading) {
                    Capsule().fill(.tint).frame(width: 3)
                }
        case .code(let content):
            ScrollView(.horizontal) {
                Text(content)
                    .font(.callout.monospaced())
                    .padding(14)
            }
            .scrollIndicators(.hidden)
            .background(.fill.tertiary, in: .rect(cornerRadius: Theme.Radius.small))
        }
    }

    private func inline(_ markdown: String) -> Text {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace,
            failurePolicy: .returnPartiallyParsedIfPossible
        )
        var attributed = (try? AttributedString(markdown: SpeakLinks.addressed(markdown), options: options))
            ?? AttributedString(markdown)
        // Phrases to practice: tinted with a dotted underline, opened by the
        // lesson's `openURL` handler.
        for run in attributed.runs where run.link?.scheme == "speak" {
            attributed[run.range].foregroundColor = .accentColor
            attributed[run.range].underlineStyle = Text.LineStyle(pattern: .dot)
        }
        return Text(attributed)
    }
}

enum MarkdownBlock: Equatable {
    case heading(level: Int, String)
    case paragraph(String)
    case bullets([String])
    case numbered([String])
    case quote(String)
    case code(String)

    static func parse(_ text: String) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        var paragraph: [String] = []
        var list: (ordered: Bool, items: [String])?
        var code: [String]?

        func flushParagraph() {
            if !paragraph.isEmpty {
                blocks.append(.paragraph(paragraph.joined(separator: "\n")))
                paragraph = []
            }
        }
        func flushList() {
            if let current = list {
                blocks.append(current.ordered ? .numbered(current.items) : .bullets(current.items))
                list = nil
            }
        }

        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)

            if line.hasPrefix("```") {
                if let lines = code {
                    blocks.append(.code(lines.joined(separator: "\n")))
                    code = nil
                } else {
                    flushParagraph(); flushList()
                    code = []
                }
                continue
            }
            if code != nil {
                code?.append(rawLine)
                continue
            }

            if line.isEmpty {
                flushParagraph(); flushList()
            } else if let heading = heading(line) {
                flushParagraph(); flushList()
                blocks.append(heading)
            } else if let item = bullet(line) {
                flushParagraph()
                if list?.ordered == true { flushList() }
                list = (false, (list?.items ?? []) + [item])
            } else if let item = numbered(line) {
                flushParagraph()
                if list?.ordered == false { flushList() }
                list = (true, (list?.items ?? []) + [item])
            } else if line.hasPrefix(">") {
                flushParagraph(); flushList()
                blocks.append(.quote(String(line.dropFirst()).trimmingCharacters(in: .whitespaces)))
            } else if var current = list, rawLine.hasPrefix("  ") {
                // An indented continuation of the last list item.
                current.items[current.items.count - 1] += " " + line
                list = current
            } else {
                flushList()
                paragraph.append(line)
            }
        }
        // A code block still streaming in renders as code so far.
        if let lines = code { blocks.append(.code(lines.joined(separator: "\n"))) }
        flushParagraph(); flushList()
        return blocks
    }

    private static func heading(_ line: String) -> MarkdownBlock? {
        let hashes = line.prefix { $0 == "#" }.count
        guard (1...6).contains(hashes), line.dropFirst(hashes).first == " " else { return nil }
        return .heading(level: hashes, String(line.dropFirst(hashes + 1)))
    }

    private static func bullet(_ line: String) -> String? {
        for marker in ["- ", "* ", "• "] where line.hasPrefix(marker) {
            // Models often pad the marker: "*   item".
            return String(line.dropFirst(marker.count)).trimmingCharacters(in: .whitespaces)
        }
        return nil
    }

    private static func numbered(_ line: String) -> String? {
        let digits = line.prefix(while: \.isNumber)
        guard !digits.isEmpty, digits.count <= 3 else { return nil }
        let rest = line.dropFirst(digits.count)
        guard rest.hasPrefix(". ") || rest.hasPrefix(") ") else { return nil }
        return String(rest.dropFirst(2)).trimmingCharacters(in: .whitespaces)
    }
}

#Preview {
    ScrollView {
        MarkdownView(text: """
        ## Photosynthesis
        Plants turn **light** into *chemical energy*.

        - Light reactions happen in the thylakoids
        - The Calvin cycle fixes CO₂

        1. Light is absorbed
        2. Water is split

        > Fun fact: oxygen is a by-product.
        """)
        .padding()
    }
}
