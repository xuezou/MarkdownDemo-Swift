//
//  MarkdownTableParser.swift
//  MarkdownDemo
//

import Foundation
import Markdown

struct MarkdownTable: Equatable, Sendable {
    enum Alignment: Equatable, Sendable {
        case left
        case center
        case right
    }

    let headers: [String]
    let alignments: [Alignment]
    let rows: [[String]]
}

enum MarkdownTableParser {
    nonisolated static func parse(_ markdown: String) -> MarkdownTable? {
        guard let result = parsePrefix(markdown), result.remainder.isEmpty else { return nil }
        return result.table
    }

    nonisolated static func parsePrefix(_ markdown: String) -> (table: MarkdownTable, remainder: String)? {
        guard markdown.contains("|"), markdown.contains("-"), markdown.contains(where: \.isNewline) else { return nil }
        let document = Document(parsing: markdown, options: [.disableSmartOpts])
        guard let table = document.child(at: 0) as? Markdown.Table else { return nil }
        let lines = markdown.components(separatedBy: "\n")
        let result = tableBlock(table, lines: lines, firstLine: 1)
        let remainder = lines.dropFirst(result.end).joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (result.table, remainder)
    }

    nonisolated static func tableBlock(
        _ table: Markdown.Table, lines: [String], firstLine: Int
    ) -> (table: MarkdownTable, end: Int) {
        // cmark reports UTF-8 columns. Keep inline Markdown intact for both renderers.
        func source(_ cell: Markdown.Table.Cell) -> String {
            guard cell.childCount > 0, let range = cell.range else { return "" }
            let row = range.lowerBound.line - firstLine
            let start = range.lowerBound.column - 1
            let end = range.upperBound.column - 1
            guard lines.indices.contains(row), start >= 0, end >= start, end <= lines[row].utf8.count else {
                return cell.plainText
            }
            let bytes = lines[row].utf8
            let lower = bytes.index(bytes.startIndex, offsetBy: start)
            let upper = bytes.index(bytes.startIndex, offsetBy: end)
            return String(decoding: bytes[lower..<upper], as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "\\|", with: "|")
        }

        // cmark permits a single cell without a pipe. Mano keeps such prose outside the table.
        let firstRow = (table.range?.lowerBound.line ?? firstLine) - firstLine + 2
        let body = lines.dropFirst(firstRow).prefix(table.body.childCount)
        let end = body.firstIndex { !$0.contains("|") } ?? body.endIndex
        let model = MarkdownTable(
            headers: table.head.cells.map(source),
            alignments: table.columnAlignments.map {
                switch $0 {
                case .center: .center
                case .right: .right
                default: .left
                }
            },
            rows: table.body.rows.prefix(max(0, end - firstRow)).map { $0.cells.map(source) }
        )
        return (model, end)
    }
}
