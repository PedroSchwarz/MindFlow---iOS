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
            // An answer saved before loops were caught ends at its first copy.
            ForEach(Array(MarkdownBlock.parse(RepetitionGuard.repaired(text)).enumerated()), id: \.offset) { _, block in
                view(for: block)
            }
        }
        #if !os(watchOS)
        .textSelection(.enabled)
        #endif
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func view(for block: MarkdownBlock) -> some View {
        switch block {
        case .heading(let level, let content):
            inline(content)
                .font(Self.headingFont(level))
                .padding(.top, 4)
                .accessibilityAddTraits(.isHeader)
        case .paragraph(let content):
            inline(content)
                .lineSpacing(3)
        case .bullets(let items):
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("•").foregroundStyle(.tint).accessibilityHidden(true)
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
        case .table(let header, let rows):
            table(header: header, rows: rows)
        }
    }

    /// Smaller on the watch, where a title-sized heading fills the screen.
    private static func headingFont(_ level: Int) -> Font {
        #if os(watchOS)
        level == 1 ? .title3.bold() : .headline
        #else
        level == 1 ? .title2.bold() : level == 2 ? .title3.bold() : .headline
        #endif
    }

    /// Columns share the width and wrap, so a table never runs off screen.
    private func table(header: [String], rows: [[String]]) -> some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 14, verticalSpacing: 10) {
            if !header.isEmpty {
                GridRow {
                    ForEach(Array(header.enumerated()), id: \.offset) { _, cell in
                        inline(cell).font(.subheadline.weight(.semibold))
                    }
                }
                Divider()
            }
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 {
                    Divider().opacity(0.5)
                }
                GridRow {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                        inline(cell).font(.subheadline)
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.fill.quaternary, in: .rect(cornerRadius: Theme.Radius.small))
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
