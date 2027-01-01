import Foundation

struct ReplyBlock: Identifiable, Equatable {
    // Streaming appends text, so the start line stays stable as the final block grows.
    let id: Int
    let content: Content

    enum Content: Equatable {
        case prose(String)
        case quote(String)
        case rule
        case list(marker: String, text: String, indent: Int)
        case table(ReplyTable)
        case heading(level: Int, text: String)
        case code(language: String, text: String)
    }

    static func parse(_ source: String) -> [ReplyBlock] {
        var parser = Parser()
        for line in source.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            parser.append(String(line))
        }
        parser.flush()
        return parser.blocks
    }

    // The last line can change category while typing, including an incomplete fence or table.
    // Only commit terminated lines. A trailing CR may still become the first half of CRLF.
    final class Stream {
        private var parser = Parser()
        private var committed = Substring()

        func blocks(for source: String) -> [ReplyBlock] {
            if !source.utf8.starts(with: committed.utf8) {
                parser = Parser()
                committed = Substring()
            }
            let index = source.utf8.index(source.utf8.startIndex, offsetBy: committed.utf8.count)
            // An edit can turn an already committed CR into the first byte of CRLF.
            if index.samePosition(in: source) == nil {
                parser = Parser()
                committed = Substring()
                return blocks(for: source)
            }
            var tail = source[index...]
            while let end = tail.firstIndex(where: \.isNewline) {
                let next = source.index(after: end)
                if next == source.endIndex && source[end] == "\r" { break }
                parser.append(String(tail[..<end]))
                tail = source[next...]
            }
            committed = source[..<tail.startIndex]
            var snapshot = parser
            if tail.last == "\r" {
                snapshot.append(String(tail.dropLast()))
                snapshot.append("")
            } else {
                snapshot.append(String(tail))
            }
            snapshot.flush()
            return snapshot.blocks
        }
    }

    private struct Parser {
        var blocks: [ReplyBlock] = []
        var number = 0
        var lines: [String] = []
        var quoting = false
        var start = 0
        var fence: (marker: String, language: String)?

        mutating func flush() {
            guard !lines.isEmpty else { return }
            let text = lines.joined(separator: "\n")
            if let fence {
                blocks.append(ReplyBlock(id: start, content: .code(language: fence.language, text: text)))
            } else if quoting {
                blocks.append(ReplyBlock(id: start, content: .quote(text)))
            } else if let table = ReplyTable(lines) {
                blocks.append(ReplyBlock(id: start, content: .table(table)))
            } else {
                blocks.append(ReplyBlock(id: start, content: .prose(text)))
            }
            quoting = false
            lines.removeAll()
        }

        mutating func append(_ line: String) {
            defer { number += 1 }
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if let open = fence {
                if trimmed.hasPrefix(open.marker) && trimmed.allSatisfy({ $0 == open.marker.first }) {
                    flush()
                    fence = nil
                } else {
                    lines.append(line)
                }
                return
            }

            if let first = trimmed.first, first == "`" || first == "~" {
                let marker = trimmed.prefix { $0 == first }
                let info = trimmed.dropFirst(marker.count)
                if marker.count >= 3 && !info.contains(first) {
                    flush()
                    fence = (String(marker), String(info.split(whereSeparator: \.isWhitespace).first ?? ""))
                    start = number
                    return
                }
            }

            if trimmed.hasPrefix(">") {
                if !quoting { flush() }
                if lines.isEmpty { start = number }
                quoting = true
                lines.append(String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces))
                return
            }
            if quoting { flush() }

            let level = trimmed.prefix { $0 == "#" }.count
            if (1...6).contains(level), trimmed.dropFirst(level).first == " " {
                flush()
                let title = String(trimmed.dropFirst(level + 1))
                blocks.append(ReplyBlock(id: number, content: .heading(level: level, text: title)))
            } else if trimmed.isEmpty {
                flush()
            } else if trimmed.wholeMatch(of: #/(?:-{3,}|\*{3,}|_{3,})/#) != nil {
                flush()
                blocks.append(ReplyBlock(id: number, content: .rule))
            } else if let item = trimmed.firstMatch(of: #/^([-*+]|\d{1,9}[.)])\s+(.+)$/#) {
                flush()
                let indent = min(3, line.prefix(while: \.isWhitespace).count / 2)
                var marker = item.1.count == 1 ? "•" : String(item.1)
                var value = String(item.2)
                if let task = value.firstMatch(of: #/^\[([xX ])\]\s+(.+)$/#) {
                    marker = task.1 == " " ? "unchecked" : "checked"
                    value = String(task.2)
                }
                blocks.append(ReplyBlock(id: number, content: .list(marker: marker, text: value, indent: indent)))
            } else {
                if lines.isEmpty { start = number }
                lines.append(line)
            }
        }
    }
}

// Only diff totals need the offscreen lines of a folded source block.
struct SourceOutline {
    private(set) var lines: [Substring] = []
    private(set) var additions = 0
    private(set) var removals = 0
    private(set) var truncated = false
    private(set) var foldable = false

    init(_ source: String, diff: Bool, expanded: Bool) {
        var tail = source[...]
        while true {
            if lines.count == 16 {
                foldable = true
                truncated = !expanded
                if !diff { break }
            }
            let end = tail.firstIndex(of: "\n") ?? tail.endIndex
            let line = tail[..<end]
            if !truncated { lines.append(line) }
            if diff {
                if line.hasPrefix("+") && !line.hasPrefix("+++") { additions += 1 }
                if line.hasPrefix("-") && !line.hasPrefix("---") { removals += 1 }
            }
            guard end != tail.endIndex else { break }
            tail = tail[tail.index(after: end)...]
        }
    }
}
