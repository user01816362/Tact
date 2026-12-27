import Foundation

struct ReplyBlock: Identifiable {
    // Streaming appends text, so the start line stays stable as the final block grows.
    let id: Int
    let content: Content

    enum Content {
        case prose(String)
        case quote(String)
        case rule
        case list(marker: String, text: String, indent: Int)
        case table(ReplyTable)
        case heading(level: Int, text: String)
        case code(language: String, text: String)
    }

    static func parse(_ source: String) -> [ReplyBlock] {
        var blocks: [ReplyBlock] = []
        var lines: [String] = []
        var quoting = false
        var start = 0
        var fence: (marker: String, language: String)?

        func flush() {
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
            lines.removeAll(keepingCapacity: true)
        }

        for (number, raw) in source.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).enumerated() {
            let line = String(raw)
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if let open = fence {
                if trimmed.hasPrefix(open.marker) && trimmed.allSatisfy({ $0 == open.marker.first }) {
                    flush()
                    fence = nil
                } else {
                    lines.append(line)
                }
                continue
            }

            if let first = trimmed.first, first == "`" || first == "~" {
                let marker = trimmed.prefix { $0 == first }
                let info = trimmed.dropFirst(marker.count)
                if marker.count >= 3 && !info.contains(first) {
                    flush()
                    fence = (String(marker), String(info.split(whereSeparator: \.isWhitespace).first ?? ""))
                    start = number
                    continue
                }
            }

            if trimmed.hasPrefix(">") {
                if !quoting { flush() }
                if lines.isEmpty { start = number }
                quoting = true
                lines.append(String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces))
                continue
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
        flush()
        return blocks
    }
}
