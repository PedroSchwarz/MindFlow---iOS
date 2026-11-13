import SwiftUI

enum MarkdownBlock: Equatable {
    case heading(level: Int, String)
    case paragraph(String)
    case bullets([String])
    case numbered([String])
    case quote(String)
    case code(String)
    /// Rows of cells; `header` is empty when the table has no header row.
    case table(header: [String], rows: [[String]])

    static func parse(_ text: String) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        var paragraph: [String] = []
        var list: (ordered: Bool, items: [String])?
        var code: [String]?
        var table: [[String]]?
        var tableHasHeader = false

        func flushParagraph() {
            if !paragraph.isEmpty {
                blocks.append(.paragraph(paragraph.joined(separator: "\n")))
                paragraph = []
            }
        }
        func flushTable() {
            if let rows = table {
                let width = rows.map(\.count).max() ?? 0
                let padded = rows.map { $0 + Array(repeating: "", count: width - $0.count) }
                blocks.append(tableHasHeader
                    ? .table(header: padded[0], rows: Array(padded.dropFirst()))
                    : .table(header: [], rows: padded))
                table = nil
                tableHasHeader = false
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

            if code == nil, line.hasPrefix("|") {
                flushParagraph(); flushList()
                let cells = tableCells(line)
                if table?.count == 1, !tableHasHeader, isTableSeparator(cells) {
                    // `|---|:---:|` under the first row makes it a header.
                    tableHasHeader = true
                } else if !cells.isEmpty, !isTableSeparator(cells) {
                    table = (table ?? []) + [cells]
                }
                continue
            }
            flushTable()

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
        flushTable(); flushParagraph(); flushList()
        return blocks
    }

    /// `| a | b |` as `["a", "b"]`. A pipe escaped as `\\|` stays in its cell.
    private static func tableCells(_ line: String) -> [String] {
        var body = Substring(line)
        if body.hasPrefix("|") { body = body.dropFirst() }
        if body.hasSuffix("|"), !body.hasSuffix("\\|") { body = body.dropLast() }
        var cells: [String] = []
        var cell = ""
        var escaped = false
        for character in body {
            if escaped {
                cell.append(character == "|" ? "|" : "\\\(character)")
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else if character == "|" {
                cells.append(cell.trimmingCharacters(in: .whitespaces))
                cell = ""
            } else {
                cell.append(character)
            }
        }
        cells.append(cell.trimmingCharacters(in: .whitespaces))
        return cells
    }

    /// A row like `|---|:---:|`, which only sets alignment.
    private static func isTableSeparator(_ cells: [String]) -> Bool {
        !cells.isEmpty && cells.allSatisfy { cell in
            let dashes = cell.trimmingCharacters(in: CharacterSet(charactersIn: ":"))
            return !dashes.isEmpty && dashes.allSatisfy { $0 == "-" }
        }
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
